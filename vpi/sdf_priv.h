#ifndef IVL_sdf_priv_h
#define IVL_sdf_priv_h
/*
 * Copyright (c) 2007-2026 Stephen Williams (steve@icarus.com)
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

/* The timescale given in the SDF file header, expressed in seconds
   (for example 1ps is 1.0e-12). IEEE 1497 makes 1ns the default when the
   header contains no (TIMESCALE ...) entry. */
extern double sdf_timescale;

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

/* Timing COND identity is separate from IOPATH condition expressions. */
enum sdf_tchk_cond_kind {
      SDF_TCHK_COND_NONE,
      SDF_TCHK_COND_UNSUPPORTED,
      SDF_TCHK_COND_BARE,
      SDF_TCHK_COND_EQ0,
      SDF_TCHK_COND_EQ1
};

struct sdf_tchk_condition_s {
      enum sdf_tchk_cond_kind kind;
      char*name;
      int logical_not_line;
};

struct sdf_tchk_port_s {
      struct port_with_edge_s port;
      struct sdf_tchk_condition_s condition;
};

struct interconnect_port_s {
      char* name;
      bool has_index;
      int index; // invalid if has_index is false
};

extern void sdf_finish_cell(void);
extern void sdf_select_instance(const char*celltype, const char*inst,
                                const int sdf_lineno);

extern void sdf_iopath_delays(int vpi_edge, const char*src, const char*dst,
                              const struct sdf_delval_list_s*delval,
                              const int sdf_lineno);

/* Conditional IOPATH: (COND <expr> (IOPATH ...)) and (CONDELSE (IOPATH ...)).
 * cond_text is the COND expression in the canonical form of
 * ivl_path_condit_text(), or nil for CONDELSE. A COND annotates the
 * if() path(s) selected by source identity when condition_key is present,
 * otherwise by equivalent supported Boolean text. A
 * CONDELSE the ifnone path(s); see sys_sdf.c for the details. */
extern void sdf_cond_iopath_delays(int vpi_edge, const char*src, const char*dst,
                                   const struct sdf_delval_list_s*delval,
                                   const int sdf_lineno, const char*cond_text,
                                   const char*condition_key);

extern void sdf_interconnect_delays(struct interconnect_port_s port1,
                                    struct interconnect_port_s port2,
                                    const struct sdf_delval_list_s*delval_list,
                                    bool increment,
                                    const int sdf_lineno);

extern void sdf_width_limits(struct sdf_tchk_port_s reference,
                              struct sdf_delay_s limit, int lineno);
extern void sdf_period_limits(struct sdf_tchk_port_s reference,
                               struct sdf_delay_s limit, int lineno);
extern void sdf_two_event_limits(int check_type,
                                  struct sdf_tchk_port_s first,
                                  struct sdf_tchk_port_s second,
                                  struct sdf_delay_s limit, int lineno);

extern void sdf_recrem_limits(struct sdf_tchk_port_s reference,
                              struct sdf_tchk_port_s data,
                              struct sdf_delay_s recovery,
                              struct sdf_delay_s removal, int lineno);

extern void sdf_setuphold_limits(struct sdf_tchk_port_s data,
                                 struct sdf_tchk_port_s reference,
                                 struct sdf_delay_s setup,
                                 struct sdf_delay_s hold, int lineno);

#endif /* IVL_sdf_priv_h */
