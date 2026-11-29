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
# include "delay.h"
# include "schedule.h"
# include "vpi_priv.h"

/* The supported case-equality qualifier has a small, standard expression
 * graph. It is descriptive metadata: timing evaluation still uses the
 * existing condition signal and wanted value in the timing-check functor. */
class __vpiTchkCondition : public __vpiHandle {
    public:
      __vpiTchkCondition(vpiHandle signal, unsigned wanted)
      : wanted_(wanted)
      {
            operands_[0] = signal;
            operands_[1] = vpip_make_binary_const(1, wanted ? "1" : "0");
      }

      ~__vpiTchkCondition() override
      {
            delete operands_[1];
      }

      __vpiTchkCondition(const __vpiTchkCondition&) = delete;
      __vpiTchkCondition& operator=(const __vpiTchkCondition&) = delete;

      int get_type_code(void) const override { return vpiOperation; }

      int vpi_get(int code) override
      {
            switch (code) {
                case vpiOpType: return vpiCaseEqOp;
                case vpiSize: return 1;
                case vpiSigned: return 0;
                default: return vpiUndefined;
            }
      }

      char* vpi_get_str(int code) override
      {
            if (code == vpiOpType)
                  return const_cast<char*>("vpiCaseEqOp");
            if (code != vpiDecompile) return nullptr;
            const char* name = ::vpi_get_str(vpiName, operands_[0]);
            if (!name) return nullptr;
            // Escaping also handles local identifiers containing punctuation.
            decompile_ = "\\";
            decompile_ += name;
            decompile_ += wanted_ ? " === 1'b1" : " === 1'b0";
            return const_cast<char*>(decompile_.c_str());
      }

      vpiHandle vpi_iterate(int code) override
      {
            return code == vpiOperand
                  ? vpip_make_iterator(2, operands_, false) : nullptr;
      }

      void vpi_get_value(p_vpi_value value) override
      {
            s_vpi_value input;
            input.format = vpiScalarVal;
            operands_[0]->vpi_get_value(&input);
            bool equal = input.value.scalar == (wanted_ ? vpi1 : vpi0);
            vvp_vector4_t result(1, equal ? BIT4_1 : BIT4_0);
            vpip_vec4_get_value(result, 1, false, value);
      }

    private:
      vpiHandle operands_[2];
      unsigned wanted_;
      std::string decompile_;
};

__vpiTchkRefTerm::__vpiTchkRefTerm(int edge_val, vpiHandle expr,
                                 vpiHandle condition, unsigned condition_mode)
: edge_(edge_val), expr_(expr), condition_(condition), owns_condition_(false),
  condition_signal_(condition), condition_value_(condition_mode == 0 ? 0 : 1)
{
      if (condition && condition_mode != 2) {
            condition_ = new __vpiTchkCondition(condition, condition_mode);
            owns_condition_ = true;
      }
}

__vpiTchkRefTerm::~__vpiTchkRefTerm()
{
      if (owns_condition_) delete condition_;
}

__vpiTchkWidth::__vpiTchkWidth(__vpiScope* scope, unsigned file_idx,
                               unsigned lineno, vvp_fun_tchk_width* fun, unsigned condition_form)
: reference_(nullptr), notifier_(nullptr), condition_(nullptr),
  condition_form_(condition_form), scope_(scope),
  file_idx_(file_idx),
  lineno_(lineno), fun_(fun), reference_term_(nullptr)
{
}

__vpiTchkWidth::~__vpiTchkWidth()
{
      delete reference_term_;
}

int __vpiTchkWidth::vpi_get(int code)
{
      switch (code) {
          case vpiTchkType: return vpiWidth;
          case _vpiTchkLimitSupplied: return fun_->limit_supplied_;
          case _vpiTchkEnabled: return fun_->enabled_;
          case _vpiTchkNotifierEnabled: return fun_->notifier_enabled_;
          case vpiLineNo: return lineno_;
          default: return vpiUndefined;
      }
}

vpiHandle __vpiTchkWidth::vpi_handle(int code)
{
      switch (code) {
          case vpiScope: return scope_;
          case vpiModule: return scope_;
          case vpiTchkNotifier: return notifier_;
          case vpiTchkRefTerm:
            if (!reference_term_ && reference_)
                  reference_term_ = new __vpiTchkRefTerm(
                        fun_->start_edge_ == 1 ? vpiPosedge : vpiNegedge,
                        reference_, condition_form_ == 3 ? nullptr : condition_, condition_form_);
            return reference_term_;
          case vpiTchkDataTerm: return nullptr;
          default: return nullptr;
      }
}

void __vpiTchkWidth::vpi_get_delays(p_vpi_delay delays)
{
      if (!delays || delays->no_of_delays != 1 || !delays->da) return;
      delays->da[0].type = delays->time_type;
      if (delays->time_type == vpiScaledRealTime) {
            delays->da[0].real = vpip_time_to_scaled_real(fun_->limit_, scope_);
      } else if (delays->time_type == vpiSimTime) {
            delays->da[0].high = fun_->limit_ >> 32;
            delays->da[0].low = fun_->limit_ & 0xffffffff;
      }
}

void __vpiTchkWidth::vpi_put_delays(p_vpi_delay delays)
{
      if (!delays || delays->no_of_delays != 1 || !delays->da ||
          delays->mtm_flag || delays->append_flag || delays->pulsere_flag) return;
      vvp_time64_t value;
      if (delays->time_type == vpiScaledRealTime) {
            if (!vpip_tchk_delay_to_ticks(delays->da[0].real, scope_, value)) {
                  vpi_printf("VPI ERROR: invalid WIDTH limit\n");
                  return;
            }
      } else if (delays->time_type == vpiSimTime) {
            value = ((vvp_time64_t) delays->da[0].high << 32) | delays->da[0].low;
      } else return;
      fun_->limit_ = value;
      vpip_tchk_note_limit_update(fun_->limit_supplied_);
      fun_->enabled_ = true;
}

__vpiTchkPeriod::__vpiTchkPeriod(__vpiScope* scope, unsigned file_idx,
                               unsigned lineno, vvp_fun_tchk_period* fun, unsigned condition_form)
: reference_(nullptr), notifier_(nullptr), condition_(nullptr),
  condition_form_(condition_form), scope_(scope),
  file_idx_(file_idx),
  lineno_(lineno), fun_(fun), reference_term_(nullptr)
{
}

__vpiTchkPeriod::~__vpiTchkPeriod()
{
      delete reference_term_;
}

int __vpiTchkPeriod::vpi_get(int code)
{
      switch (code) {
          case vpiTchkType: return vpiPeriod;
          case _vpiTchkLimitSupplied: return fun_->limit_supplied_;
          case _vpiTchkEnabled: return fun_->enabled_;
          case _vpiTchkNotifierEnabled: return fun_->notifier_enabled_;
          case vpiLineNo: return lineno_;
          default: return vpiUndefined;
      }
}

vpiHandle __vpiTchkPeriod::vpi_handle(int code)
{
      switch (code) {
          case vpiScope: return scope_;
          case vpiModule: return scope_;
          case vpiTchkNotifier: return notifier_;
          case vpiTchkRefTerm:
            if (!reference_term_ && reference_)
                  reference_term_ = new __vpiTchkRefTerm(
                        fun_->reference_edge_ == 1 ? vpiPosedge : vpiNegedge,
                        reference_, condition_form_ == 3 ? nullptr : condition_, condition_form_);
            return reference_term_;
          case vpiTchkDataTerm: return nullptr;
          default: return nullptr;
      }
}

void __vpiTchkPeriod::vpi_get_delays(p_vpi_delay delays)
{
      if (!delays || delays->no_of_delays != 1 || !delays->da) return;
      delays->da[0].type = delays->time_type;
      if (delays->time_type == vpiScaledRealTime) {
            delays->da[0].real = vpip_time_to_scaled_real(fun_->limit_, scope_);
      } else if (delays->time_type == vpiSimTime) {
            delays->da[0].high = fun_->limit_ >> 32;
            delays->da[0].low = fun_->limit_ & 0xffffffff;
      }
}

void __vpiTchkPeriod::vpi_put_delays(p_vpi_delay delays)
{
      if (!delays || delays->no_of_delays != 1 || !delays->da ||
          delays->mtm_flag || delays->append_flag || delays->pulsere_flag) return;
      vvp_time64_t value;
      if (delays->time_type == vpiScaledRealTime) {
            if (!vpip_tchk_delay_to_ticks(delays->da[0].real, scope_, value)) {
                  vpi_printf("VPI ERROR: invalid PERIOD limit\n");
                  return;
            }
      } else if (delays->time_type == vpiSimTime) {
            value = ((vvp_time64_t) delays->da[0].high << 32) | delays->da[0].low;
      } else return;
      fun_->limit_ = value;
      vpip_tchk_note_limit_update(fun_->limit_supplied_);
      fun_->enabled_ = true;
}

__vpiTchkTwoEvent::__vpiTchkTwoEvent(__vpiScope* scope, unsigned file_idx,
                                     unsigned lineno,
                                     vvp_fun_tchk_two_event* fun)
: reference_(nullptr), data_(nullptr), notifier_(nullptr),
  reference_condition_(nullptr), data_condition_(nullptr),
  reference_condition_mode_(2), data_condition_mode_(2), scope_(scope),
  file_idx_(file_idx), lineno_(lineno), fun_(fun),
  reference_term_(nullptr), data_term_(nullptr)
{
}

__vpiTchkTwoEvent::~__vpiTchkTwoEvent()
{
      delete reference_term_;
      delete data_term_;
}

int __vpiTchkTwoEvent::vpi_get(int code)
{
      switch (code) {
          case vpiTchkType: return fun_->kind_;
          case _vpiTchkLimitSupplied: return fun_->limit_supplied_;
          case _vpiTchkEnabled: return fun_->enabled_;
          case _vpiTchkNotifierEnabled: return fun_->notifier_enabled_;
          case _vpiTchkSignedHold: return fun_->signed_hold_;
          case vpiLineNo: return lineno_;
          default: return vpiUndefined;
      }
}

static int tchk_vpi_edge(int selected_edge)
{
      if (selected_edge == 1) return vpiPosedge;
      if (selected_edge == -1) return vpiNegedge;
      return vpiNoEdge;
}

vpiHandle __vpiTchkTwoEvent::vpi_handle(int code)
{
      switch (code) {
          case vpiScope: return scope_;
          case vpiModule: return scope_;
          case vpiTchkNotifier: return notifier_;
          case vpiTchkRefTerm:
            if (!reference_term_ && reference_)
                  reference_term_ = new __vpiTchkRefTerm(
                        tchk_vpi_edge(fun_->reference_edge_), reference_,
                        reference_condition_, reference_condition_mode_);
            return reference_term_;
          case vpiTchkDataTerm:
            if (!data_term_ && data_)
                  data_term_ = new __vpiTchkRefTerm(
                        tchk_vpi_edge(fun_->data_edge_), data_,
                        data_condition_, data_condition_mode_);
            return data_term_;
          default: return nullptr;
      }
}

void __vpiTchkTwoEvent::vpi_get_delays(p_vpi_delay delays)
{
      if (!delays || delays->no_of_delays != 1 || !delays->da) return;
      delays->da[0].type = delays->time_type;
      if (delays->time_type == vpiScaledRealTime) {
            delays->da[0].real = vpip_time_to_scaled_real(fun_->limit_, scope_);
      } else if (delays->time_type == vpiSimTime) {
            delays->da[0].high = fun_->limit_ >> 32;
            delays->da[0].low = fun_->limit_ & 0xffffffff;
      }
}

void __vpiTchkTwoEvent::vpi_put_delays(p_vpi_delay delays)
{
      if (!delays || !delays->da ||
          delays->mtm_flag || delays->append_flag || delays->pulsere_flag) return;
      if (delays->time_type == _vpiTchkSignedHold) {
            if (delays->no_of_delays != 2 || schedule_simtime() != 0 ||
                fun_->signed_hold_ || (fun_->kind_ != vpiSetup && fun_->kind_ != vpiHold))
                  return;
            const auto setup = ((vvp_time64_t) delays->da[0].high << 32) | delays->da[0].low;
            const auto cutoff = ((vvp_time64_t) delays->da[1].high << 32) | delays->da[1].low;
            if (setup < cutoff) return;
            if (fun_->kind_ == vpiSetup) {
                  fun_->limit_ = setup;
                  if (cutoff) {
                        fun_->hold_cutoff_ = cutoff;
                        fun_->data_history_.reset(new std::deque<vvp_time64_t>);
                        if (fun_->have_timestamp_)
                              fun_->data_history_->push_back(fun_->timestamp_);
                  }
            } else {
                  // This half of the pair has no independent post-clock window.
                  fun_->limit_ = 0;
            }
            fun_->signed_hold_ = true;
            vpip_tchk_note_limit_update(fun_->limit_supplied_);
            fun_->enabled_ = true;
            return;
      }
      if (delays->no_of_delays != 1 || fun_->signed_hold_) return;
      vvp_time64_t value;
      if (delays->time_type == vpiScaledRealTime) {
            if (!vpip_tchk_delay_to_ticks(delays->da[0].real, scope_, value)) {
                  vpi_printf("VPI ERROR: invalid %s limit\n",
                             fun_->kind_ == vpiSetup ? "SETUP" :
                             fun_->kind_ == vpiHold ? "HOLD" :
                             fun_->kind_ == vpiRecovery ? "RECOVERY" : "REMOVAL");
                  return;
            }
      } else if (delays->time_type == vpiSimTime) {
            value = ((vvp_time64_t) delays->da[0].high << 32) | delays->da[0].low;
      } else return;
      fun_->limit_ = value;
      vpip_tchk_note_limit_update(fun_->limit_supplied_);
      fun_->enabled_ = true;
}

int __vpiTchkRefTerm::vpi_get(int code)
{
      switch (code) {
          case vpiEdge: return edge_;
          case _vpiTchkConditionValue:
            return condition_signal_ ? (int) condition_value_ : vpiUndefined;
          default: return vpiUndefined;
      }
}

vpiHandle __vpiTchkRefTerm::vpi_handle(int code)
{
      switch (code) {
          case vpiExpr: return expr_;
          case vpiCondition: return condition_;
          case _vpiTchkCondition: return condition_signal_;
          default: return nullptr;
      }
}


__vpiTchkRecRem::__vpiTchkRecRem(__vpiScope* scope, unsigned file_idx,
                                       unsigned lineno,
                                       vvp_fun_tchk_recrem* fun)
: reference_(nullptr), data_(nullptr), notifier_(nullptr),
  reference_condition_(nullptr), data_condition_(nullptr),
  reference_condition_mode_(1), data_condition_mode_(1),
  timestamp_condition_(nullptr), timecheck_condition_(nullptr), scope_(scope),
  file_idx_(file_idx), lineno_(lineno), fun_(fun),
  reference_term_(nullptr), data_term_(nullptr)
{
}

__vpiTchkRecRem::~__vpiTchkRecRem()
{
      delete reference_term_;
      delete data_term_;
}

int __vpiTchkRecRem::vpi_get(int code)
{
      switch (code) {
          case vpiTchkType: return vpiRecrem;
          case _vpiTchkLimitSupplied: return fun_->limit_supplied_;
          case vpiLineNo: return lineno_;
          default: return vpiUndefined;
      }
}

vpiHandle __vpiTchkRecRem::vpi_handle(int code)
{
      switch (code) {
          case vpiScope: return scope_;
          case vpiModule: return scope_;
          case vpiTchkNotifier: return notifier_;
          case vpiTchkRefTerm:
            if (!reference_term_ && reference_)
                  reference_term_ = new __vpiTchkRefTerm(
                        tchk_vpi_edge(fun_->reference_edge_), reference_,
                        reference_condition_, reference_condition_mode_);
            return reference_term_;
          case vpiTchkDataTerm:
            if (!data_term_ && data_)
                  data_term_ = new __vpiTchkRefTerm(
                        tchk_vpi_edge(fun_->data_edge_), data_,
                        data_condition_, data_condition_mode_);
            return data_term_;
          default: return nullptr;
      }
}

void __vpiTchkRecRem::vpi_get_delays(p_vpi_delay delays)
{
      if (!delays || delays->no_of_delays != 2 || !delays->da) return;
      vvp_time64_t values[2] = {fun_->recovery_limit_, fun_->removal_limit_};
      for (unsigned idx = 0; idx < 2; idx += 1) {
            delays->da[idx].type = delays->time_type;
            if (delays->time_type == vpiScaledRealTime) {
                  delays->da[idx].real = vpip_time_to_scaled_real(values[idx], scope_);
            } else if (delays->time_type == vpiSimTime) {
                  delays->da[idx].high = values[idx] >> 32;
                  delays->da[idx].low = values[idx] & 0xffffffff;
            }
      }
}

void __vpiTchkRecRem::vpi_put_delays(p_vpi_delay delays)
{
      if (!delays || delays->no_of_delays != 2 || !delays->da ||
          delays->mtm_flag || delays->append_flag || delays->pulsere_flag) return;
      vvp_time64_t values[2];
      for (unsigned idx = 0; idx < 2; idx += 1) {
            if (delays->time_type == vpiScaledRealTime) {
                  if (!vpip_tchk_delay_to_ticks(delays->da[idx].real, scope_, values[idx])) {
                        vpi_printf("VPI ERROR: invalid RECREM %s limit\n",
                                   idx == 0 ? "recovery" : "removal");
                        return;
                  }
            } else if (delays->time_type == vpiSimTime) {
                  values[idx] = ((vvp_time64_t) delays->da[idx].high << 32)
                              | delays->da[idx].low;
            } else return;
      }
      // Validate both slots before writing either one.
      fun_->recovery_limit_ = values[0];
      fun_->removal_limit_ = values[1];
      vpip_tchk_note_limit_update(fun_->limit_supplied_);
}


__vpiTchkSetupHold::__vpiTchkSetupHold(__vpiScope* scope, unsigned file_idx,
                                       unsigned lineno,
                                       vvp_fun_tchk_setuphold* fun)
: reference_(nullptr), data_(nullptr), notifier_(nullptr),
  reference_condition_(nullptr), data_condition_(nullptr),
  reference_condition_mode_(1), data_condition_mode_(1),
  timestamp_condition_(nullptr), timecheck_condition_(nullptr), scope_(scope),
  file_idx_(file_idx), lineno_(lineno), fun_(fun),
  reference_term_(nullptr), data_term_(nullptr)
{
}

__vpiTchkSetupHold::~__vpiTchkSetupHold()
{
      delete reference_term_;
      delete data_term_;
}

int __vpiTchkSetupHold::vpi_get(int code)
{
      switch (code) {
          case vpiTchkType: return vpiSetupHold;
          case _vpiTchkSignedHold: return fun_->signed_data_history_ != nullptr;
          case _vpiTchkLimitSupplied: return fun_->limit_supplied_;
          case vpiLineNo: return lineno_;
          default: return vpiUndefined;
      }
}

vpiHandle __vpiTchkSetupHold::vpi_handle(int code)
{
      switch (code) {
          case vpiScope: return scope_;
          case vpiModule: return scope_;
          case vpiTchkNotifier: return notifier_;
          case vpiTchkRefTerm:
            if (!reference_term_ && reference_)
                  reference_term_ = new __vpiTchkRefTerm(
                        tchk_vpi_edge(fun_->reference_edge_), reference_,
                        reference_condition_, reference_condition_mode_);
            return reference_term_;
          case vpiTchkDataTerm:
            if (!data_term_ && data_)
                  data_term_ = new __vpiTchkRefTerm(
                        tchk_vpi_edge(fun_->data_edge_), data_,
                        data_condition_, data_condition_mode_);
            return data_term_;
          default: return nullptr;
      }
}

void __vpiTchkSetupHold::vpi_get_delays(p_vpi_delay delays)
{
      if (!delays || delays->no_of_delays != 2 || !delays->da) return;
      vvp_time64_t values[2] = {fun_->setup_limit_, fun_->hold_limit_};
      for (unsigned idx = 0; idx < 2; idx += 1) {
            delays->da[idx].type = delays->time_type;
            if (delays->time_type == vpiScaledRealTime) {
                  delays->da[idx].real = vpip_time_to_scaled_real(values[idx], scope_);
            } else if (delays->time_type == vpiSimTime) {
                  delays->da[idx].high = values[idx] >> 32;
                  delays->da[idx].low = values[idx] & 0xffffffff;
            }
      }
}

void __vpiTchkSetupHold::vpi_put_delays(p_vpi_delay delays)
{
      if (!delays || delays->no_of_delays != 2 || !delays->da ||
          delays->mtm_flag || delays->append_flag || delays->pulsere_flag) return;
      vvp_time64_t values[2];
      for (unsigned idx = 0; idx < 2; idx += 1) {
            if (delays->time_type == vpiScaledRealTime) {
                  if (!vpip_tchk_delay_to_ticks(delays->da[idx].real, scope_, values[idx])) {
                        vpi_printf("VPI ERROR: invalid SETUPHOLD %s limit\n",
                                   idx == 0 ? "setup" : "hold");
                        return;
                  }
            } else if (delays->time_type == vpiSimTime ||
                       delays->time_type == _vpiTchkSignedHold) {
                  values[idx] = ((vvp_time64_t) delays->da[idx].high << 32)
                              | delays->da[idx].low;
            } else return;
      }
      const bool signed_hold = delays->time_type == _vpiTchkSignedHold;
      if (signed_hold) {
            if (schedule_simtime() != 0 || values[0] < values[1] ||
                fun_->signed_data_history_)
                  return;
            if (fun_->data_copy) {
                  auto*delay = dynamic_cast<vvp_fun_delay*>(fun_->data_copy->fun);
                  assert(delay);
                  // A negative HOLD delays data by its magnitude. The
                  // reference remains undelayed, and checks see raw events.
                  delay->add_timing_check_delay(fun_->data_edge_, values[1]);
            }
            fun_->signed_data_history_.reset(new std::deque<vvp_time64_t>);
      } else if (fun_->signed_data_history_) {
            vpi_printf("VPI ERROR: cannot overwrite a signed SETUPHOLD window\n");
            return;
      }
      fun_->setup_limit_ = values[0];
      fun_->hold_limit_ = values[1];
      vpip_tchk_note_limit_update(fun_->limit_supplied_);
}

/* vpiIntVal 0 disables violation reports (and notifier toggles) of a timing
 * check; any other value enables it again. A supplied limit re-enables it.
 * vpiScalarVal vpi0 keeps reports but leaves the notifier unchanged; vpi1
 * restores the notifier. */
static bool tchk_enable_value(p_vpi_value val, bool& enabled, bool& notifier)
{
      if (!val) return false;
      if (val->format == vpiIntVal) {
            enabled = val->value.integer != 0;
            return true;
      }
      if (val->format == vpiScalarVal &&
          (val->value.scalar == vpi0 || val->value.scalar == vpi1)) {
            notifier = val->value.scalar == vpi1;
            return true;
      }
      return false;
}

vpiHandle __vpiTchkWidth::vpi_put_value(p_vpi_value val, int)
{
      tchk_enable_value(val, fun_->enabled_, fun_->notifier_enabled_);
      return nullptr;
}

vpiHandle __vpiTchkPeriod::vpi_put_value(p_vpi_value val, int)
{
      tchk_enable_value(val, fun_->enabled_, fun_->notifier_enabled_);
      return nullptr;
}

vpiHandle __vpiTchkTwoEvent::vpi_put_value(p_vpi_value val, int)
{
      tchk_enable_value(val, fun_->enabled_, fun_->notifier_enabled_);
      return nullptr;
}
