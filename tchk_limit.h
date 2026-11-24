#ifndef IVL_tchk_limit_H
#define IVL_tchk_limit_H
/*
 * Copyright (c) 2026 Stephen Williams (steve@icarus.com)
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

# include <cmath>

/*
 * Whether a timing-check limit, in its module's units, can be represented in
 * 64-bit simulator ticks. local_shift is module units minus module precision,
 * global_shift is module precision minus simulation precision. vvp rejects a
 * limit for which this is false; the compiler uses the same test so that it
 * never emits a check vvp would reject.
 */
inline bool tchk_limit_representable(double value, int local_shift,
                                      int global_shift)
{
      if (!std::isfinite(value) || value < 0 || local_shift < 0 || global_shift < 0)
            return false;
      double scaled = value * pow(10.0, local_shift);
      if (!std::isfinite(scaled)) return false;
      // Match the ordinary module-delay rounding before checking overflow.
      double rounded = floor(scaled + 0.5);
      long double total = (long double) rounded * powl(10.0L, global_shift);
      return std::isfinite(total) && total < ldexpl(1.0L, 64);
}

#endif /* IVL_tchk_limit_H */
