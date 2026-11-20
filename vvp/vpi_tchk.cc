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
# include "vpi_priv.h"

__vpiTchkWidth::__vpiTchkWidth(__vpiScope* scope, unsigned file_idx,
                               unsigned lineno, vvp_fun_tchk_width* fun)
: reference_(nullptr), notifier_(nullptr), condition_(nullptr), scope_(scope),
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
                        reference_, condition_, fun_->condition_value_);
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
      fun_->limit_supplied_ = true;
      fun_->enabled_ = true;
}

__vpiTchkPeriod::__vpiTchkPeriod(__vpiScope* scope, unsigned file_idx,
                               unsigned lineno, vvp_fun_tchk_period* fun)
: reference_(nullptr), notifier_(nullptr), condition_(nullptr), scope_(scope),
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
                        reference_, condition_, fun_->condition_value_);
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
      fun_->limit_supplied_ = true;
      fun_->enabled_ = true;
}

__vpiTchkTwoEvent::__vpiTchkTwoEvent(__vpiScope* scope, unsigned file_idx,
                                     unsigned lineno,
                                     vvp_fun_tchk_two_event* fun)
: reference_(nullptr), data_(nullptr), notifier_(nullptr),
  reference_condition_(nullptr), data_condition_(nullptr), scope_(scope),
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
                        reference_condition_, fun_->condition_values_[0]);
            return reference_term_;
          case vpiTchkDataTerm:
            if (!data_term_ && data_)
                  data_term_ = new __vpiTchkRefTerm(
                        tchk_vpi_edge(fun_->data_edge_), data_,
                        data_condition_, fun_->condition_values_[1]);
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
      if (!delays || delays->no_of_delays != 1 || !delays->da ||
          delays->mtm_flag || delays->append_flag || delays->pulsere_flag) return;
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
      fun_->limit_supplied_ = true;
      fun_->enabled_ = true;
}

int __vpiTchkRefTerm::vpi_get(int code)
{
      switch (code) {
          case vpiEdge: return edge_;
          case _vpiTchkConditionValue:
            return condition_ ? (int) condition_value_ : vpiUndefined;
          default: return vpiUndefined;
      }
}

vpiHandle __vpiTchkRefTerm::vpi_handle(int code)
{
      switch (code) {
          case vpiExpr: return expr_;
          case _vpiTchkCondition: return condition_;
          default: return nullptr;
      }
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
