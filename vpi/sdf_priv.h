#ifndef IVL_sdf_priv_h
#define IVL_sdf_priv_h
/*
 * Copyright (c) 2007-2023 Stephen Williams (steve@icarus.com)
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

# include  <stdio.h>
# include  <stdbool.h>

/*
 * Invoke the parser to parse the opened SDF file. The fd is the SDF
 * file already opened and ready for reading. The path is the path to
 * the file and is only used for error messages.
 */
extern void sdf_process_file(FILE*fd, const char*path);

extern int sdf_flag_warning;
extern int sdf_flag_inform;

extern int sdf_min_typ_max;

/* SDF delay scaling requested via the $sdf_annotate scale_factors and
 * scale_type arguments. sdf_scale_active is 0 when no scaling was asked
 * for. sdf_scale_mult holds the [min, typ, max] multipliers and
 * sdf_scale_type selects which SDF corner the multipliers are applied to.
 *
 * vibeic fork -- MAINTENANCE NOTE, read before "reverting" either feature.
 * SDF_SCALE_FROM_MTM is the default, and it means "scale whichever corner
 * the mtm_spec selection already chose". That makes the scale_factors /
 * scale_type support (f5171392a) and the mtm_spec support (dd8db6769)
 * COUPLED through this one value: disabling the mtm_spec recogniser turns
 * BOTH ivtest sdf_mtm and ivtest sdf_scale red, because the scale path
 * falls through to a selection that no longer happens.
 *
 * Consequence for anyone auditing these patches: "revert commit X alone" is
 * NOT well defined here. Five fork commits rewrote vpi/sys_sdf.c within a
 * few hours (dd8db6769, f5171392a, f36276fd4, f3125b159, 06b964c67) and the
 * earlier three no longer reverse-apply against the current file. To test
 * whether one of them is still load-bearing, disable its MECHANISM -- make
 * its recogniser return -1, or take its branch out with if (0) -- and run
 * the suite. Do not try to un-apply the commit; you will get a half-reverted
 * file and a .rej, and every result after that is meaningless. */
enum sdf_scale_from {
      SDF_SCALE_FROM_MTM     = 0,
      SDF_SCALE_FROM_MINIMUM = 1,
      SDF_SCALE_FROM_TYPICAL = 2,
      SDF_SCALE_FROM_MAXIMUM = 3
};

extern int    sdf_scale_active;
extern double sdf_scale_mult[3];
extern int    sdf_scale_type;

/* Set while a (INCREMENT ...) delay definition is being processed, clear
 * for (ABSOLUTE ...). An absolute delay replaces the delay already on the
 * path; an increment adds to it. */
extern int sdf_delay_increment;

/* ****
 * These functions are called by the parser to process the SDF file as
 * it is parsed.
 */

struct sdf_delay_s {
      int defined;
      double value;
};

struct sdf_delval_list_s {
      int count;
      struct sdf_delay_s val[12];
};

struct port_with_edge_s {
      int vpi_edge;
      char*string_val;
};

struct interconnect_port_s {
      char* name;
      bool has_index;
      int index; // invalid if has_index is false
};

extern void sdf_select_instance(const char*celltype, const char*inst,
                                const int sdf_lineno);

extern void sdf_iopath_delays(int vpi_edge, const char*src, const char*dst,
                              const struct sdf_delval_list_s*delval,
                              const int sdf_lineno);

/* Conditional IOPATH: (COND <expr> (IOPATH ...)) and (CONDELSE (IOPATH ...)).
 * The SDF condition selects a state-dependent (conditional) module path.
 * iverilog's VPI layer does not expose the modpath condition, so the SDF
 * condition expression cannot in general be matched to a specific
 * conditional modpath. This annotates the UNAMBIGUOUS case exactly: when
 * the src/dst/edge selects a single modpath, that modpath (its own runtime
 * condition already gates when the delay applies) is annotated. When more
 * than one modpath matches, the correct one cannot be picked without
 * condition matching, so it is skipped with a warning rather than
 * annotating the wrong path(s). cond_kind is "COND" or "CONDELSE" for
 * diagnostics. */
extern void sdf_cond_iopath_delays(int vpi_edge, const char*src, const char*dst,
                                   const struct sdf_delval_list_s*delval,
                                   const int sdf_lineno, const char*cond_kind);

extern void sdf_interconnect_delays(struct interconnect_port_s port1,
                                    struct interconnect_port_s port2,
                                    const struct sdf_delval_list_s*delval_list,
                                    const int sdf_lineno);

#endif /* IVL_sdf_priv_h */

