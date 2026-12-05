/*
 * Copyright (c) 2023-2026 Stephen Williams (steve@icarus.com)
 * Copyright (c) 2023 Leo Moser (leo.moser@pm.me)
 *
 *    This source code is free software; you can redistribute it
 *    and/or modify it in source code form under the terms of the GNU
 *    General Public License as published by the Free Software
 *    Foundation; either version 2 of the License, or (at your option)
 *    any later version.
 *
 *    This program is distributed in the hope that it will be useful,
 *    but WITHOUT ANY WARRANTY; without even the implied warranty of
 *    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 *    GNU General Public License for more details.
 *
 *    You should have received a copy of the GNU General Public License
 *    along with this program; if not, write to the Free Software
 *    Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA 02110-1301, USA.
 */

# include "tchk.h"
# include "compile.h"
# include "schedule.h"
# include "vpi_priv.h"
# include "vvp_net_sig.h"
# include "tchk_limit.h"
# include <algorithm>
# include <cmath>
# include <cstdio>
# include <cstdlib>
# include <cstring>
# include <map>
# include <set>

extern FILE* vpi_trace;

static unsigned checks_built = 0;
static unsigned checks_executed = 0;
static unsigned checks_annotated = 0;

// Report the native objects still using their model limits at the end of the
// run, including checks under generated scopes and after repeated annotation.
static void report_retained_timing_checks(const __vpiScope* scope)
{
      for (vpiHandle item : scope->intern) {
            if (const auto* child = dynamic_cast<const __vpiScope*>(item)) {
                  report_retained_timing_checks(child);
                  continue;
            }
            if (item->get_type_code() != vpiTchk ||
                item->vpi_get(_vpiTchkLimitSupplied) == 1)
                  continue;

            const char* name;
            switch (item->vpi_get(vpiTchkType)) {
                case vpiSetup: name = "SETUP"; break;
                case vpiHold: name = "HOLD"; break;
                case vpiSetupHold: name = "SETUPHOLD"; break;
                case vpiRecovery: name = "RECOVERY"; break;
                case vpiRemoval: name = "REMOVAL"; break;
                case vpiRecrem: name = "RECREM"; break;
                case vpiWidth: name = "WIDTH"; break;
                case vpiPeriod: name = "PERIOD"; break;
                default: continue;
            }
            vpi_mcd_printf(1, "TCHK RETAINED: kind=%s line=%d scope=%s\n",
                           name, item->vpi_get(vpiLineNo),
                           vpi_get_str(vpiFullName, item->vpi_handle(vpiScope)));
      }
}

void vpip_tchk_report()
{
      unsigned retained = checks_built - checks_annotated;
      if (retained) {
            vpiHandle* roots;
            unsigned root_count;
            vpip_make_root_iterator(roots, root_count);
            for (unsigned idx = 0; idx < root_count; ++idx) {
                  if (const auto* scope = dynamic_cast<const __vpiScope*>(roots[idx]))
                        report_retained_timing_checks(scope);
            }
      }
      vpi_mcd_printf(1, "TCHK SUMMARY: built=%u executed=%u retained=%u\n",
                     checks_built, checks_executed, retained);
}

void vpip_tchk_note_limit_update(bool& supplied)
{
      if (!supplied) {
            supplied = true;
            ++checks_annotated;
      }
}

static void record_timing_comparison(bool& compared)
{
      if (!compared) {
            compared = true;
            ++checks_executed;
      }
}

bool vpip_tchk_delay_to_ticks(double value, const __vpiScope* scope,
                               vvp_time64_t& ticks)
{
      if (!scope || !tchk_limit_representable(value,
                         scope->time_units - scope->time_precision,
                         scope->time_precision - vpip_get_time_precision()))
            return false;
      ticks = vpip_scaled_real_to_time64(value, scope);
      return true;
}

int vvp_tchk_scalar::read(vpiHandle handle)
{
      if (handle != handle_) {
            handle_ = handle;
            signal_ = dynamic_cast<__vpiSignal*>(handle);
            node_ = nullptr;
      }
      if (!signal_ || vpi_trace) {
            s_vpi_value value;
            value.format = vpiScalarVal;
            vpi_get_value(handle, &value);
            return value.value.scalar;
      }
      if (signal_->node != node_) {
            node_ = signal_->node;
            value_ = dynamic_cast<const vvp_signal_value*>(node_->fil);
            assert(value_);
      }
      // As format_vpiScalarVal() for bit 0 of the signal.
      if (value_->value_size() == 0) return vpiX;
      switch (value_->value(0)) {
          case BIT4_0: return vpi0;
          case BIT4_1: return vpi1;
          case BIT4_Z: return vpiZ;
          case BIT4_X: break;
      }
      vvp_scalar_t strength = value_->scalar_value(0);
      if (strength.strength0() == 1) return vpiH;
      if (strength.strength1() == 1) return vpiL;
      return vpiX;
}

// The terminals are deferred VPI lookups, complete before any event reaches a
// check. Report whether both name one node.
template <class T> static bool terminals_alias(const T* tchk,
                                               vvp_tchk_terminals& terminals)
{
      if (!terminals.reference) {
            terminals.reference = dynamic_cast<__vpiSignal*>(tchk->reference_);
            terminals.data = dynamic_cast<__vpiSignal*>(tchk->data_);
            assert(terminals.reference && terminals.data);
      }
      return terminals.reference->node == terminals.data->node;
}

// Sample the current scalar directly at a physical reference delivery. A
// separately cached condition input would depend on fanout delivery order when
// the condition aliases the reference, and condition changes are not events.
static bool timing_condition_qualifies(int scalar, unsigned code)
{
      // Codes 2 and 3 also admit X/Z. Against a known bit, case inequality
      // is true for X/Z, and a logical comparison yields X and qualifies.
      if (code >= 2 && (scalar == vpiX || scalar == vpiZ))
            return true;
      return scalar == ((code & 1) ? vpi1 : vpi0);
}

static bool timing_condition_satisfied(vpiHandle condition,
                                       vvp_tchk_scalar& reader, unsigned code)
{
      if (!condition) return true;
      return timing_condition_qualifies(reader.read(condition), code);
}

vvp_fun_tchk_width::vvp_fun_tchk_width(int start_edge,
                                      vvp_time64_t limit,
                                      vvp_time64_t threshold,
                                      unsigned condition_code)
: vpi_tchk(nullptr), previous_(BIT4_X), condition_code_(condition_code),
  start_edge_(start_edge),
  close_edge_(start_edge == 1 ? -1 : 1),
  limit_(limit), threshold_(threshold), opening_time_(0), have_opening_(false)
{
      assert(start_edge == 1 || start_edge == -1);
      ++checks_built;
}

void vvp_fun_tchk_width::recv_vec4(vvp_net_ptr_t port,
                                  const vvp_vector4_t& value, vvp_context_t)
{
      assert(port.port() == 0 && value.size() == 1);
      int transition = edge(previous_, value.value(0));
      previous_ = value.value(0);
      if (!timing_condition_satisfied(vpi_tchk->condition_, condition_reader_,
                                      condition_code_))
            return;
      run(transition);
}

void vvp_fun_tchk_width::run(int transition)
{
      if (transition == start_edge_) {
            opening_time_ = schedule_simtime();
            have_opening_ = true;
      } else if ((transition == close_edge_) && have_opening_) {
            if (enabled_) record_timing_comparison(compared_);
            vvp_time64_t now = schedule_simtime();
            vvp_time64_t width = now - opening_time_;
            if (threshold_ < width && width < limit_)
                  violation(now, width);
      }
}

/* A notifier toggle reads and inverts the notifier when it runs, so every
 * violation in a time step still toggles once. It runs in the read-write
 * synchronization region so that a UDP clocked by the reference edge has
 * evaluated that edge first and its notifier row wins. */
struct notifier_toggle_event : public vvp_gen_event_s {
      explicit notifier_toggle_event(vvp_net_t* n) : net(n) { }
      void run_run() override
      {
            vvp_signal_value* signal = dynamic_cast<vvp_signal_value*>(net->fil);
            assert(signal);
            vvp_vector4_t old;
            signal->vec4_value(old);
            assert(old.size() == 1);
            // A Z notifier does not toggle.
            if (old.value(0) == BIT4_Z) return;
            vvp_bit4_t next = old.value(0) == BIT4_1 ? BIT4_0 : BIT4_1;
            vvp_send_vec4(vvp_net_ptr_t(net, 0), vvp_vector4_t(1, next), nullptr);
      }
      vvp_net_t* net;
};

/* Timing checks deliver the declared notifier and actual timing callback.
 * Retain #999's notifier convention without making a notifier mandatory. */
// Violations reported so far. A violation runs the cbTchkViolation
// callbacks, which may change any net at once.
static unsigned long violations_reported = 0;

static void notify_timing_violation(vpiHandle check, vpiHandle notifier_handle,
                                    bool notifier_enabled = true)
{
      ++violations_reported;
      if (notifier_handle && notifier_enabled) {
            __vpiSignal* notifier = dynamic_cast<__vpiSignal*>(notifier_handle);
            assert(notifier);
            schedule_generic(new notifier_toggle_event(notifier->node), 0,
                             true, false, true);
      }
      vpip_tchk_violation(check);
}

void vvp_fun_tchk_width::violation(vvp_time64_t now, vvp_time64_t width)
{
      if (!enabled_) return;
      assert(vpi_tchk && vpi_tchk->file_idx_ < file_names.size());
      __vpiScope* scope = vpi_tchk->scope_;
      vpi_printf("Timing violation: $width at %g (module units), "
                 "width=%g limit=%g threshold=%g, %s:%u, scope=%s%s\n",
                 vpip_time_to_scaled_real(now, scope),
                 vpip_time_to_scaled_real(width, scope),
                 vpip_time_to_scaled_real(limit_, scope),
                 vpip_time_to_scaled_real(threshold_, scope),
                 file_names[vpi_tchk->file_idx_], vpi_tchk->lineno_,
                 vpi_get_str(vpiFullName, scope),
                 notifier_enabled_ ? "" : " (notifier off)");

      notify_timing_violation(vpi_tchk, vpi_tchk->notifier_, notifier_enabled_);
}

vvp_fun_tchk_period::vvp_fun_tchk_period(int reference_edge, vvp_time64_t limit,
                                        unsigned condition_code)
: vpi_tchk(nullptr), previous_(BIT4_X), condition_code_(condition_code),
  reference_edge_(reference_edge),
  limit_(limit), reference_time_(0), have_reference_(false)
{
      assert(reference_edge == 1 || reference_edge == -1);
      ++checks_built;
}

void vvp_fun_tchk_period::recv_vec4(vvp_net_ptr_t port,
                                   const vvp_vector4_t& value, vvp_context_t)
{
      assert(port.port() == 0 && value.size() == 1);
      int transition = edge(previous_, value.value(0));
      previous_ = value.value(0);
      if (transition != reference_edge_ ||
          !timing_condition_satisfied(vpi_tchk->condition_, condition_reader_,
                                      condition_code_))
            return;
      run();
}

void vvp_fun_tchk_period::run()
{
      vvp_time64_t now = schedule_simtime();
      if (have_reference_) {
            if (enabled_) record_timing_comparison(compared_);
            vvp_time64_t period = now - reference_time_;
            if (period < limit_) violation(now, period);
      }
      reference_time_ = now;
      have_reference_ = true;
}

void vvp_fun_tchk_period::violation(vvp_time64_t now, vvp_time64_t period)
{
      if (!enabled_) return;
      assert(vpi_tchk && vpi_tchk->file_idx_ < file_names.size());
      __vpiScope* scope = vpi_tchk->scope_;
      vpi_printf("Timing violation: $period at %g (module units), "
                 "period=%g limit=%g, %s:%u, scope=%s%s\n",
                 vpip_time_to_scaled_real(now, scope),
                 vpip_time_to_scaled_real(period, scope),
                 vpip_time_to_scaled_real(limit_, scope),
                 file_names[vpi_tchk->file_idx_], vpi_tchk->lineno_,
                 vpi_get_str(vpiFullName, scope),
                 notifier_enabled_ ? "" : " (notifier off)");
      notify_timing_violation(vpi_tchk, vpi_tchk->notifier_, notifier_enabled_);
}


vvp_fun_tchk_two_event::vvp_fun_tchk_two_event(int kind, int reference_edge,
                                              int data_edge,
                                              vvp_time64_t limit,
                                              unsigned reference_condition_value,
                                              unsigned data_condition_value)
: vpi_tchk(nullptr), kind_(kind), previous_{BIT4_X, BIT4_X},
  condition_values_{reference_condition_value, data_condition_value},
  reference_edge_(reference_edge), data_edge_(data_edge), limit_(limit),
  timestamp_(0), have_timestamp_(false)
{
      ++checks_built;
      assert(kind == vpiSetup || kind == vpiHold ||
             kind == vpiRecovery || kind == vpiRemoval);
      assert(reference_edge >= -1 && reference_edge <= 1);
      assert(data_edge >= -1 && data_edge <= 1);
      assert(reference_condition_value <= 1 && data_condition_value <= 1);
}

// Qualifiers do not have event inputs. Read the scalar at the physical event,
// avoiding a separately cached condition whose value would depend on fanout
// order when the qualifier aliases a terminal.
static bool two_event_condition_satisfied(vpiHandle condition,
                                          vvp_tchk_scalar& reader, unsigned wanted)
{
      if (!condition) return true;
      return reader.read(condition) == (wanted ? vpi1 : vpi0);
}

// A combined check's timestamp condition gates the events that start a window
// and its timecheck condition the events that compare against one. Sample both
// at the physical event, as for the event qualifiers.
template <class T> static void combined_conditions(const T* tchk,
                                                   vvp_tchk_scalar* readers,
                                                   bool& stamp, bool& check)
{
      stamp = two_event_condition_satisfied(tchk->timestamp_condition_, readers[2], 1);
      check = two_event_condition_satisfied(tchk->timecheck_condition_, readers[3], 1);
}

const char* vvp_fun_tchk_two_event::name() const
{
      switch (kind_) {
          case vpiSetup: return "setup";
          case vpiHold: return "hold";
          case vpiRecovery: return "recovery";
          case vpiRemoval: return "removal";
          default: assert(0); return "unknown";
      }
}

void vvp_tchk_transport::recv_vec4(vvp_net_ptr_t, const vvp_vector4_t& value,
                                  vvp_context_t)
{
      if (!output->out_.ptr()) return;
      // Net initialization may reach the functor before a time-zero
      // $sdf_annotate. Resolve the shift after active-region annotation.
      if (schedule_simtime() == 0) {
            struct startup_event : vvp_gen_event_s {
                  vvp_tchk_transport* stream;
                  vvp_vector4_t value;
                  startup_event(vvp_tchk_transport* stream, const vvp_vector4_t& value)
                        : stream(stream), value(value) {}
                  void run_run() override { stream->deliver(value); }
            };
            schedule_generic(new startup_event(this, value), 0, true, false, true);
      } else {
            deliver(value);
      }
}

void vvp_tchk_transport::deliver(const vvp_vector4_t& value)
{
      vvp_bit4_t next = value.value(0);
      vvp_time64_t now = schedule_simtime();
      vvp_time64_t due = now + shift[tchk_shift_index(last_, next)];
      last_ = next;
      // Unequal rise and fall delays must not reorder the transitions.
      if (due < due_) due = due_;
      due_ = due;
      if (due == now)
            output->send_vec4(value, nullptr);
      else
            schedule_propagate_vector(output, due - now, value);
}

bool vvp_tchk_window::set(vvp_time64_t new_before, vvp_time64_t new_after, int sign)
{
      if (sign || negative || shifted()) {
            if (schedule_simtime() != 0 ||
                (sign == -1 && new_after <= new_before) ||
                (sign == 1 && new_before <= new_after))
                  return false;
      }
      before = new_before;
      after = new_after;
      negative = sign;
      return true;
}

vvp_time64_t vvp_tchk_window::adjusted(bool before_side, unsigned clock_index,
                                       unsigned data_index) const
{
      const auto clock_shift = clock->shift[clock_index];
      const auto data_shift = data->shift[data_index];
      const auto from = before_side ? clock_shift : data_shift;
      const auto to = before_side ? data_shift : clock_shift;
      const auto limit = before_side ? before : after;
      const bool negate = negative == (before_side ? -1 : 1);
      if (negate) return from >= to && from - to >= limit ? from - to - limit : 0;
      if (from >= to) return limit + (from - to);
      return limit >= to - from ? limit - (to - from) : 0;
}

void vpip_tchk_resolve_delays(std::vector<vvp_tchk_window*>& windows)
{
      // Delays are nonnegative. Each window supplies two difference
      // constraints: D-R <= setup and R-D <= hold. A negative limit delays
      // by its magnitude; keep an interior tick on the nonnegative side.
      using transport = vvp_tchk_transport;
      std::map<transport*, std::vector<vvp_tchk_window*>> connected;
      for (auto* window : windows) {
            if (!window->before && !window->after) continue;
            connected[window->clock].push_back(window);
            if (window->clock != window->data)
                  connected[window->data].push_back(window);
      }
      for (auto* root : windows) {
            if (!root->negative || !connected.count(root->clock)) continue;
            std::vector<transport*> signals{root->clock};
            std::vector<vvp_tchk_window*> edges;
            for (size_t i = 0; i < signals.size(); ++i) {
                  auto node = connected.find(signals[i]);
                  if (node == connected.end()) continue;
                  for (auto* check : node->second) {
                        auto* other = check->clock == node->first ? check->data : check->clock;
                        if (check->clock == node->first) edges.push_back(check);
                        if (connected.count(other)) signals.push_back(other);
                  }
                  connected.erase(node);
            }
            auto raise = [](vvp_time64_t& target, vvp_time64_t from, vvp_time64_t limit,
                            bool negative, bool signed_window, bool& valid) {
                  vvp_time64_t required = 0;
                  if (negative) {
                        if (from > UINT64_MAX - limit) {
                              valid = false;
                              return false;
                        }
                        // Delay by the magnitude, as a negative limit
                        // moves the window edge onto the delayed event.
                        required = from + limit;
                  } else if (from > limit || (signed_window && from == limit)) {
                        required = from - (limit - signed_window);
                  }
                  if (target >= required) return false;
                  target = required;
                  return true;
            };
            // A selected edge constrains the shift of that transition only.
            auto first = [](int edge) { return edge < 0 ? 1u : 0u; };
            auto last = [](int edge) { return edge > 0 ? 0u : 1u; };
            bool valid = true, changed = true;
            for (size_t i = 0; i < 2 * signals.size() && valid && changed; ++i) {
                  changed = false;
                  for (auto* check : edges)
                  for (unsigned c = first(check->clock_edge); c <= last(check->clock_edge); ++c)
                  for (unsigned d = first(check->data_edge); d <= last(check->data_edge); ++d) {
                        changed |= raise(check->clock->shift[c], check->data->shift[d],
                                         check->before, check->negative < 0,
                                         check->negative != 0, valid);
                        // For negative SETUPHOLD HOLD, put delayed data one tick
                        // inside the signed window when an interior tick exists.
                        const bool interior = check->hold_interior_tick && check->negative > 0 &&
                                              check->before - check->after > 1;
                        changed |= raise(check->data->shift[d], check->clock->shift[c],
                                         check->after + interior, check->negative > 0,
                                         check->negative != 0, valid);
                  }
            }
            if (!valid || changed) {
                  vpi_printf("SDF ERROR: no compatible delayed terminals for signed combined timing checks\n");
                  for (auto* signal : signals) signal->shift[0] = signal->shift[1] = 0;
                  for (auto* check : edges)
                        if (check->negative) check->usable = false;
            }
      }
      windows.clear();
}

static bool tchk_event_matches(int selected_edge, vvp_bit4_t before,
                               vvp_bit4_t after)
{
      if (before == after) return false;
      return selected_edge == 0 || edge(before, after) == selected_edge;
}

void vvp_fun_tchk_two_event::recv_vec4(vvp_net_ptr_t port,
                                       const vvp_vector4_t& value,
                                       vvp_context_t)
{
      assert(port.port() < 2 && value.size() == 1 && vpi_tchk);
      unsigned index = port.port();
      vvp_bit4_t next = value.value(0);

      // If both terminals name the same signal, one physical delivery supplies
      // both roles. Do not let the duplicate fanout callbacks choose their order.
      if (terminals_alias(vpi_tchk, terminals_)) {
            if (index != 0) return;
            bool ref_event = tchk_event_matches(reference_edge_, previous_[0], next);
            bool data_event = tchk_event_matches(data_edge_, previous_[0], next);
            previous_[0] = previous_[1] = next;
            // Sample both roles before a comparison can change a notifier.
            ref_event = ref_event && two_event_condition_satisfied(
                  vpi_tchk->reference_condition_, condition_readers_[0],
                  condition_values_[0]);
            data_event = data_event && two_event_condition_satisfied(
                  vpi_tchk->data_condition_, condition_readers_[1],
                  condition_values_[1]);
            process_events(ref_event, data_event);
            return;
      }

      int selected_edge = index == 0 ? reference_edge_ : data_edge_;
      bool matched = tchk_event_matches(selected_edge, previous_[index], next);
      previous_[index] = next;
      vpiHandle condition = index == 0 ? vpi_tchk->reference_condition_
                                      : vpi_tchk->data_condition_;
      matched = matched && two_event_condition_satisfied(condition,
                                                         condition_readers_[index],
                                                         condition_values_[index]);
      if (matched) process_events(index == 0, index == 1);
}

void vvp_fun_tchk_two_event::process_events(bool reference_event, bool data_event)
{
      // SETUP and REMOVAL timestamp data, then check reference. HOLD and
      // RECOVERY timestamp reference, then check data. RR reference is the
      // asynchronous control; data is the clock, matching the HDL/VPI roles.
      bool timestamp_data = kind_ == vpiSetup || kind_ == vpiRemoval;
      bool timestamp_event = timestamp_data ? data_event : reference_event;
      bool timecheck_event = timestamp_data ? reference_event : data_event;
      vvp_time64_t now = schedule_simtime();
      if (data_history_) {
            // IEEE 1800 31.9.1 excludes both endpoints of a signed window.
            // The qualified data event must be in (ref - setup, ref - cutoff).
            // Keep earlier events within the setup interval even if a newer
            // event falls after the cutoff.
            auto& history = *data_history_;
            while (!history.empty() && now - history.front() >= limit_)
                  history.pop_front();
            if (data_event && (history.empty() || history.back() != now))
                  history.push_back(now);
            if (reference_event && now >= hold_cutoff_) {
                  for (auto event = history.rbegin(); event != history.rend(); ++event) {
                        auto interval = now - *event;
                        if (enabled_) record_timing_comparison(compared_);
                        if (interval > hold_cutoff_) {
                              if (interval < limit_)
                                    violation(now, interval);
                              break;
                        }
                  }
            }
            return;
      }
      if (timestamp_event) {
            timestamp_ = now;
            have_timestamp_ = true;
      }
      if (!timecheck_event || !have_timestamp_) return;
      if (enabled_) record_timing_comparison(compared_);

      vvp_time64_t interval = now - timestamp_;
      // SETUP/REMOVAL exclude zero; HOLD/RECOVERY include it. Upper equality
      // is safe for all four. Missing history is distinct from a real t=0 event.
      bool include_zero = kind_ == vpiHold || kind_ == vpiRecovery;
      if ((include_zero || interval != 0) && interval < limit_)
            violation(now, interval);
}

void vvp_fun_tchk_two_event::violation(vvp_time64_t now, vvp_time64_t interval)
{
      if (!enabled_) return;
      assert(vpi_tchk && vpi_tchk->file_idx_ < file_names.size());
      __vpiScope* scope = vpi_tchk->scope_;
      vpi_printf("Timing violation: $%s at %g (module units), "
                 "interval=%g limit=%g, %s:%u, scope=%s%s\n",
                 name(),
                 vpip_time_to_scaled_real(now, scope),
                 vpip_time_to_scaled_real(interval, scope),
                 vpip_time_to_scaled_real(limit_, scope),
                 file_names[vpi_tchk->file_idx_], vpi_tchk->lineno_,
                 vpi_get_str(vpiFullName, scope),
                 notifier_enabled_ ? "" : " (notifier off)");
      notify_timing_violation(vpi_tchk, vpi_tchk->notifier_, notifier_enabled_);
}

void vvp_fun_tchk_bundle::recv_vec4(vvp_net_ptr_t, const vvp_vector4_t& value,
                                    vvp_context_t context)
{
      assert(value.size() == 1);
      const vvp_bit4_t next = value.value(0);
      // Each WIDTH or PERIOD member keeps its own previous value: a
      // cbTchkViolation callback that drives this net re-enters here while
      // later members have not seen the outer value yet. The members
      // normally agree, so the edge is computed once while they do.
      vvp_bit4_t edge_from = BIT4_X;
      int edge_value = edge(edge_from, next);
      // Members sharing a condition read it once per delivery: nothing
      // between their turns can change it, except a violation callback.
      std::fill(condition_values_.begin(), condition_values_.end(), -1);
      unsigned long violations = violations_reported;
      for (member& cur : members_) {
            switch (cur.kind) {
                case WIDTH:
                case PERIOD: {
                  if (cur.previous != edge_from) {
                        edge_from = cur.previous;
                        edge_value = edge(edge_from, next);
                  }
                  const int transition = edge_value;
                  cur.previous = next;
                  // As their recv_vec4(): an event they cannot act on has no
                  // effect, and the condition is read before acting.
                  if (transition == 0 || (transition != cur.edges[0] &&
                                          transition != cur.edges[1]))
                        break;
                  if (cur.condition_index >= 0) {
                        if (violations != violations_reported) {
                              violations = violations_reported;
                              std::fill(condition_values_.begin(),
                                        condition_values_.end(), -1);
                        }
                        int& scalar = condition_values_[cur.condition_index];
                        if (scalar < 0)
                              scalar = condition_readers_[cur.condition_index]
                                    .read(conditions_[cur.condition_index]);
                        if (!timing_condition_qualifies(scalar, cur.condition_code))
                              break;
                  }
                  if (cur.kind == WIDTH)
                        static_cast<vvp_fun_tchk_width*>(cur.fun)->run(transition);
                  else
                        static_cast<vvp_fun_tchk_period*>(cur.fun)->run();
                  break;
                }
                case TWO_EVENT:
                  // Keeps its own per-terminal history; a direct call.
                  static_cast<vvp_fun_tchk_two_event*>(cur.fun)->vvp_fun_tchk_two_event::recv_vec4(
                        vvp_net_ptr_t(cur.net, cur.port), value, context);
                  break;
            }
      }
}

namespace {
      struct tchk_input {
            vvp_net_t* net;
            unsigned port;
            char* label;
      };
}
static std::vector<tchk_input> tchk_inputs;

void vpip_tchk_note_input(vvp_net_t* net, unsigned port, const char* label)
{
      tchk_inputs.push_back({net, port, strdup(label)});
}

// A WIDTH or PERIOD member's previous value moves into the bundle with it.
bool vvp_fun_tchk_bundle::make_member(vvp_net_ptr_t link, member& out)
{
      vvp_net_t* net = link.ptr();
      out.port = link.port();
      out.net = net;
      out.fun = net->fun;
      out.edges[0] = out.edges[1] = 0;
      out.previous = BIT4_X;
      out.condition = nullptr;
      out.condition_code = 0;
      out.condition_index = -1;
      if (auto* width = dynamic_cast<vvp_fun_tchk_width*>(net->fun)) {
            out.kind = WIDTH;
            out.previous = width->previous_;
            out.edges[0] = width->start_edge_;
            out.edges[1] = width->close_edge_;
            out.condition = width->vpi_tchk->condition_;
            out.condition_code = width->condition_code_;
      } else if (auto* period = dynamic_cast<vvp_fun_tchk_period*>(net->fun)) {
            out.kind = PERIOD;
            out.previous = period->previous_;
            out.edges[0] = out.edges[1] = period->reference_edge_;
            out.condition = period->vpi_tchk->condition_;
            out.condition_code = period->condition_code_;
      } else if (dynamic_cast<vvp_fun_tchk_two_event*>(net->fun)) {
            out.kind = TWO_EVENT;
      } else {
            return false;
      }
      return true;
}

void vvp_fun_tchk_bundle::set_members(std::vector<member>& run)
{
      members_.swap(run);
      for (member& cur : members_) {
            if (cur.kind == TWO_EVENT || !cur.condition) continue;
            auto found = std::find(conditions_.begin(), conditions_.end(), cur.condition);
            cur.condition_index = found - conditions_.begin();
            if (found == conditions_.end()) conditions_.push_back(cur.condition);
      }
      condition_readers_.resize(conditions_.size());
      condition_values_.assign(conditions_.size(), -1);
}

void vpip_tchk_bundle_inputs()
{
      std::vector<tchk_input> inputs;
      inputs.swap(tchk_inputs);
      // Without VPI_TRACE every condition read is invisible, so skipping a
      // read that cannot change the outcome is unobservable. With it, keep
      // the per-check functors and their reads.
      if (!vpi_trace) {
            std::set<std::pair<vvp_net_t*, unsigned>> candidates;
            std::vector<vvp_net_t*> sources;
            std::set<vvp_net_t*> seen;
            for (const tchk_input& cur : inputs) {
                  candidates.insert({cur.net, cur.port});
                  vvp_net_t* source = vvp_net_lookup(cur.label);
                  if (source && seen.insert(source).second)
                        sources.push_back(source);
            }
            // Replace each run of two or more adjacent checks in a fanout
            // list by one bundle at the place of the run.
            std::vector<vvp_fun_tchk_bundle::member> run;
            for (vvp_net_t* source : sources) {
                  vvp_net_ptr_t* link = &source->out_;
                  while (vvp_net_t* first = link->ptr()) {
                        run.clear();
                        vvp_net_ptr_t after = *link;
                        while (after.ptr() && candidates.count({after.ptr(), after.port()})) {
                              run.emplace_back();
                              if (!vvp_fun_tchk_bundle::make_member(after, run.back())) {
                                    run.pop_back();
                                    break;
                              }
                              after = after.ptr()->port[after.port()];
                        }
                        if (run.size() < 2) {
                              link = &first->port[link->port()];
                              continue;
                        }
                        for (const auto& cur : run)
                              cur.net->port[cur.port] = vvp_net_ptr_t(nullptr, 0);
                        auto* bundle = new vvp_fun_tchk_bundle;
                        bundle->set_members(run);
                        vvp_net_t* net = new vvp_net_t;
                        net->fun = bundle;
                        net->port[0] = after;
                        *link = vvp_net_ptr_t(net, 0);
                        link = &net->port[0];
                  }
            }
      }
      for (tchk_input& cur : inputs) free(cur.label);
}


vvp_fun_tchk_recrem::vvp_fun_tchk_recrem(int reference_edge, int data_edge,
                                               unsigned reference_condition_value,
                                               unsigned data_condition_value)
: vpi_tchk(nullptr), previous_{BIT4_X, BIT4_X},
  reference_edge_(reference_edge), data_edge_(data_edge),
  condition_values_{reference_condition_value, data_condition_value},
  reference_time_(0), data_time_(0), have_reference_(false), have_data_(false)
{
      ++checks_built;
      assert(reference_edge >= -1 && reference_edge <= 1);
      assert(data_edge >= -1 && data_edge <= 1);
      assert(reference_condition_value <= 1 && data_condition_value <= 1);
}

void vvp_fun_tchk_recrem::recv_vec4(vvp_net_ptr_t port,
                                       const vvp_vector4_t& value,
                                       vvp_context_t)
{
      assert(port.port() < 4 && value.size() == 1 && vpi_tchk);
      if (!window->usable || (window->shifted() && !window->before && !window->after)) return;
      unsigned index = port.port();
      const bool delayed = window->shifted();
      // Time-zero SDF can set the sign before the scheduler resolves the
      // shared transports. Do not timestamp the raw inputs in that interval.
      if ((window->negative && !delayed) || (index >= 2) != delayed) return;
      if (delayed && !delayed_inputs_) {
            // The resolved delayed streams replay time zero. Drop the raw
            // edges and stamps taken before resolution, or a replayed
            // initial value can look like an edge against the raw one.
            delayed_inputs_ = true;
            previous_[0] = previous_[1] = BIT4_X;
            have_reference_ = have_data_ = false;
      }
      if (delayed) index -= 2;
      vvp_bit4_t next = value.value(0);

      // As in the standalone checks, aliases name one physical delivery.
      // Combine both roles before notifying, not two duplicate fanout visits.
      if (terminals_alias(vpi_tchk, terminals_)) {
            if (index != 0) return;
            bool ref_event = tchk_event_matches(reference_edge_, previous_[0], next);
            bool data_event = tchk_event_matches(data_edge_, previous_[0], next);
            const unsigned shift_index = tchk_shift_index(previous_[0], next);
            previous_[0] = previous_[1] = next;
            // Sample both roles before a comparison can change a notifier.
            ref_event = ref_event && two_event_condition_satisfied(
                  vpi_tchk->reference_condition_, condition_readers_[0],
                  condition_values_[0]);
            data_event = data_event && two_event_condition_satisfied(
                  vpi_tchk->data_condition_, condition_readers_[1],
                  condition_values_[1]);
            bool stamp, check;
            combined_conditions(vpi_tchk, condition_readers_, stamp, check);
            process_events(ref_event, data_event, stamp, check, shift_index);
            return;
      }

      int selected_edge = index == 0 ? reference_edge_ : data_edge_;
      bool matched = tchk_event_matches(selected_edge, previous_[index], next);
      const unsigned shift_index = tchk_shift_index(previous_[index], next);
      previous_[index] = next;
      vpiHandle condition = index == 0 ? vpi_tchk->reference_condition_
                                      : vpi_tchk->data_condition_;
      matched = matched && two_event_condition_satisfied(condition,
                                                         condition_readers_[index],
                                                         condition_values_[index]);
      if (!matched) return;
      bool stamp, check;
      combined_conditions(vpi_tchk, condition_readers_, stamp, check);
      process_events(index == 0, index == 1, stamp, check, shift_index);
}

void vvp_fun_tchk_recrem::process_events(bool reference_event, bool data_event,
                                          bool stamp, bool check, unsigned shift_index)
{
      vvp_time64_t now = schedule_simtime();
      if (reference_event && stamp) {
            reference_time_ = now;
            reference_shift_ = shift_index;
            have_reference_ = true;
      }
      if (data_event && stamp) {
            data_time_ = now;
            data_shift_ = shift_index;
            have_data_ = true;
      }

      // With two positive limits, simultaneous events violate in either
      // order. With a zero limit, use the corresponding standalone window:
      // recovery includes zero; removal excludes it. Both-zero never fails.
      // The window clock is the RECREM data event.
      bool recovery_violation = false;
      bool removal_violation = false;
      vvp_time64_t recovery_interval = 0, removal_interval = 0;
      vvp_time64_t recovery_limit = 0, removal_limit = 0;
      if (data_event && check && have_reference_) {
            record_timing_comparison(compared_);
            recovery_limit = window->adjusted(true, shift_index, reference_shift_);
            recovery_interval = now - reference_time_;
            recovery_violation = recovery_interval < recovery_limit;
      }
      if (reference_event && check && have_data_) {
            record_timing_comparison(compared_);
            removal_limit = window->adjusted(false, data_shift_, shift_index);
            removal_interval = now - data_time_;
            bool include_zero = window->adjusted(true, data_shift_, shift_index) != 0
                             && removal_limit != 0;
            removal_violation = (include_zero || removal_interval != 0)
                              && removal_interval < removal_limit;
      }
      // A declaration produces one notification even when an aliased
      // delivery supplies both roles and violates both positive windows.
      if (recovery_violation || removal_violation)
            violation(now, recovery_violation,
                      recovery_violation ? recovery_interval : removal_interval,
                      recovery_violation ? recovery_limit : removal_limit);
}

void vvp_fun_tchk_recrem::violation(vvp_time64_t now, bool recovery,
                                       vvp_time64_t interval, vvp_time64_t limit)
{
      assert(vpi_tchk && vpi_tchk->file_idx_ < file_names.size());
      __vpiScope* scope = vpi_tchk->scope_;
      vpi_printf("Timing violation: $recrem %s at %g (module units), "
                 "interval=%g limit=%g, %s:%u, scope=%s\n",
                 recovery ? "recovery" : "removal",
                 vpip_time_to_scaled_real(now, scope),
                 vpip_time_to_scaled_real(interval, scope),
                 vpip_time_to_scaled_real(limit, scope),
                 file_names[vpi_tchk->file_idx_], vpi_tchk->lineno_,
                 vpi_get_str(vpiFullName, scope));
      notify_timing_violation(vpi_tchk, vpi_tchk->notifier_);
}


vvp_fun_tchk_setuphold::vvp_fun_tchk_setuphold(int reference_edge, int data_edge,
                                               unsigned reference_condition_value,
                                               unsigned data_condition_value)
: vpi_tchk(nullptr), previous_{BIT4_X, BIT4_X},
  reference_edge_(reference_edge), data_edge_(data_edge),
  condition_values_{reference_condition_value, data_condition_value},
  reference_time_(0), data_time_(0), have_reference_(false), have_data_(false)
{
      ++checks_built;
      assert(reference_edge >= -1 && reference_edge <= 1);
      assert(data_edge >= -1 && data_edge <= 1);
      assert(reference_condition_value <= 1 && data_condition_value <= 1);
}

void vvp_fun_tchk_setuphold::recv_vec4(vvp_net_ptr_t port,
                                       const vvp_vector4_t& value,
                                       vvp_context_t)
{
      assert(port.port() < 4 && value.size() == 1 && vpi_tchk);
      if (!window->usable || (window->shifted() && !window->before && !window->after)) return;
      unsigned index = port.port();
      const bool delayed = window->shifted();
      // Time-zero SDF can set the sign before the scheduler resolves the
      // shared transports. Do not timestamp the raw inputs in that interval.
      if ((window->negative && !delayed) || (index >= 2) != delayed) return;
      if (delayed && !delayed_inputs_) {
            // The resolved delayed streams replay time zero. Drop the raw
            // edges and stamps taken before resolution, or a replayed
            // initial value can look like an edge against the raw one.
            delayed_inputs_ = true;
            previous_[0] = previous_[1] = BIT4_X;
            have_reference_ = have_data_ = false;
      }
      if (delayed) index -= 2;
      vvp_bit4_t next = value.value(0);

      // Aliased raw inputs can still have distinct delayed deliveries.
      // Combine roles only when both consume one physical delivery.
      const bool aliased = delayed ? window->clock == window->data
                                   : terminals_alias(vpi_tchk, terminals_);
      if (aliased) {
            if (index != 0) return;
            bool ref_event = tchk_event_matches(reference_edge_, previous_[0], next);
            bool data_event = tchk_event_matches(data_edge_, previous_[0], next);
            const unsigned shift_index = tchk_shift_index(previous_[0], next);
            previous_[0] = previous_[1] = next;
            // Sample both roles before a comparison can change a notifier.
            ref_event = ref_event && two_event_condition_satisfied(
                  vpi_tchk->reference_condition_, condition_readers_[0],
                  condition_values_[0]);
            data_event = data_event && two_event_condition_satisfied(
                  vpi_tchk->data_condition_, condition_readers_[1],
                  condition_values_[1]);
            bool stamp, check;
            combined_conditions(vpi_tchk, condition_readers_, stamp, check);
            process_events(ref_event, data_event, stamp, check, shift_index);
            return;
      }

      int selected_edge = index == 0 ? reference_edge_ : data_edge_;
      bool matched = tchk_event_matches(selected_edge, previous_[index], next);
      const unsigned shift_index = tchk_shift_index(previous_[index], next);
      previous_[index] = next;
      vpiHandle condition = index == 0 ? vpi_tchk->reference_condition_
                                      : vpi_tchk->data_condition_;
      matched = matched && two_event_condition_satisfied(condition,
                                                         condition_readers_[index],
                                                         condition_values_[index]);
      if (!matched) return;
      bool stamp, check;
      combined_conditions(vpi_tchk, condition_readers_, stamp, check);
      process_events(index == 0, index == 1, stamp, check, shift_index);
}

void vvp_fun_tchk_setuphold::process_events(bool reference_event, bool data_event,
                                          bool stamp, bool check, unsigned shift_index)
{
      vvp_time64_t now = schedule_simtime();
      if (reference_event && stamp) {
            reference_time_ = now;
            reference_shift_ = shift_index;
            have_reference_ = true;
      }
      if (data_event && stamp) {
            data_time_ = now;
            data_shift_ = shift_index;
            have_data_ = true;
      }

      // With two positive limits, the combined check includes simultaneous
      // events in either order. With a zero side, retain the corresponding
      // standalone window; two zero limits therefore never violate.
      bool setup_violation = false;
      bool hold_violation = false;
      vvp_time64_t setup_interval = 0, hold_interval = 0;
      vvp_time64_t setup_limit = 0, hold_limit = 0;
      if (reference_event && check && have_data_) {
            record_timing_comparison(compared_);
            setup_limit = window->adjusted(true, shift_index, data_shift_);
            setup_interval = now - data_time_;
            bool include_zero = setup_limit != 0
                             && window->adjusted(false, shift_index, data_shift_) != 0;
            setup_violation = (include_zero || setup_interval != 0)
                            && setup_interval < setup_limit;
      }
      if (data_event && check && have_reference_) {
            record_timing_comparison(compared_);
            hold_limit = window->adjusted(false, reference_shift_, shift_index);
            hold_interval = now - reference_time_;
            hold_violation = hold_interval < hold_limit;
      }
      // A declaration produces one notification even if a single aliased
      // delivery supplies both roles and lies in both positive windows.
      if (setup_violation || hold_violation)
            violation(now, setup_violation,
                      setup_violation ? setup_interval : hold_interval,
                      setup_violation ? setup_limit : hold_limit);
}

void vvp_fun_tchk_setuphold::violation(vvp_time64_t now, bool setup,
                                       vvp_time64_t interval, vvp_time64_t limit)
{
      assert(vpi_tchk && vpi_tchk->file_idx_ < file_names.size());
      __vpiScope* scope = vpi_tchk->scope_;
      vpi_printf("Timing violation: $setuphold %s at %g (module units), "
                 "interval=%g limit=%g, %s:%u, scope=%s\n",
                 setup ? "setup" : "hold",
                 vpip_time_to_scaled_real(now, scope),
                 vpip_time_to_scaled_real(interval, scope),
                 vpip_time_to_scaled_real(limit, scope),
                 file_names[vpi_tchk->file_idx_], vpi_tchk->lineno_,
                 vpi_get_str(vpiFullName, scope));
      notify_timing_violation(vpi_tchk, vpi_tchk->notifier_);
}
