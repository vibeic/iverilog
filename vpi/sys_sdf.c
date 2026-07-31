/*
 * Copyright (c) 2007-2025 Stephen Williams (steve@icarus.com)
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

# include  "sys_priv.h"
# include  "sdf_priv.h"
# include  <stdlib.h>
# include  <string.h>
# include  <ctype.h>
# include  <assert.h>

/*
 * These are static context
 */

int sdf_flag_warning = 0;
int sdf_flag_inform = 0;
int sdf_min_typ_max;

  /* Set while an (INCREMENT ...) delay definition is in process. */
int sdf_delay_increment = 0;

  /* SDF delay scaling ($sdf_annotate scale_factors / scale_type). */
int    sdf_scale_active = 0;
double sdf_scale_mult[3] = { 1.0, 1.0, 1.0 };
int    sdf_scale_type = SDF_SCALE_FROM_MTM;

  /* Scope of the $sdf_annotate call. Annotation starts here. */
static vpiHandle sdf_scope;
static vpiHandle sdf_callh = 0;
  /* The cell in process. */
static vpiHandle sdf_cur_cell;
  /* The complete set of cells selected by the current (CELL ...) entry.
     For an explicit (INSTANCE path) this is the single cell that path
     names; for a wildcard (INSTANCE *) it is every instance of the
     celltype below the annotation scope. The delay-applying entry
     points walk this set, pointing sdf_cur_cell at each member in turn,
     so the per-cell logic itself is unchanged. */
static vpiHandle*sdf_cur_cells = NULL;
static unsigned  sdf_cur_cells_cnt = 0;
static unsigned  sdf_cur_cells_max = 0;
static char* sdf_fname = NULL;

static void sdf_cells_clear(void)
{
      sdf_cur_cells_cnt = 0;
}

static void sdf_cells_add(vpiHandle cell)
{
      if (sdf_cur_cells_cnt == sdf_cur_cells_max) {
	    sdf_cur_cells_max = sdf_cur_cells_max ? sdf_cur_cells_max * 2 : 16;
	    sdf_cur_cells = realloc(sdf_cur_cells,
	                            sdf_cur_cells_max * sizeof(vpiHandle));
	    assert(sdf_cur_cells);
      }
      sdf_cur_cells[sdf_cur_cells_cnt++] = cell;
}

/*
 * Collect every module instance at or below scope whose definition name
 * is celltype. This implements the SDF wildcard cell instance, which
 * names all instances of a celltype rather than one path.
 */
static void sdf_collect_cells_of_type(vpiHandle scope, const char*celltype)
{
      vpiHandle idx = vpi_iterate(vpiModule, scope);
      if (idx == 0) return;

      vpiHandle cur;
      while ( (cur = vpi_scan(idx)) ) {
	    const char*defname = vpi_get_str(vpiDefName, cur);
	    if (defname && strcmp(defname, celltype) == 0)
		  sdf_cells_add(cur);
	      /* Recurse regardless: a cell of this type may itself
	         contain instances of the same type. */
	    sdf_collect_cells_of_type(cur, celltype);
      }
}

static vpiHandle find_scope(vpiHandle scope, const char*name)
{
      vpiHandle idx = vpi_iterate(vpiModule, scope);
	/* If this scope has no modules then it can't have the one we
	 * are looking for so just return 0. */
      if (idx == 0) return 0;

      vpiHandle cur;
      while ( (cur = vpi_scan(idx)) ) {

	    if ( strcmp(name, vpi_get_str(vpiName,cur)) == 0) {
		  vpi_free_object(idx);
		  return cur;
	    }
      }

      return 0;
}

void sdf_warn_file_line(const int sdf_lineno)
{
      vpi_printf("SDF WARNING: %s:%d: loaded from %s:%d: ",
                 sdf_fname, sdf_lineno,
                 vpi_get_str(vpiFile, sdf_callh),
                 (int)vpi_get(vpiLineNo, sdf_callh));
}

/*
 * These functions are called by the SDF parser during parsing to
 * handling items discovered in the parse.
 */

void sdf_select_instance(const char*celltype, const char*cellinst, const int sdf_lineno)
{
      char buffer[128];

      sdf_cells_clear();

	/* Test for wildcard character. The wildcard selects every
	   instance of the celltype below the annotation scope. */
      if (cellinst == NULL) {
	    sdf_collect_cells_of_type(sdf_scope, celltype);
	    if (sdf_cur_cells_cnt == 0) {
		  if (sdf_flag_warning) {
			vpi_printf("SDF WARNING: %s:%d: No instance of cell "
			           "type %s found in scope %s for wildcard (*).\n",
			           sdf_fname, sdf_lineno, celltype,
			           vpi_get_str(vpiFullName, sdf_scope));
		  }
		  sdf_cur_cell = 0;
		  return;
	    }
	    if (sdf_flag_inform) {
		  vpi_printf("SDF INFO: %s:%d: Wildcard (*) selected %u "
		             "instance(s) of cell type %s.\n",
		             sdf_fname, sdf_lineno, sdf_cur_cells_cnt, celltype);
	    }
	    sdf_cur_cell = sdf_cur_cells[0];
	    return;
      }

	/* First follow the hierarchical parts of the cellinst name to
	   get to the cell that I'm looking for. */
      vpiHandle scope = sdf_scope;
      const char*src = cellinst;
      const char*dp;
      while ( (dp=strchr(src, '.')) ) {
	    unsigned len = dp - src;
	    assert(dp >= src);
	    assert(len < sizeof buffer);
	    strncpy(buffer, src, len);
	    buffer[len] = 0;

	    vpiHandle tmp_scope = find_scope(scope, buffer);
	    if (tmp_scope == 0) {
		  vpi_printf("SDF ERROR: %s:%d: Cannot find %s in scope %s.\n",
		             sdf_fname, sdf_lineno, buffer, vpi_get_str(vpiFullName, scope));
		  break;
	    }
	    assert(tmp_scope);
	    scope = tmp_scope;

	    src = dp + 1;
      }

	/* Now find the cell. */
      if (src[0] == 0)
	    sdf_cur_cell = sdf_scope;
      else
	    sdf_cur_cell = find_scope(scope, src);
      if (sdf_cur_cell == 0) {
	    vpi_printf("SDF ERROR: %s:%d: Unable to find %s in scope %s.\n",
	               sdf_fname, sdf_lineno, src, vpi_get_str(vpiFullName, scope));
	    return;
      }

	/* The scope that matches should be a module. */
      if (vpi_get(vpiType,sdf_cur_cell) != vpiModule) {
	    vpi_printf("SDF ERROR: %s:%d: Scope %s in %s is not a module.\n",
	               sdf_fname, sdf_lineno, src, vpi_get_str(vpiFullName, scope));
      }

	/* The matching scope (a module) should have the expected type. */
      if (strcmp(celltype,vpi_get_str(vpiDefName,sdf_cur_cell)) != 0) {
	    vpi_printf("SDF ERROR: %s:%d: Module %s in %s is not a %s; it is a ",
	               sdf_fname, sdf_lineno, src, vpi_get_str(vpiFullName, scope), celltype);
	    vpi_printf("%s\n", vpi_get_str(vpiDefName, sdf_cur_cell));
      }

	/* An explicit instance path selects exactly this one cell. */
      sdf_cells_add(sdf_cur_cell);
}

static const char*edge_str(int vpi_edge)
{
      if (vpi_edge == vpiNoEdge)
	    return "";
      if (vpi_edge == vpiPosedge)
	    return "posedge ";
      if (vpi_edge == vpiNegedge)
	    return "negedge ";
      return "edge.. ";
}

static vpiHandle get_port_handle(char* port_name, const int sdf_lineno)
{
      vpiHandle scope = sdf_cur_cell;

	// Get occurences of '.' in the name
      int submodules = 0;

      for (int i=0; port_name[i] != '\0'; i++) {
	    if (port_name[i] == '.') submodules++;
      }

	// Extract the first token
      char* token = strtok(port_name, ".");;

	// Change scope into submodule
      while (submodules--) {
	    scope = vpi_handle_by_name(token, scope);

	    if (!scope) vpi_printf("SDF ERROR: %s:%d: Submodule %s in port path not found!\n", sdf_fname, sdf_lineno, token);

	      // Extract next token
	    token = strtok(NULL, ".");
      }

	// Iterate over ports
      vpiHandle port_i = vpi_iterate(vpiPort, scope) ;
      vpiHandle port;
      vpiHandle port_handle = NULL;

      while ((port=vpi_scan(port_i)) != NULL) {
	    const char *port_name_ = vpi_get_str(vpiName, port) ;

	    if (strcmp(port_name_, token) == 0) {
		  if (port_handle != NULL) {
			if (sdf_flag_warning) vpi_printf("SDF WARNING: %s:%d: Found multiple matching ports for %s !\n", sdf_fname, sdf_lineno, token);
		  }
		  port_handle = port;
	    }
      }

      return port_handle;
}


static void sdf_interconnect_delays_one(struct interconnect_port_s port1,
                                        struct interconnect_port_s port2,
                                        const struct sdf_delval_list_s*delval_list,
                                        const int sdf_lineno)
{

	// Get handles for both ports
	// After calling get_port_handle, the name is invalid
      vpiHandle port1_handle = get_port_handle(port1.name, sdf_lineno);
      vpiHandle port2_handle = get_port_handle(port2.name, sdf_lineno);

	// Check whether we have a single bit of a port for port1
      if (port1.has_index) {
	    vpiHandle iter, vpi_port_bit;
	    iter = vpi_iterate(vpiBit, port1_handle);

	    if (!iter) {
		  vpi_printf("SDF ERROR: %s:%d: Could not find vpiBit iterator for port1!\n", sdf_fname, sdf_lineno);
		  return;
	    }

	    while ((vpi_port_bit = vpi_scan(iter))) {
		  int bit = vpi_get(vpiBit, vpi_port_bit);

		    // If we found the correct vpiPortBit, replace the port with it
		  if (port1.index == bit) {
			if (sdf_flag_inform) vpi_printf("SDF INFO: %s:%d: Substituting vpiPort with vpiPortBit for port1\n", sdf_fname, sdf_lineno);
			port1_handle = vpi_port_bit;
			vpi_release_handle(iter); // Free the iterator
			break;
		  }
	    }
      }

	// Check whether we have a single bit of a port for port2
      if (port2.has_index) {
	    vpiHandle iter, vpi_port_bit;
	    iter = vpi_iterate(vpiBit, port2_handle);

	    if (!iter) {
		  vpi_printf("SDF ERROR: %s:%d: Could not find vpiBit iterator for port2!\n", sdf_fname, sdf_lineno);
		  return;
	    }

	    while ((vpi_port_bit = vpi_scan(iter))) {
		  int bit = vpi_get(vpiBit, vpi_port_bit);

		    // If we found the correct vpiPortBit, replace the port with it
		  if (port2.index == bit) {
			if (sdf_flag_inform) vpi_printf("SDF INFO: %s:%d: Substituting vpiPort with vpiPortBit for port2\n", sdf_fname, sdf_lineno);
			port2_handle = vpi_port_bit;
			vpi_release_handle(iter); // Free the iterator
			break;
		  }
	    }
      }

      if (port1_handle && port2_handle) {
	      // Get interModPath for the two ports
	    vpiHandle intermodpath = vpi_handle_multi(vpiInterModPath, port1_handle, port2_handle);

	    if (intermodpath) {
		  if (sdf_flag_inform) vpi_printf("SDF INFO: %s:%d: Created a vpiInterModPath\n", sdf_fname, sdf_lineno);

		  s_vpi_delay delays;
		  struct t_vpi_time delay_vals[12];

		    // Initialize delay structure
		  delays.da = delay_vals;
		  delays.no_of_delays = delval_list->count;
		  delays.time_type = vpiScaledRealTime;
		  delays.mtm_flag = 0;
		  delays.append_flag = 0;
		  delays.pulsere_flag = 0;
		  vpi_get_delays(intermodpath, &delays);

		    /* As for an IOPATH, an increment adds to the delay
		       vpi_get_delays() just returned. */
		  for (int idx = 0 ; idx < delval_list->count ; idx += 1) {
			delay_vals[idx].type = vpiScaledRealTime;
			if (delval_list->val[idx].defined) {
			      if (sdf_flag_inform) vpi_printf("SDF INFO: %s:%d: Putting delay: %f for index %d\n",
			                                      sdf_fname, sdf_lineno, delval_list->val[idx].value, idx);
			      if (sdf_delay_increment)
				    delay_vals[idx].real += delval_list->val[idx].value;
			      else
				    delay_vals[idx].real = delval_list->val[idx].value;
			}
		  }

		    // Put the new delays
		  vpi_put_delays(intermodpath, &delays);
	    } else {
		  vpi_printf("SDF ERROR: %s:%d: Could not find intermodpath!\n", sdf_fname, sdf_lineno);
	    }
      } else {
	    vpi_printf("SDF ERROR: %s:%d: Could not find handles for both ports!\n", sdf_fname, sdf_lineno);
      }
}

/*
 * Apply the INTERCONNECT to every cell the current (CELL ...) entry
 * selected, as sdf_iopath_delays() does for an IOPATH.
 */
void sdf_interconnect_delays(struct interconnect_port_s port1,
                             struct interconnect_port_s port2,
                             const struct sdf_delval_list_s*delval_list,
                             const int sdf_lineno)
{
      unsigned idx;

      for (idx = 0 ; idx < sdf_cur_cells_cnt ; idx += 1) {
	      /* get_port_handle() splits the port name in place, so each
	         cell needs its own copy to work from. */
	    struct interconnect_port_s p1 = port1;
	    struct interconnect_port_s p2 = port2;
	    p1.name = port1.name ? strdup(port1.name) : NULL;
	    p2.name = port2.name ? strdup(port2.name) : NULL;

	    sdf_cur_cell = sdf_cur_cells[idx];
	    sdf_interconnect_delays_one(p1, p2, delval_list, sdf_lineno);

	    free(p1.name);
	    free(p2.name);
      }
}

static void sdf_iopath_delays_one(int vpi_edge, const char*src, const char*dst,
                                  const struct sdf_delval_list_s*delval_list,
                                  const int sdf_lineno)
{
      vpiHandle iter, path;
      int match_count = 0;

      if (sdf_cur_cell == 0)
	    return;

      iter = vpi_iterate(vpiModPath, sdf_cur_cell);

	/* Search for the modpath that matches the IOPATH by looking
	   for the modpath that uses the same ports as the ports that
	   the parser has found. */
      if (iter) while ( (path = vpi_scan(iter)) ) {
	    s_vpi_delay delays;
	    struct t_vpi_time delay_vals[12];
	    int idx;

	    vpiHandle path_t_in = vpi_handle(vpiModPathIn,path);
	    vpiHandle path_t_out = vpi_handle(vpiModPathOut,path);

	    vpiHandle path_in = vpi_handle(vpiExpr,path_t_in);
	    vpiHandle path_out = vpi_handle(vpiExpr,path_t_out);

	      /* The expressions for the path terms must be signals,
	         vpiNet or vpiReg. */
	    assert(vpi_get(vpiType,path_in) == vpiNet);
	    assert(vpi_get(vpiType,path_out) == vpiNet
		   || vpi_get(vpiType,path_out) == vpiReg);

	      /* If the src name doesn't match, go on. */
	    if (strcmp(src,vpi_get_str(vpiName,path_in)) != 0)
		  continue;
	      /* The edge type must match too. But note that if this
	         IOPATH has no edge, then it matches with all edges of
	         the modpath object. */
/* --> Is this correct in the context of the 10, 01, etc. edges? */
	    if (vpi_edge != vpiNoEdge && vpi_get(vpiEdge,path_t_in) != vpi_edge)
		  continue;

	      /* If the dst name doesn't match, go on. */
	    if (strcmp(dst,vpi_get_str(vpiName,path_out)) != 0)
		  continue;

	      /* Ah, this must be a match! */
	    delays.da = delay_vals;
	    delays.no_of_delays = delval_list->count;
	    delays.time_type = vpiScaledRealTime;
	    delays.mtm_flag = 0;
	    delays.append_flag = 0;
	    delays.pulsere_flag = 0;
	    vpi_get_delays(path, &delays);

	      /* vpi_get_delays() above left the delays currently on the
	         path in delay_vals, which is what an increment adds to. */
	    for (idx = 0 ; idx < delval_list->count ; idx += 1) {
		  delay_vals[idx].type = vpiScaledRealTime;
		  if (delval_list->val[idx].defined) {
			if (sdf_delay_increment)
			      delay_vals[idx].real += delval_list->val[idx].value;
			else
			      delay_vals[idx].real = delval_list->val[idx].value;
		  }
	    }

	    vpi_put_delays(path, &delays);
	    match_count += 1;
      }

      if (match_count == 0) {
	    vpi_printf("SDF ERROR: %s:%d: Unable to match ModPath %s%s -> %s in %s\n",
	               sdf_fname, sdf_lineno,
	               edge_str(vpi_edge), src, dst,
	               vpi_get_str(vpiFullName, sdf_cur_cell));
      }
}

/*
 * Apply the IOPATH to every cell the current (CELL ...) entry selected.
 * That is one cell for an explicit instance path, and all instances of
 * the celltype for a wildcard (INSTANCE *).
 */
void sdf_iopath_delays(int vpi_edge, const char*src, const char*dst,
                       const struct sdf_delval_list_s*delval_list,
                       const int sdf_lineno)
{
      unsigned idx;

      for (idx = 0 ; idx < sdf_cur_cells_cnt ; idx += 1) {
	    sdf_cur_cell = sdf_cur_cells[idx];
	    sdf_iopath_delays_one(vpi_edge, src, dst, delval_list, sdf_lineno);
      }
}

/*
 * Count the module paths in the current cell that match src/dst/edge,
 * using the same matching rules as sdf_iopath_delays_one().
 */
static int sdf_count_matching_modpaths(int vpi_edge, const char*src,
                                       const char*dst)
{
      vpiHandle iter, path;
      int match_count = 0;

      if (sdf_cur_cell == 0)
	    return 0;

      iter = vpi_iterate(vpiModPath, sdf_cur_cell);
      if (iter) while ( (path = vpi_scan(iter)) ) {
	    vpiHandle path_t_in = vpi_handle(vpiModPathIn,path);
	    vpiHandle path_t_out = vpi_handle(vpiModPathOut,path);
	    vpiHandle path_in = vpi_handle(vpiExpr,path_t_in);
	    vpiHandle path_out = vpi_handle(vpiExpr,path_t_out);

	    if (strcmp(src,vpi_get_str(vpiName,path_in)) != 0)
		  continue;
	    if (vpi_edge != vpiNoEdge && vpi_get(vpiEdge,path_t_in) != vpi_edge)
		  continue;
	    if (strcmp(dst,vpi_get_str(vpiName,path_out)) != 0)
		  continue;

	    match_count += 1;
      }

      return match_count;
}

/*
 * Apply a conditional IOPATH -- (COND <expr> (IOPATH ...)) or
 * (CONDELSE (IOPATH ...)) -- to every cell the current (CELL ...) entry
 * selected. See the header comment on sdf_cond_iopath_delays() for why
 * this only annotates when the selection is unambiguous (a single match).
 */
static void sdf_cond_iopath_delays_one(int vpi_edge, const char*src,
                                       const char*dst,
                                       const struct sdf_delval_list_s*delval_list,
                                       const int sdf_lineno,
                                       const char*cond_kind)
{
      int match_count;

      if (sdf_cur_cell == 0)
	    return;

      match_count = sdf_count_matching_modpaths(vpi_edge, src, dst);

      if (match_count == 0) {
	    vpi_printf("SDF ERROR: %s:%d: Unable to match %s ModPath %s%s -> %s in %s\n",
	               sdf_fname, sdf_lineno, cond_kind,
	               edge_str(vpi_edge), src, dst,
	               vpi_get_str(vpiFullName, sdf_cur_cell));
	    return;
      }

      if (match_count > 1) {
	      /* More than one modpath uses these ports (e.g. an if()
	         path and its ifnone default, or several conditional
	         variants). Without matching the SDF condition to a
	         specific modpath the correct one cannot be chosen, so
	         annotate none rather than the wrong one(s). */
	    if (sdf_flag_warning)
		  vpi_printf("SDF WARNING: %s:%d: %s selects %d module paths "
		             "%s%s -> %s in %s; cannot disambiguate the "
		             "conditional path -- skipped.\n",
		             sdf_fname, sdf_lineno, cond_kind, match_count,
		             edge_str(vpi_edge), src, dst,
		             vpi_get_str(vpiFullName, sdf_cur_cell));
	    return;
      }

	/* Exactly one modpath matches, so it is unambiguously the one the
	   condition refers to. sdf_iopath_delays_one() re-scans and, since
	   the match is unique, applies the delay to precisely that path --
	   the same annotation a plain IOPATH would perform. */
      sdf_iopath_delays_one(vpi_edge, src, dst, delval_list, sdf_lineno);
}

void sdf_cond_iopath_delays(int vpi_edge, const char*src, const char*dst,
                            const struct sdf_delval_list_s*delval_list,
                            const int sdf_lineno, const char*cond_kind)
{
      unsigned idx;

      for (idx = 0 ; idx < sdf_cur_cells_cnt ; idx += 1) {
	    sdf_cur_cell = sdf_cur_cells[idx];
	    sdf_cond_iopath_delays_one(vpi_edge, src, dst, delval_list,
	                               sdf_lineno, cond_kind);
      }
}

static void check_command_line_args(void)
{
      struct t_vpi_vlog_info vlog_info;
      int idx;

      static int sdf_command_line_done = 0;
      if (sdf_command_line_done)
	    return;

      vpi_get_vlog_info(&vlog_info);

      for (idx = 0 ;  idx < vlog_info.argc ;  idx += 1) {
	    if (strcmp(vlog_info.argv[idx],"-sdf-warn") == 0) {
		  sdf_flag_warning = 1;

	    } else if (strcmp(vlog_info.argv[idx],"-sdf-info") == 0) {
		  sdf_flag_inform = 1;

	    } else if (strcmp(vlog_info.argv[idx],"-sdf-verbose") == 0) {
		  sdf_flag_warning = 1;
		  sdf_flag_inform = 1;
	    }
      }

      sdf_command_line_done = 1;
}

static PLI_INT32 sys_sdf_annotate_compiletf(ICARUS_VPI_CONST PLI_BYTE8*name)
{
      vpiHandle callh = vpi_handle(vpiSysTfCall,0);
      vpiHandle argv = vpi_iterate(vpiArgument, callh);
      vpiHandle module;

      check_command_line_args();

	/* Check that we have a file name argument. */
      if (argv == 0) {
	    vpi_printf("SDF ERROR: %s:%d: ", vpi_get_str(vpiFile, callh),
	               (int)vpi_get(vpiLineNo, callh));
	    vpi_printf("%s requires a file name argument.\n", name);
	    vpip_set_return_value(1);
	    vpi_control(vpiFinish, 1);
	    return 0;
      }
      if (! is_string_obj(vpi_scan(argv))) {
	    vpi_printf("SDF ERROR: %s:%d: ", vpi_get_str(vpiFile, callh),
	               (int)vpi_get(vpiLineNo, callh));
	    vpi_printf("%s's file name must be a string.\n", name);
	    vpip_set_return_value(1);
	    vpi_control(vpiFinish, 1);
      }

	/* The module argument is optional. */
      module = vpi_scan(argv);
      if (module == 0) return 0;
      if (vpi_get(vpiType, module) != vpiModule) {
	    vpi_printf("SDF ERROR: %s:%d: ", vpi_get_str(vpiFile, callh),
	               (int)vpi_get(vpiLineNo, callh));
	    vpi_printf("%s's second argument must be a module instance.\n",
	               name);
	    vpip_set_return_value(1);
	    vpi_control(vpiFinish, 1);
      }

	/* We use the module_instance, mtm_spec (min:typ:max selection) and
	 * scale_factors/scale_type (delay scaling) arguments; the config_file
	 * and log_file arguments are still ignored. Only note this under
	 * -sdf-verbose so a normal call stays quiet. */
      if (vpi_scan(argv) != 0) {
	    if (sdf_flag_warning) {
		  vpi_printf("SDF WARNING: %s:%d: ", vpi_get_str(vpiFile, callh),
		             (int)vpi_get(vpiLineNo, callh));
		  vpi_printf("%s ignores the config_file and log_file "
		             "arguments.\n", name);
	    }
	    vpi_free_object(argv);
      }

      return 0;
}

/*
 * Map an $sdf_annotate mtm_spec argument ("MINIMUM"/"TYPICAL"/"MAXIMUM",
 * matched case-insensitively) to the matching delay selection. Returns -1
 * for "TOOL_CONTROL" or any unrecognised string, which means "keep the
 * current (compile-time -T) selection". This lets
 * $sdf_annotate(file, scope, , , "MAXIMUM") pick the max value of an SDF
 * (min:typ:max) triple regardless of how the design was compiled, matching
 * the IEEE 1364 back-annotation flow.
 */
static int sdf_mtm_from_string(const char*str)
{
      char buf[16];
      unsigned idx;

      if (str == 0) return -1;
      for (idx = 0 ; idx < sizeof(buf)-1 && str[idx] ; idx += 1)
	    buf[idx] = (char) toupper((unsigned char) str[idx]);
      buf[idx] = 0;

      if (strcmp(buf, "MINIMUM") == 0) return _vpiDelaySelMinimum;
      if (strcmp(buf, "TYPICAL") == 0) return _vpiDelaySelTypical;
      if (strcmp(buf, "MAXIMUM") == 0) return _vpiDelaySelMaximum;
      return -1;
}

/*
 * Map an $sdf_annotate scale_type argument to an sdf_scale_from value.
 * Returns -1 for anything that is not a scale_type keyword.
 */
static int sdf_scale_type_from_string(const char*str)
{
      char buf[20];
      unsigned idx;

      if (str == 0) return -1;
      for (idx = 0 ; idx < sizeof(buf)-1 && str[idx] ; idx += 1)
	    buf[idx] = (char) toupper((unsigned char) str[idx]);
      buf[idx] = 0;

      if (strcmp(buf, "FROM_MTM")     == 0) return SDF_SCALE_FROM_MTM;
      if (strcmp(buf, "FROM_MINIMUM") == 0) return SDF_SCALE_FROM_MINIMUM;
      if (strcmp(buf, "FROM_TYPICAL") == 0) return SDF_SCALE_FROM_TYPICAL;
      if (strcmp(buf, "FROM_MAXIMUM") == 0) return SDF_SCALE_FROM_MAXIMUM;
      return -1;
}

/*
 * Parse an $sdf_annotate scale_factors argument of the form
 * "min_mult:typ_mult:max_mult" into mult[3]. Returns 1 on success. The
 * string must contain the two ':' separators (that is what distinguishes it
 * from an mtm_spec/scale_type keyword or a config/log file name).
 */
static int sdf_parse_scale_factors(const char*str, double mult[3])
{
      if (str == 0) return 0;
      if (strchr(str, ':') == 0) return 0;
      return sscanf(str, "%lf : %lf : %lf", &mult[0], &mult[1], &mult[2]) == 3;
}

static PLI_INT32 sys_sdf_annotate_calltf(ICARUS_VPI_CONST PLI_BYTE8*name)
{
      vpiHandle callh = vpi_handle(vpiSysTfCall, 0);
      vpiHandle argv = vpi_iterate(vpiArgument, callh);
      FILE *sdf_fd;
      char *fname = get_filename(callh, name, vpi_scan(argv));

      if (fname == 0) {
	    vpi_free_object(argv);
	    return 0;
      }

      if (sdf_flag_inform) {
	    vpi_printf("SDF INFO: Loading %s from %s:%d\n",
	               fname,
	               vpi_get_str(vpiFile, callh),
	               (int)vpi_get(vpiLineNo, callh));
      }

      sdf_fd = fopen(fname, "r");
      if (sdf_fd == 0) {
	    vpi_printf("SDF WARNING: %s:%d: ", vpi_get_str(vpiFile, callh),
	               (int)vpi_get(vpiLineNo, callh));
	    vpi_printf("Unable to open SDF file \"%s\"."
		       " Skipping this annotation.\n", fname);
	    vpi_free_object(argv);
	    free(fname);
	    return 0;
      }
      sdf_fname = fname;

	/* Select which delay to use. This defaults to the compile-time -T
	 * selection, but the mtm_spec argument scanned below can override it.
	 * Delay scaling starts off inactive for each annotation. */
      sdf_min_typ_max = vpi_get(_vpiDelaySelection, 0);
      sdf_scale_active = 0;
      sdf_scale_type = SDF_SCALE_FROM_MTM;
      sdf_scale_mult[0] = sdf_scale_mult[1] = sdf_scale_mult[2] = 1.0;

	/* The optional second argument is the scope to annotate. Any further
	 * arguments are (per IEEE 1364) config_file, log_file, mtm_spec,
	 * scale_factors and scale_type. We honour mtm_spec (min:typ:max
	 * selection) and scale_factors/scale_type (delay scaling); the
	 * config_file/log_file arguments remain unimplemented. Each of these
	 * is recognised by its value (mtm_spec keyword, scale_type keyword, or
	 * a "min:typ:max" scale_factors string) so it is picked up regardless
	 * of any empty (skipped) positional arguments between the scope and
	 * it. */
      sdf_scope = 0;
      {
	    vpiHandle arg;
	    int argpos = 2;
	    while ((arg = vpi_scan(argv)) != 0) {
		  if (argpos == 2 && vpi_get(vpiType, arg) == vpiModule) {
			sdf_scope = arg;
		  } else if (is_string_obj(arg)) {
			s_vpi_value sval;
			const char*str;
			int sel;
			int styp;
			sval.format = vpiStringVal;
			vpi_get_value(arg, &sval);
			str = sval.value.str;

			sel = sdf_mtm_from_string(str);
			styp = sdf_scale_type_from_string(str);
			if (sel >= 0) {
			      sdf_min_typ_max = sel;
			      if (sdf_flag_inform)
				    vpi_printf("SDF INFO: %s:%d: Using \"%s\" "
					       "delays from the mtm_spec "
					       "argument.\n",
					       vpi_get_str(vpiFile, callh),
					       (int)vpi_get(vpiLineNo, callh),
					       str);
			} else if (styp >= 0) {
			      sdf_scale_type = styp;
			} else if (sdf_parse_scale_factors(str, sdf_scale_mult)) {
			      sdf_scale_active = 1;
			      if (sdf_flag_inform)
				    vpi_printf("SDF INFO: %s:%d: Scaling delays "
					       "by %g:%g:%g.\n",
					       vpi_get_str(vpiFile, callh),
					       (int)vpi_get(vpiLineNo, callh),
					       sdf_scale_mult[0],
					       sdf_scale_mult[1],
					       sdf_scale_mult[2]);
			}
		  }
		  argpos += 1;
	    }
      }
      if (sdf_scope == 0) sdf_scope = vpi_handle(vpiScope, callh);

      sdf_cur_cell = 0;
      sdf_cells_clear();
      sdf_delay_increment = 0;
      sdf_callh = callh;
      sdf_process_file(sdf_fd, fname);
      sdf_callh = 0;

      fclose(sdf_fd);
      sdf_fname = NULL;
      free(fname);
      return 0;
}

void sys_sdf_register(void)
{
      s_vpi_systf_data tf_data;
      vpiHandle res;

      tf_data.type      = vpiSysTask;
      tf_data.tfname    = "$sdf_annotate";
      tf_data.calltf    = sys_sdf_annotate_calltf;
      tf_data.compiletf = sys_sdf_annotate_compiletf;
      tf_data.sizetf    = 0;
      tf_data.user_data = "$sdf_annotate";
      res = vpi_register_systf(&tf_data);
      vpip_make_systf_system_defined(res);
}
