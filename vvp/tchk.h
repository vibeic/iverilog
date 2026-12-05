#ifndef IVL_tchk_H
#define IVL_tchk_H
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

# include "vvp_net.h"
# include <deque>
# include <vector>
# include <memory>

class __vpiScope;
struct __vpiSignal;
class vvp_signal_value;
class __vpiTchkWidth;
class __vpiTchkPeriod;
class __vpiTchkTwoEvent;
class __vpiTchkRecRem;
class __vpiTchkSetupHold;

// The record values use the declaring module's units. Reject values that
// cannot be rounded to its precision and represented in simulator ticks.
bool vpip_tchk_delay_to_ticks(double value, const __vpiScope* scope,
                               vvp_time64_t& ticks);

void vpip_tchk_report();
void vpip_tchk_note_limit_update(bool& supplied);

/* Reads a timing-check condition as vpi_get_value(vpiScalarVal) does, but
 * without the VPI dispatch and the casts on every event. Conditions are
 * deferred VPI lookups, so the handle is resolved at its first read and
 * again if it ever changes. Handles that are not signals, and runs with
 * VPI_TRACE, keep using vpi_get_value(). */
class vvp_tchk_scalar {
    public:
      // vpi0, vpi1, vpiX, vpiZ, vpiH or vpiL.
      int read(vpiHandle handle);
    private:
      vpiHandle handle_ = nullptr;
      __vpiSignal* signal_ = nullptr;
      // An SDF interconnect can move a signal to another node (its value
      // filter moves along), so the node is compared on every read.
      vvp_net_t* node_ = nullptr;
      const vvp_signal_value* value_ = nullptr;
};

/* The signal terminals of a two-terminal check, cast once. Their nodes are
 * compared on every event, as the node of a signal can move (see above). */
struct vvp_tchk_terminals {
      __vpiSignal* reference = nullptr;
      __vpiSignal* data = nullptr;
};

class vvp_fun_tchk_width : public vvp_net_fun_t {
    public:
      vvp_fun_tchk_width(int start_edge, vvp_time64_t limit,
                         vvp_time64_t threshold, unsigned condition_code);
      void recv_vec4(vvp_net_ptr_t port, const vvp_vector4_t& value,
                     vvp_context_t) override;
      // The event after its condition qualified it (see the check bundle).
      void run(int transition);
      __vpiTchkWidth* vpi_tchk;

    private:
      bool compared_ = false;
      // The limit came from vpi_put_delays(), not from the declaration.
      bool limit_supplied_ = false;
      // A disabled check keeps its event history but reports nothing.
      bool enabled_ = true;
      // With the notifier off, a violation is reported but leaves the
      // declared notifier unchanged.
      bool notifier_enabled_ = true;
      vvp_bit4_t previous_;
      unsigned condition_code_;
      int start_edge_;
      int close_edge_;
      vvp_time64_t limit_;
      vvp_time64_t threshold_;
      vvp_time64_t opening_time_;
      bool have_opening_;
      vvp_tchk_scalar condition_reader_;
      void violation(vvp_time64_t now, vvp_time64_t width);
      friend class __vpiTchkWidth;
      friend class vvp_fun_tchk_bundle;
};

class vvp_fun_tchk_period : public vvp_net_fun_t {
    public:
      vvp_fun_tchk_period(int reference_edge, vvp_time64_t limit,
                          unsigned condition_code);
      void recv_vec4(vvp_net_ptr_t port, const vvp_vector4_t& value,
                     vvp_context_t) override;
      // A reference edge after its condition qualified it.
      void run();
      __vpiTchkPeriod* vpi_tchk;

    private:
      bool compared_ = false;
      // The limit came from vpi_put_delays(), not from the declaration.
      bool limit_supplied_ = false;
      // A disabled check keeps its event history but reports nothing.
      bool enabled_ = true;
      // With the notifier off, a violation is reported but leaves the
      // declared notifier unchanged.
      bool notifier_enabled_ = true;
      vvp_bit4_t previous_;
      unsigned condition_code_;
      int reference_edge_;
      vvp_time64_t limit_;
      vvp_time64_t reference_time_;
      bool have_reference_;
      vvp_tchk_scalar condition_reader_;
      void violation(vvp_time64_t now, vvp_time64_t period);
      friend class __vpiTchkPeriod;
      friend class vvp_fun_tchk_bundle;
};

/* Standalone SETUP/HOLD and RECOVERY/REMOVAL share terminal/limit storage.
 * Each kind selects its timestamp role and lower endpoint explicitly. */
class vvp_fun_tchk_two_event : public vvp_net_fun_t {
    public:
      vvp_fun_tchk_two_event(int kind, int reference_edge, int data_edge,
                             vvp_time64_t limit, unsigned reference_condition_value,
                             unsigned data_condition_value);
      void recv_vec4(vvp_net_ptr_t port, const vvp_vector4_t& value,
                     vvp_context_t) override;
      __vpiTchkTwoEvent* vpi_tchk;

    private:
      bool compared_ = false;
      // The limit came from vpi_put_delays(), not from the declaration.
      bool limit_supplied_ = false;
      // A disabled check keeps its event history but reports nothing.
      bool enabled_ = true;
      // With the notifier off, a violation is reported but leaves the
      // declared notifier unchanged.
      bool notifier_enabled_ = true;
      int kind_;
      const char* name() const;
      vvp_bit4_t previous_[2];
      unsigned condition_values_[2];
      int reference_edge_;
      int data_edge_;
      vvp_time64_t limit_;
      vvp_time64_t timestamp_;
      bool have_timestamp_;
      bool signed_hold_ = false;
      vvp_time64_t hold_cutoff_ = 0;
      std::unique_ptr<std::deque<vvp_time64_t>> data_history_;
      vvp_tchk_terminals terminals_;
      // Reference and data event conditions.
      vvp_tchk_scalar condition_readers_[2];
      void process_events(bool reference_event, bool data_event);
      void violation(vvp_time64_t now, vvp_time64_t interval);
      friend class __vpiTchkTwoEvent;
};

/* Standalone WIDTH, PERIOD and SETUP/HOLD/RECOVERY/REMOVAL checks that sit
 * next to each other in the fanout list of one net are replaced there by one
 * bundle, which delivers each value to them in the same order. A library cell
 * declares tens of such checks on its clock, most under conditions that are
 * false at any one time; the bundle walks one compact list instead of a
 * functor per check, reads a WIDTH or PERIOD condition only for an edge that
 * check can act on, and reads a condition shared by several of them once per
 * delivery. Every check is still called, in its own order, for every event
 * it can act on. */
class vvp_fun_tchk_bundle : public vvp_net_fun_t {
    public:
      enum kind_t { WIDTH, PERIOD, TWO_EVENT };
      struct member {
            kind_t kind;
            unsigned port;
            vvp_net_t* net;
            vvp_net_fun_t* fun;
            // The transitions a WIDTH or PERIOD check acts on, and the
            // previous value of its one input, kept here for it.
            int edges[2];
            vvp_bit4_t previous;
            vpiHandle condition;
            unsigned condition_code;
            // Index of the condition in the bundle, -1 for none.
            int condition_index;
      };
      void recv_vec4(vvp_net_ptr_t port, const vvp_vector4_t& value,
                     vvp_context_t context) override;
      // Describe the check at link; false if the bundle cannot take it.
      static bool make_member(vvp_net_ptr_t link, member& out);
      // Take the members, in fanout order.
      void set_members(std::vector<member>& run);

    private:
      std::vector<member> members_;
      // The distinct WIDTH/PERIOD conditions, and the scalar read for each
      // during one delivery (-1: not read yet).
      std::vector<vpiHandle> conditions_;
      std::vector<vvp_tchk_scalar> condition_readers_;
      std::vector<int> condition_values_;
};

// Called when a standalone check input is connected to a net label.
void vpip_tchk_note_input(vvp_net_t* net, unsigned port, const char* label);
// Called when the links are resolved, before the symbol tables are deleted.
void vpip_tchk_bundle_inputs();

// Named delay outputs share a transport stream for each raw scalar source.
// Rising (index 0) and falling (index 1) transitions have separate delays.
class vvp_tchk_transport : public vvp_net_fun_t {
    public:
      explicit vvp_tchk_transport(vvp_net_t* out) : output(out) {}
      void recv_vec4(vvp_net_ptr_t, const vvp_vector4_t&, vvp_context_t) override;
      void deliver(const vvp_vector4_t& value);
      bool shifted() const { return shift[0] || shift[1]; }
      vvp_net_t* output;
      vvp_time64_t shift[2] = {0, 0};
    private:
      vvp_bit4_t last_ = BIT4_X;
      vvp_time64_t due_ = 0;
};

// The shift index of a transition: 0 for rising, 1 for falling.
inline unsigned tchk_shift_index(vvp_bit4_t from, vvp_bit4_t to)
{
      return edge(from, to) > 0 ? 0 : 1;
}

// Clock is the reference event for SETUPHOLD and the data event for RECREM.
struct vvp_tchk_window {
      vvp_tchk_transport* clock;
      vvp_tchk_transport* data;
      vvp_time64_t before;
      vvp_time64_t after;
      bool usable = true;
      const bool hold_interior_tick;
      int negative = 0; // -1: before (setup/recovery); +1: after (hold/removal).
      // Selected edges (1 posedge, -1 negedge, 0 any) of clock and data.
      int clock_edge = 0, data_edge = 0;

      vvp_tchk_window(vvp_tchk_transport* clk, vvp_tchk_transport* dat,
                      vvp_time64_t lim_before, vvp_time64_t lim_after,
                      int clk_edge, int dat_edge, bool use_hold_interior_tick = false)
            : clock(clk), data(dat), before(lim_before), after(lim_after),
              hold_interior_tick(use_hold_interior_tick), clock_edge(clk_edge), data_edge(dat_edge) {}
      bool shifted() const { return clock->shifted() || data->shifted(); }
      // Indexes select the rise/fall shifts of the compared transitions.
      vvp_time64_t adjusted(bool before_side, unsigned clock_index,
                            unsigned data_index) const;
      bool set(vvp_time64_t before, vvp_time64_t after, int sign);
};

void vpip_tchk_resolve_delays(std::vector<vvp_tchk_window*>& windows);

/* A combined declaration is one observable timing check, with independent
 * reference/data histories and recovery/removal limits. */
class vvp_fun_tchk_recrem : public vvp_net_fun_t {
    public:
      vvp_fun_tchk_recrem(int reference_edge, int data_edge,
                             unsigned reference_condition_value,
                             unsigned data_condition_value);
      void recv_vec4(vvp_net_ptr_t port, const vvp_vector4_t& value,
                     vvp_context_t) override;
      __vpiTchkRecRem* vpi_tchk;
      std::unique_ptr<vvp_tchk_window> window;

    private:
      bool compared_ = false;
      bool limit_supplied_ = false;
      vvp_bit4_t previous_[2];
      int reference_edge_, data_edge_;
      unsigned condition_values_[2];
      vvp_time64_t reference_time_, data_time_;
      bool have_reference_, have_data_;
      bool delayed_inputs_ = false;
      unsigned reference_shift_ = 0, data_shift_ = 0;
      vvp_tchk_terminals terminals_;
      // Reference, data, timestamp and timecheck conditions.
      vvp_tchk_scalar condition_readers_[4];
      // Stamp and check are the timestamp/timecheck conditions at the event.
      void process_events(bool reference_event, bool data_event,
                          bool stamp, bool check, unsigned shift_index);
      void violation(vvp_time64_t now, bool recovery, vvp_time64_t interval,
                     vvp_time64_t limit);
      friend class __vpiTchkRecRem;
};

/* A combined declaration is one observable timing check, with independent
 * reference/data histories and setup/hold limits. */
class vvp_fun_tchk_setuphold : public vvp_net_fun_t {
    public:
      vvp_fun_tchk_setuphold(int reference_edge, int data_edge,
                             unsigned reference_condition_value,
                             unsigned data_condition_value);
      void recv_vec4(vvp_net_ptr_t port, const vvp_vector4_t& value,
                     vvp_context_t) override;
      __vpiTchkSetupHold* vpi_tchk;
      std::unique_ptr<vvp_tchk_window> window;

    private:
      bool compared_ = false;
      bool limit_supplied_ = false;
      vvp_bit4_t previous_[2];
      int reference_edge_, data_edge_;
      unsigned condition_values_[2];
      vvp_time64_t reference_time_, data_time_;
      bool have_reference_, have_data_;
      bool delayed_inputs_ = false;
      unsigned reference_shift_ = 0, data_shift_ = 0;
      vvp_tchk_terminals terminals_;
      // Reference, data, timestamp and timecheck conditions.
      vvp_tchk_scalar condition_readers_[4];
      // Stamp and check are the timestamp/timecheck conditions at the event.
      void process_events(bool reference_event, bool data_event,
                          bool stamp, bool check, unsigned shift_index);
      void violation(vvp_time64_t now, bool setup, vvp_time64_t interval,
                     vvp_time64_t limit);
      friend class __vpiTchkSetupHold;
};

#endif
