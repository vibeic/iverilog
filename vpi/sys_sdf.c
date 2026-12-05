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

# include  "sys_priv.h"
# include  "sdf_priv.h"
# include  <math.h>
# include  <stdlib.h>
# include  <string.h>
# include  <ctype.h>
# include  <assert.h>
# include  <errno.h>
# include  <stdint.h>

/*
 * These are static context
 */

int sdf_flag_warning = 0;
/* Keep IEEE 1497 declared-limit behavior unless the library simulation
   explicitly requests that unsupplied standalone checks be disabled. */
static int sdf_flag_disable_unsupplied_checks = 0;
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
/* New timing checks require the selected instance to match the SDF CELLTYPE. Keep
   existing annotation kinds' historical mismatch behavior unchanged. */
static int sdf_cur_cell_type_matches;

/* Timescale from the SDF file header, in seconds. IEEE 1497 makes 1ns the
   default when the header carries no (TIMESCALE ...) entry. */
double sdf_timescale = 1.0e-9;

/* SDF delay values are expressed in the SDF file's own timescale, but
   vpi_put_delays() with vpiScaledRealTime interprets them in the time units
   of the module that contains the annotated object, so convert between the
   two. IOPATH uses the CELL being processed; INTERCONNECT uses the module
   containing its destination port. Neither need have the same `timescale
   as the scope passed to $sdf_annotate. */
static double sdf_delay_scale(vpiHandle scope)
{
      if (scope == 0) scope = sdf_scope;
      int unit = vpi_get(vpiTimeUnit, scope);
      /* A scope without a `timescale directive inherits Icarus's historical
         unit-zero default. Keep the fork's wildcard annotation semantics in
         that case: a 1ns SDF header's values are already the delay units used
         by those legacy tests. Explicit module time units still use the
         standards-based conversion below. */
      if (unit == 0 && sdf_timescale == 1.0e-9)
            return 1.0;
      return sdf_timescale / pow(10.0, (double)unit);
}
  /* The complete set of cells selected by the current (CELL ...) entry.
     For an explicit (INSTANCE path) this is the single cell that path
     names; for a wildcard (INSTANCE *) it is every instance of the
     celltype below the annotation scope. The delay-applying entry
     points walk this set, pointing sdf_cur_cell at each member in turn,
     so the per-cell logic itself is unchanged. */
static vpiHandle*sdf_cur_cells = NULL;
static unsigned  sdf_cur_cells_cnt = 0;
static unsigned  sdf_cur_cells_max = 0;
  /* The current (CELL ...) entry is a wildcard (INSTANCE *). */
static bool sdf_cur_wildcard = false;

# define SDF_SCOPE_INDEX_BUCKETS 127

struct sdf_scope_index_entry_s {
      char*name;
      vpiHandle handle;
      unsigned ordinal;
};

struct sdf_scope_index_s {
      vpiHandle scope;
      int type;
      struct sdf_scope_index_entry_s*entries;
      unsigned count;
      struct sdf_scope_index_s*next;
};

/* Borrow hierarchy handles only while one SDF file is processed. */
static struct sdf_scope_index_s*sdf_scope_index[SDF_SCOPE_INDEX_BUCKETS];

/* Check accumulated INTERCONNECT values using the receiver's rounding and
   global scaling. The runtime also validates real writes; this preflight
   preserves the SDF filename and line in its out-of-range diagnostic. */
static bool interconnect_increment_fits(double value, vpiHandle scope)
{
      if (!isfinite(value)) return false;
      /* Retain negative totals; only their effective scheduling ticks clamp. */
      if (value < 0.0) return true;
      int precision = vpi_get(vpiTimePrecision, scope);
      int shift = vpi_get(vpiTimeUnit, scope) - precision;
      double rounded = value * pow(10.0, shift) + 0.5;
      if (!isfinite(rounded) || rounded >= 18446744073709551616.0)
            return false;
      PLI_UINT64 ticks = (PLI_UINT64)rounded;
      shift = precision - vpi_get(vpiTimePrecision, 0);
      for (int idx = 0; idx < shift; idx += 1) {
            if (ticks > (~(PLI_UINT64)0) / 10) return false;
            ticks *= 10;
      }
      return true;
}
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
      vpiHandle idx = vpi_iterate(vpiInternalScope, scope);
      if (idx == 0) return;

      vpiHandle cur;
      while ( (cur = vpi_scan(idx)) ) {
	    int type = vpi_get(vpiType, cur);
	    if (type == vpiModule) {
		  const char*defname = vpi_get_str(vpiDefName, cur);
		  if (defname && strcmp(defname, celltype) == 0)
			sdf_cells_add(cur);
	    } else if (type != vpiGenScope) {
		  continue;
	    }
	      /* Recurse regardless: a cell of this type may itself
	         contain instances of the same type, and instances in
	         generate blocks are in the annotation scope too. */
	    sdf_collect_cells_of_type(cur, celltype);
      }
}

/* Hierarchy separators have been normalized to dots by the parser. Split
   before decoding escapes so a literal dot remains part of its local name.
   The lexer guarantees that a backslash is followed by a character. */
static char* next_component(char**cursor)
{
      char*name = *cursor;
      char*src = name;
      char*dst = name;
      while (*src && *src != '.') {
	    if (*src == '\\') src += 1;
	    *dst++ = *src++;
      }
      *cursor = *src ? src + 1 : 0;
      *dst = 0;
      return name;
}

static unsigned sdf_scope_index_hash(vpiHandle scope, int type)
{
      uintptr_t value = (uintptr_t)scope;
      return (unsigned)((value >> 4) ^ (value >> 17) ^ (unsigned)type)
             % SDF_SCOPE_INDEX_BUCKETS;
}

static int sdf_scope_index_entry_compare(const void*lhs, const void*rhs)
{
      const struct sdf_scope_index_entry_s*a = lhs;
      const struct sdf_scope_index_entry_s*b = rhs;
      int cmp = strcmp(a->name, b->name);
      if (cmp) return cmp;
      if (a->ordinal < b->ordinal) return -1;
      return a->ordinal > b->ordinal;
}

static struct sdf_scope_index_s*sdf_scope_index_build(vpiHandle scope, int type)
{
      unsigned bucket = sdf_scope_index_hash(scope, type);
      struct sdf_scope_index_s*result = calloc(1, sizeof *result);
      assert(result);
      result->scope = scope;
      result->type = type;
      result->next = sdf_scope_index[bucket];
      sdf_scope_index[bucket] = result;

      vpiHandle idx = vpi_iterate(type, scope);
      if (idx) {
	    unsigned capacity = 0;
	    vpiHandle cur;
	    while ( (cur = vpi_scan(idx)) ) {
		  if (result->count == capacity) {
			capacity = capacity ? 2 * capacity : 16;
			struct sdf_scope_index_entry_s*entries = realloc(
			      result->entries, capacity * sizeof *result->entries);
			assert(entries);
			result->entries = entries;
		  }
		  result->entries[result->count].name = strdup(vpi_get_str(vpiName, cur));
		  assert(result->entries[result->count].name);
		  result->entries[result->count].handle = cur;
		  result->entries[result->count].ordinal = result->count;
		  result->count += 1;
	    }
      }

      if (result->count > 1)
	    qsort(result->entries, result->count, sizeof *result->entries,
		  sdf_scope_index_entry_compare);
      return result;
}

static void sdf_scope_index_clear(void)
{
      unsigned idx;
      for (idx = 0 ; idx < SDF_SCOPE_INDEX_BUCKETS ; idx += 1) {
	    struct sdf_scope_index_s*node = sdf_scope_index[idx];
	    while (node) {
		  struct sdf_scope_index_s*next = node->next;
		  unsigned entry;
		  for (entry = 0 ; entry < node->count ; entry += 1)
			free(node->entries[entry].name);
		  free(node->entries);
		  free(node);
		  node = next;
	    }
	    sdf_scope_index[idx] = 0;
      }
}

static vpiHandle find_scope(vpiHandle scope, const char*name, int type)
{
      unsigned bucket = sdf_scope_index_hash(scope, type);
      struct sdf_scope_index_s*node = sdf_scope_index[bucket];
      while (node && (node->scope != scope || node->type != type))
	    node = node->next;
      if (node == 0) node = sdf_scope_index_build(scope, type);

      unsigned first = 0;
      unsigned last = node->count;
      while (first < last) {
	    unsigned mid = first + (last - first) / 2;
	    if (strcmp(node->entries[mid].name, name) < 0)
		  first = mid + 1;
	    else
		  last = mid;
      }
      if (first < node->count && strcmp(node->entries[first].name, name) == 0)
	    return node->entries[first].handle;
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

static void sdf_clear_combined_pairs(void);

void sdf_select_instance(const char*celltype, const char*cellinst, const int sdf_lineno)
{
      sdf_clear_combined_pairs();
      sdf_cells_clear();
      sdf_cur_cell_type_matches = 0;

	/* Test for wildcard character. The wildcard selects every
	   instance of the celltype in the annotation scope, including
	   the annotation scope itself. */
      sdf_cur_wildcard = cellinst == NULL;
      if (cellinst == NULL) {
	    const char*scope_def = vpi_get(vpiType, sdf_scope) == vpiModule
	                           ? vpi_get_str(vpiDefName, sdf_scope) : 0;
	    if (scope_def && strcmp(scope_def, celltype) == 0)
		  sdf_cells_add(sdf_scope);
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
	    sdf_cur_cell_type_matches = 1;
	    return;
      }

	/* First follow the hierarchical parts of the cellinst name to
	   get to the cell that I'm looking for. A part that is not there
	   ends the search: the record names no cell of this design, so
	   it is reported and nothing is selected. */
      vpiHandle scope = sdf_scope;
      char*buffer = strdup(cellinst);
      char*cursor = cellinst[0] ? buffer : 0;
      const char*src = cellinst;
      while (cursor) {
	    src = next_component(&cursor);
	    vpiHandle tmp_scope = find_scope(scope, src, vpiModule);
	    if (tmp_scope == 0) {
		  vpi_printf("SDF ERROR: %s:%d: %s %s in scope %s.\n",
		             sdf_fname, sdf_lineno,
		             cursor ? "Cannot find" : "Unable to find", src,
		             vpi_get_str(vpiFullName, scope));
		  sdf_cur_cell = 0;
		  free(buffer);
		  return;
	    }
	    scope = tmp_scope;
      }

      sdf_cur_cell = scope;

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
      } else {
            sdf_cur_cell_type_matches =
                  vpi_get(vpiType, sdf_cur_cell) == vpiModule;
      }

	/* An explicit instance path selects exactly this one cell. */
      sdf_cells_add(sdf_cur_cell);
      free(buffer);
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

/*
 * Find the port an INTERCONNECT names, relative to the current cell:
 * "A" is a port of the cell, "u1.u2.A" a port of instance u2 in
 * instance u1 below it, and a bit index selects one bit of the port.
 * Whatever part of that is missing from the design -- an instance on
 * the path, the port, the bit -- is reported as an SDF ERROR naming it
 * and the scope it was looked for in, and NULL is returned so that the
 * caller skips the record. Nothing here hands vpi_scan() an iterator
 * that vpi_iterate() did not return.
 */
static vpiHandle get_port_handle(const struct interconnect_port_s*port,
                                 const char*role, const int sdf_lineno)
{
      vpiHandle scope = sdf_cur_cell;
      if (!scope) return 0;
      char*name = strdup(port->name);
      char*cursor = name;
      char*token = next_component(&cursor);

      while (cursor) {
	    vpiHandle sub = token[0] ? find_scope(scope, token, vpiInternalScope) : 0;
	    if (sub == 0) {
		  vpi_printf("SDF ERROR: %s:%d: INTERCONNECT %s port %s: "
		             "Cannot find instance %s in scope %s.\n",
		             sdf_fname, sdf_lineno, role, port->name, token,
		             vpi_get_str(vpiFullName, scope));
		  free(name);
		  return 0;
	    }
	    scope = sub;
	    token = next_component(&cursor);
      }

      vpiHandle port_handle = 0;
      vpiHandle port_i = vpi_iterate(vpiPort, scope);
      if (port_i) {
	    vpiHandle cur;
	    while ( (cur = vpi_scan(port_i)) ) {
		  const char*cur_name = vpi_get_str(vpiName, cur);
		  if (cur_name == 0 || strcmp(cur_name, token) != 0)
			continue;
		  if (port_handle != 0 && sdf_flag_warning)
			vpi_printf("SDF WARNING: %s:%d: Found multiple "
			           "matching ports for %s !\n",
			           sdf_fname, sdf_lineno, token);
		  port_handle = cur;
	    }
      }
      if (port_handle == 0) {
	    vpi_printf("SDF ERROR: %s:%d: INTERCONNECT %s port %s: "
	               "Cannot find port %s on %s.\n",
	               sdf_fname, sdf_lineno, role, port->name, token,
	               vpi_get_str(vpiFullName, scope));
	    free(name);
	    return 0;
      }

      if (port->has_index) {
	    vpiHandle bit_handle = 0;
	    int64_t offset = port->index;
	    vpiHandle signal = find_scope(scope, token, vpiNet);
	    if (!signal) signal = find_scope(scope, token, vpiReg);
	    if (signal && vpi_get(vpiSize, signal) == vpi_get(vpiSize, port_handle)) {
		  s_vpi_value value;
		  value.format = vpiIntVal;
		  vpi_get_value(vpi_handle(vpiLeftRange, signal), &value);
		  int64_t left = value.value.integer;
		  vpi_get_value(vpi_handle(vpiRightRange, signal), &value);
		  int64_t right = value.value.integer;
		    /* SDF names declared labels; VPI port bits and runtime
		       part selects use offsets measured from the right bound. */
		  offset = left >= right ? (int64_t)port->index - right
		                         : right - (int64_t)port->index;
	    }
	    vpiHandle iter = offset >= 0 && offset < vpi_get(vpiSize, port_handle)
	                   ? vpi_iterate(vpiBit, port_handle) : 0;
	    if (iter) {
		  vpiHandle cur;
		  while ( (cur = vpi_scan(iter)) ) {
			if (vpi_get(vpiBit, cur) == offset) {
			      bit_handle = cur;
			      vpi_free_object(iter);
			      break;
			}
		  }
	    }
	    if (bit_handle == 0) {
		  vpi_printf("SDF ERROR: %s:%d: INTERCONNECT %s port %s[%d]: "
		             "Cannot find bit %d of port %s on %s.\n",
		             sdf_fname, sdf_lineno, role, port->name,
		             port->index, port->index, token,
		             vpi_get_str(vpiFullName, scope));
		  free(name);
		  return 0;
	    }
	    if (sdf_flag_inform)
		  vpi_printf("SDF INFO: %s:%d: Substituting vpiPort with "
		             "vpiPortBit for %s port\n",
		             sdf_fname, sdf_lineno, role);
	    port_handle = bit_handle;
      }

      free(name);
      return port_handle;
}


/* Expand the increment, not the sum with the existing delays. In particular,
 * min(old_a + inc_a, old_b + inc_b) is not old_x + min(inc_a, inc_b).
 * A derived increment needs both operands; a null operand supplies no data,
 * so leave that transition unchanged rather than treating null as zero.
 */
static void expand_interconnect_increment(const struct sdf_delval_list_s*in,
                                         struct sdf_delval_list_s*out)
{
      static const unsigned map1[6] = {0, 0, 0, 0, 0, 0};
      static const unsigned map2[6] = {0, 1, 0, 0, 1, 1};
      static const unsigned map3[6] = {0, 1, 2, 0, 2, 1};
      static const unsigned map6[6] = {0, 1, 2, 3, 4, 5};
      /* 0X, X1, 1X, X0, XZ, ZX from the six non-X transitions. */
      static const unsigned left[6] = {0, 0, 1, 1, 2, 3};
      static const unsigned right[6] = {2, 3, 4, 5, 4, 5};
      static const bool use_max[6] = {false, true, false, true, true, false};
      const unsigned*map = 0;

      switch (in->count) {
          case 1: map = map1; break;
          case 2: map = map2; break;
          case 3: map = map3; break;
          case 6: map = map6; break;
          case 12: *out = *in; return;
          default: assert(0); return;
      }
      out->count = 12;
      for (unsigned idx = 0; idx < 6; idx += 1)
            out->val[idx] = in->val[map[idx]];
      for (unsigned idx = 0; idx < 6; idx += 1) {
            struct sdf_delay_s a = out->val[left[idx]];
            struct sdf_delay_s b = out->val[right[idx]];
            struct sdf_delay_s*value = &out->val[6 + idx];
            value->defined = a.defined && b.defined;
            value->value = 0.0;
            if (value->defined)
                  value->value = use_max[idx] ? fmax(a.value, b.value)
                                             : fmin(a.value, b.value);
      }
}

static void sdf_interconnect_delays_one(const struct interconnect_port_s*port1,
                                        const struct interconnect_port_s*port2,
                                        const struct sdf_delval_list_s*delval_list,
                                        bool increment,
                                        const int sdf_lineno)
{
	/* Look both ports up, so that a record with both of them missing
	   reports both, then skip the record if either is missing. */
      vpiHandle port1_handle = get_port_handle(port1, "source", sdf_lineno);
      vpiHandle port2_handle = get_port_handle(port2, "destination", sdf_lineno);
      if (port1_handle == 0 || port2_handle == 0)
	    return;
      struct sdf_delval_list_s expanded;
      bool any_defined = true;
      if (increment) {
            any_defined = false;
            expand_interconnect_increment(delval_list, &expanded);
            for (int idx = 0; idx < expanded.count; idx += 1)
                  any_defined = any_defined || expanded.val[idx].defined;
            delval_list = &expanded;
      }
      /* Validate both endpoints even for an all-null increment. */
      if (!any_defined) return;

	/* Get interModPath for the two ports */
      vpiHandle intermodpath = vpi_handle_multi(vpiInterModPath, port1_handle, port2_handle);
      if (intermodpath == 0) {
	    vpi_printf("SDF ERROR: %s:%d: Could not find intermodpath!\n", sdf_fname, sdf_lineno);
	    return;
      }

      if (sdf_flag_inform) vpi_printf("SDF INFO: %s:%d: Created a vpiInterModPath\n", sdf_fname, sdf_lineno);

      s_vpi_delay delays;
      struct t_vpi_time delay_vals[12];

	/* Initialize delay structure */
      delays.da = delay_vals;
      delays.no_of_delays = delval_list->count;
      delays.time_type = vpiScaledRealTime;
      delays.mtm_flag = 0;
      delays.append_flag = 0;
      delays.pulsere_flag = 0;
      vpi_get_delays(intermodpath, &delays);

      vpiHandle delay_scope = vpi_handle(vpiScope, intermodpath);
      for (int idx = 0; idx < delval_list->count; idx += 1) {
            delay_vals[idx].type = vpiScaledRealTime;
            if (delval_list->val[idx].defined) {
                  double val = delval_list->val[idx].value * sdf_delay_scale(delay_scope);
                  if (increment) val += delay_vals[idx].real;
                  if (sdf_flag_inform) vpi_printf("SDF INFO: %s:%d: Putting delay: %f for index %d\n",
                                                  sdf_fname, sdf_lineno, val, idx);
                  delay_vals[idx].real = val;
            }
      }
      if (increment) {
            for (int idx = 0; idx < delval_list->count; idx += 1) {
                  if (!interconnect_increment_fits(delay_vals[idx].real, delay_scope)) {
                        vpi_printf("SDF WARNING: %s:%d: INTERCONNECT increment "
                                   "is outside the simulation time range; delays unchanged.\n",
                                   sdf_fname, sdf_lineno);
                        return;
                  }
            }
      }

	/* Put the new delays */
      vpi_put_delays(intermodpath, &delays);
}

/*
 * Apply the INTERCONNECT to every cell the current (CELL ...) entry
 * selected, as sdf_iopath_delays() does for an IOPATH.
 */
void sdf_interconnect_delays(struct interconnect_port_s port1,
                             struct interconnect_port_s port2,
                             const struct sdf_delval_list_s*delval_list,
                             bool increment,
                             const int sdf_lineno)
{
      unsigned idx;

      for (idx = 0 ; idx < sdf_cur_cells_cnt ; idx += 1) {
	    sdf_cur_cell = sdf_cur_cells[idx];
	    sdf_interconnect_delays_one(&port1, &port2, delval_list, increment, sdf_lineno);
      }
}

/*
 * Write the SDF delays into one module path.
 */
static void sdf_put_path_delays(vpiHandle path,
                                const struct sdf_delval_list_s*delval_list)
{
      s_vpi_delay delays;
      struct t_vpi_time delay_vals[12];
      bool has_value = false;
      int idx;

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
		  has_value = true;
		  double val = delval_list->val[idx].value
		                * sdf_delay_scale(sdf_cur_cell);
		  if (sdf_delay_increment)
			delay_vals[idx].real += val;
		  else
			delay_vals[idx].real = val;
	    }
      }

	/* An IOPATH that supplies no values leaves the path untouched: a
	   short replacement would regenerate the X/Z delays even when its
	   rise/fall values are unchanged. */
      if (has_value) vpi_put_delays(path, &delays);
}

/*
 * Does the module path match the IOPATH src/dst/edge?
 */
static int sdf_path_matches(vpiHandle path, int vpi_edge, const char*src,
                            const char*dst)
{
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
	    return 0;
	/* The edge type must match too. But note that if this
	   IOPATH has no edge, then it matches with all edges of
	   the modpath object. */
/* --> Is this correct in the context of the 10, 01, etc. edges? */
      if (vpi_edge != vpiNoEdge && vpi_get(vpiEdge,path_t_in) != vpi_edge)
	    return 0;

	/* If the dst name doesn't match, go on. */
      if (strcmp(dst,vpi_get_str(vpiName,path_out)) != 0)
	    return 0;

      return 1;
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
	    if (! sdf_path_matches(path, vpi_edge, src, dst))
		  continue;

	      /* Ah, this must be a match! */
	    sdf_put_path_delays(path, delval_list);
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
/* An INCREMENT IOPATH is not applied to the cells of a wildcard instance. */
static bool sdf_wildcard_increment_refused(int sdf_lineno)
{
      if (!sdf_cur_wildcard || !sdf_delay_increment) return false;
      vpi_printf("SDF WARNING: %s:%d: INCREMENT IOPATH is not supported for a wildcard instance.\n",
                 sdf_fname, sdf_lineno);
      return true;
}

void sdf_iopath_delays(int vpi_edge, const char*src, const char*dst,
                       const struct sdf_delval_list_s*delval_list,
                       const int sdf_lineno)
{
      unsigned idx;

      if (sdf_wildcard_increment_refused(sdf_lineno)) return;
      for (idx = 0 ; idx < sdf_cur_cells_cnt ; idx += 1) {
	    sdf_cur_cell = sdf_cur_cells[idx];
	    sdf_iopath_delays_one(vpi_edge, src, dst, delval_list, sdf_lineno);
      }
}

/*
 * Conditions of state-dependent paths.
 *
 * A COND expression from the SDF file and the condition of an if()
 * module path (vpi_get_str(_vpiModPathCondition, path)) are both text
 * in the canonical form of ivl_path_condit_text(): identifiers (a
 * name that is not a simple identifier is escaped: \x&y and a space),
 * the constants 1'b0/1'b1 (also 'b0, 0, 1 ...), ! and ~, and the binary
 * operators || && | ^ ~^ & == != === !==. The two are the same
 * condition when they agree for every 0/1 value of the ports they
 * name, so "D===1'b1 && SE===1'b1" matches "(SE)&&(D)" too.
 */
enum sdf_cond_op_e {
      SDF_COND_CONST, SDF_COND_VAR, SDF_COND_NOT,
      SDF_COND_LAND, SDF_COND_LOR, SDF_COND_AND, SDF_COND_OR,
      SDF_COND_XOR, SDF_COND_XNOR, SDF_COND_EQ, SDF_COND_NE
};

struct sdf_cond_node_s {
      enum sdf_cond_op_e op;
      int value;    /* SDF_COND_CONST: 0/1, SDF_COND_VAR: variable index */
      struct sdf_cond_node_s*l;
      struct sdf_cond_node_s*r;
};

/* The largest number of distinct ports two conditions may name. */
#define SDF_COND_MAX_VARS 16

struct sdf_cond_parse_s {
      const char*cp;
      int error;
      unsigned nvars;
      char*vars[SDF_COND_MAX_VARS];
};

static void sdf_cond_free(struct sdf_cond_node_s*node)
{
      if (node == 0) return;
      sdf_cond_free(node->l);
      sdf_cond_free(node->r);
      free(node);
}

static struct sdf_cond_node_s* sdf_cond_node(enum sdf_cond_op_e op,
                                             struct sdf_cond_node_s*l,
                                             struct sdf_cond_node_s*r)
{
      struct sdf_cond_node_s*node = malloc(sizeof(*node));
      node->op = op;
      node->value = 0;
      node->l = l;
      node->r = r;
      return node;
}

static void sdf_cond_skip_space(struct sdf_cond_parse_s*ps)
{
      while (isspace((unsigned char)*ps->cp)) ps->cp += 1;
}

/* Consume the operator tok if it is next, but not when it is only the
   start of the longer operator notlong (e.g. "&" in "&&"). */
static int sdf_cond_accept(struct sdf_cond_parse_s*ps, const char*tok,
                           const char*notlong)
{
      size_t len = strlen(tok);
      sdf_cond_skip_space(ps);
      if (strncmp(ps->cp, tok, len) != 0) return 0;
      if (notlong && strncmp(ps->cp, notlong, strlen(notlong)) == 0)
	    return 0;
      ps->cp += len;
      return 1;
}

/* A character that may follow the first one of a simple identifier. */
static int sdf_cond_is_ident_char(int ch)
{
      return isalnum(ch) || ch == '_' || ch == '$';
}

static struct sdf_cond_node_s* sdf_cond_parse_lor(struct sdf_cond_parse_s*ps);

static struct sdf_cond_node_s* sdf_cond_parse_primary(struct sdf_cond_parse_s*ps)
{
      const char*start;
      size_t len;
      char*text;
      struct sdf_cond_node_s*node;
      unsigned idx;

      sdf_cond_skip_space(ps);
      if (sdf_cond_accept(ps, "!", "!=")) {
	    return sdf_cond_node(SDF_COND_NOT, sdf_cond_parse_primary(ps), 0);
      }
      if (sdf_cond_accept(ps, "~", "~^")) {
	    return sdf_cond_node(SDF_COND_NOT, sdf_cond_parse_primary(ps), 0);
      }
      if (sdf_cond_accept(ps, "(", 0)) {
	    node = sdf_cond_parse_lor(ps);
	    if (! sdf_cond_accept(ps, ")", 0)) ps->error = 1;
	    return node;
      }

	/* A scalar constant: 0, 1, 'b0, 1'b1, 1'd0 ... (an identifier
	   cannot start with a digit or a quote). The value must be 0 or
	   1, leading zeros allowed. */
      if (isdigit((unsigned char)*ps->cp) || *ps->cp == '\'') {
	    const char*digits = ps->cp;
	    while (isdigit((unsigned char)*ps->cp)) ps->cp += 1;
	    if (*ps->cp == '\'') {
		  ps->cp += 1;
		  if (*ps->cp == 's' || *ps->cp == 'S') ps->cp += 1;
		  if (*ps->cp == 0 || strchr("bBdDoOhH", *ps->cp) == 0) {
			ps->error = 1;
			return 0;
		  }
		  ps->cp += 1;
		  digits = ps->cp;
		  while (isalnum((unsigned char)*ps->cp)) ps->cp += 1;
	    }
	    while (digits < ps->cp-1 && *digits == '0') digits += 1;
	    if (sdf_cond_is_ident_char((unsigned char)*ps->cp)
		|| ps->cp - digits != 1
		|| (digits[0] != '0' && digits[0] != '1')) {
		  ps->error = 1;
		  return 0;
	    }
	    node = sdf_cond_node(SDF_COND_CONST, 0, 0);
	    node->value = digits[0] - '0';
	    return node;
      }

	/* Otherwise it is a port name: a simple identifier, or an
	   escaped identifier, a backslash then every character up to
	   the next white space. The name of \abc is abc, the same port
	   as the simple identifier abc. */
      if (*ps->cp == '\\') {
	    ps->cp += 1;
	    start = ps->cp;
	    while (*ps->cp && ! isspace((unsigned char)*ps->cp))
		  ps->cp += 1;
      } else if (isalpha((unsigned char)*ps->cp) || *ps->cp == '_') {
	    start = ps->cp;
	    while (sdf_cond_is_ident_char((unsigned char)*ps->cp))
		  ps->cp += 1;
      } else {
	    start = ps->cp;
      }
      len = ps->cp - start;
      if (len == 0) {
	    ps->error = 1;
	    return 0;
      }

      text = malloc(len + 1);
      memcpy(text, start, len);
      text[len] = 0;
      sdf_cond_skip_space(ps);
      if (*ps->cp == '[') {
            char*end;
            long bit;
            char*selected;
            ps->cp += 1;
            sdf_cond_skip_space(ps);
            errno = 0;
            bit = strtol(ps->cp, &end, 10);
            if (end == ps->cp || errno == ERANGE) {
                  free(text);
                  ps->error = 1;
                  return 0;
            }
            ps->cp = end;
            sdf_cond_skip_space(ps);
            if (*ps->cp != ']') {
                  free(text);
                  ps->error = 1;
                  return 0;
            }
            ps->cp += 1;
            selected = malloc(len + 32);
            /* Whitespace cannot occur inside an identifier: a literal escaped
               name containing brackets must remain distinct from a select. */
            snprintf(selected, len + 32, "%s [%ld]", text, bit);
            free(text);
            text = selected;
      }

      for (idx = 0 ; idx < ps->nvars ; idx += 1) {
	    if (strcmp(ps->vars[idx], text) == 0)
		  break;
      }
      if (idx == ps->nvars) {
	    if (ps->nvars == SDF_COND_MAX_VARS) {
		  free(text);
		  ps->error = 1;
		  return 0;
	    }
	    ps->vars[ps->nvars++] = text;
      } else {
            free(text);
      }
      node = sdf_cond_node(SDF_COND_VAR, 0, 0);
      node->value = (int)idx;
      return node;
}

static struct sdf_cond_node_s* sdf_cond_parse_eq(struct sdf_cond_parse_s*ps)
{
      struct sdf_cond_node_s*node = sdf_cond_parse_primary(ps);
      for (;;) {
	    if (sdf_cond_accept(ps, "===", 0) || sdf_cond_accept(ps, "==", 0))
		  node = sdf_cond_node(SDF_COND_EQ, node, sdf_cond_parse_primary(ps));
	    else if (sdf_cond_accept(ps, "!==", 0) || sdf_cond_accept(ps, "!=", 0))
		  node = sdf_cond_node(SDF_COND_NE, node, sdf_cond_parse_primary(ps));
	    else
		  return node;
      }
}

static struct sdf_cond_node_s* sdf_cond_parse_and(struct sdf_cond_parse_s*ps)
{
      struct sdf_cond_node_s*node = sdf_cond_parse_eq(ps);
      while (sdf_cond_accept(ps, "&", "&&"))
	    node = sdf_cond_node(SDF_COND_AND, node, sdf_cond_parse_eq(ps));
      return node;
}

static struct sdf_cond_node_s* sdf_cond_parse_xor(struct sdf_cond_parse_s*ps)
{
      struct sdf_cond_node_s*node = sdf_cond_parse_and(ps);
      for (;;) {
	    if (sdf_cond_accept(ps, "~^", 0) || sdf_cond_accept(ps, "^~", 0))
		  node = sdf_cond_node(SDF_COND_XNOR, node, sdf_cond_parse_and(ps));
	    else if (sdf_cond_accept(ps, "^", 0))
		  node = sdf_cond_node(SDF_COND_XOR, node, sdf_cond_parse_and(ps));
	    else
		  return node;
      }
}

static struct sdf_cond_node_s* sdf_cond_parse_or(struct sdf_cond_parse_s*ps)
{
      struct sdf_cond_node_s*node = sdf_cond_parse_xor(ps);
      while (sdf_cond_accept(ps, "|", "||"))
	    node = sdf_cond_node(SDF_COND_OR, node, sdf_cond_parse_xor(ps));
      return node;
}

static struct sdf_cond_node_s* sdf_cond_parse_land(struct sdf_cond_parse_s*ps)
{
      struct sdf_cond_node_s*node = sdf_cond_parse_or(ps);
      while (sdf_cond_accept(ps, "&&", 0))
	    node = sdf_cond_node(SDF_COND_LAND, node, sdf_cond_parse_or(ps));
      return node;
}

static struct sdf_cond_node_s* sdf_cond_parse_lor(struct sdf_cond_parse_s*ps)
{
      struct sdf_cond_node_s*node = sdf_cond_parse_land(ps);
      while (sdf_cond_accept(ps, "||", 0))
	    node = sdf_cond_node(SDF_COND_LOR, node, sdf_cond_parse_land(ps));
      return node;
}

/*
 * Parse a condition, adding the ports it names to ps->vars. Returns
 * nil if the text is not a condition this can evaluate.
 */
static struct sdf_cond_node_s* sdf_cond_parse(struct sdf_cond_parse_s*ps,
                                              const char*text)
{
      struct sdf_cond_node_s*node;

      if (text == 0) return 0;
      ps->cp = text;
      ps->error = 0;
      node = sdf_cond_parse_lor(ps);
      sdf_cond_skip_space(ps);
      if (ps->error || *ps->cp != 0) {
	    sdf_cond_free(node);
	    return 0;
      }
      return node;
}

static int sdf_cond_eval(const struct sdf_cond_node_s*node, unsigned long vals)
{
      switch (node->op) {
	  case SDF_COND_CONST: return node->value;
	  case SDF_COND_VAR:   return (vals >> node->value) & 1;
	  case SDF_COND_NOT:   return ! sdf_cond_eval(node->l, vals);
	  case SDF_COND_LAND:
	  case SDF_COND_AND:
	    return sdf_cond_eval(node->l, vals) && sdf_cond_eval(node->r, vals);
	  case SDF_COND_LOR:
	  case SDF_COND_OR:
	    return sdf_cond_eval(node->l, vals) || sdf_cond_eval(node->r, vals);
	  case SDF_COND_XOR:
	  case SDF_COND_NE:
	    return sdf_cond_eval(node->l, vals) != sdf_cond_eval(node->r, vals);
	  case SDF_COND_XNOR:
	  case SDF_COND_EQ:
	    return sdf_cond_eval(node->l, vals) == sdf_cond_eval(node->r, vals);
      }
      assert(0);
      return 0;
}

/*
 * A condition reduced to a canonical truth table.
 *
 * Annotating a netlist compares the same few condition texts over and
 * over: every instance of a cell type has the same if() paths, and the
 * SDF file repeats the same COND expressions for them. So each distinct
 * text is parsed and tabulated once per $sdf_annotate call and kept in
 * a hash table keyed by the text. The table is over the ports the
 * condition actually depends on (its support), sorted by name, so two
 * conditions are the same logic function exactly when their supports
 * and their tables are equal: "(A)&&((B)||(!(B)))" is the same as "A".
 */
struct sdf_cond_fn_s {
      char*text;              /* The key, the condition text. */
      int ok;                 /* 0 if the text cannot be evaluated. */
      unsigned nvars;         /* The support ... */
      char**vars;             /* ... sorted by strcmp(). */
      unsigned char*table;    /* 1<<nvars values, 0 or 1. */
      struct sdf_cond_fn_s*next;
};

#define SDF_COND_HASH_SIZE 1024
static struct sdf_cond_fn_s*sdf_cond_hash[SDF_COND_HASH_SIZE];

static unsigned sdf_cond_hash_text(const char*text)
{
      unsigned hash = 2166136261u;
      for ( ; *text ; text += 1) {
	    hash ^= (unsigned char)*text;
	    hash *= 16777619u;
      }
      return hash % SDF_COND_HASH_SIZE;
}

static void sdf_cond_tabulate(struct sdf_cond_fn_s*fn)
{
      struct sdf_cond_parse_s ps;
      struct sdf_cond_node_s*node;
      unsigned char*full;
      unsigned sup[SDF_COND_MAX_VARS];
      unsigned long vals, lim, bit;
      unsigned idx, jdx, nsup = 0;

      ps.nvars = 0;
      node = sdf_cond_parse(&ps, fn->text);
      if (node == 0) {
	    for (idx = 0 ; idx < ps.nvars ; idx += 1) free(ps.vars[idx]);
	    fn->ok = 0;
	    return;
      }

      lim = 1UL << ps.nvars;
      full = malloc(lim);
      for (vals = 0 ; vals < lim ; vals += 1)
	    full[vals] = sdf_cond_eval(node, vals) ? 1 : 0;
      sdf_cond_free(node);

	/* The support: the ports whose value changes the result. */
      for (idx = 0 ; idx < ps.nvars ; idx += 1) {
	    bit = 1UL << idx;
	    for (vals = 0 ; vals < lim ; vals += 1) {
		  if ((vals & bit) == 0 && full[vals] != full[vals|bit])
			break;
	    }
	    if (vals < lim) sup[nsup++] = idx;
	    else free(ps.vars[idx]);
      }

	/* Sort the support by name (insertion sort, at most
	   SDF_COND_MAX_VARS entries). */
      for (idx = 1 ; idx < nsup ; idx += 1) {
	    unsigned tmp = sup[idx];
	    for (jdx = idx ; jdx > 0
		   && strcmp(ps.vars[sup[jdx-1]], ps.vars[tmp]) > 0 ; jdx -= 1)
		  sup[jdx] = sup[jdx-1];
	    sup[jdx] = tmp;
      }

      fn->ok = 1;
      fn->nvars = nsup;
      fn->vars = malloc((nsup ? nsup : 1) * sizeof(char*));
      for (idx = 0 ; idx < nsup ; idx += 1)
	    fn->vars[idx] = ps.vars[sup[idx]];
      fn->table = malloc(1UL << nsup);
      for (vals = 0 ; vals < (1UL << nsup) ; vals += 1) {
	    unsigned long src = 0;
	    for (idx = 0 ; idx < nsup ; idx += 1) {
		  if (vals & (1UL << idx)) src |= 1UL << sup[idx];
	    }
	    fn->table[vals] = full[src];
      }
      free(full);
}

/*
 * Find (or make) the cache entry for a condition text.
 */
static const struct sdf_cond_fn_s* sdf_cond_lookup(const char*text)
{
      unsigned hash = sdf_cond_hash_text(text);
      struct sdf_cond_fn_s*fn;

      for (fn = sdf_cond_hash[hash] ; fn ; fn = fn->next) {
	    if (strcmp(fn->text, text) == 0) return fn;
      }

      fn = calloc(1, sizeof(*fn));
      fn->text = strdup(text);
      sdf_cond_tabulate(fn);
      fn->next = sdf_cond_hash[hash];
      sdf_cond_hash[hash] = fn;
      return fn;
}

static void sdf_cond_cache_clear(void)
{
      unsigned hash, idx;
      struct sdf_cond_fn_s*fn;

      for (hash = 0 ; hash < SDF_COND_HASH_SIZE ; hash += 1) {
	    while ( (fn = sdf_cond_hash[hash]) ) {
		  sdf_cond_hash[hash] = fn->next;
		  if (fn->ok) {
			for (idx = 0 ; idx < fn->nvars ; idx += 1)
			      free(fn->vars[idx]);
			free(fn->vars);
			free(fn->table);
		  }
		  free(fn->text);
		  free(fn);
	    }
      }
}

/*
 * Compare two conditions. Returns 1 if they are the same logic
 * function, 0 if they differ and -1 if either cannot be evaluated.
 */
static int sdf_cond_same(const struct sdf_cond_fn_s*a,
                         const struct sdf_cond_fn_s*b)
{
      unsigned idx;

      if (! a->ok || ! b->ok) return -1;
      if (a == b) return 1;
      if (a->nvars != b->nvars) return 0;
      for (idx = 0 ; idx < a->nvars ; idx += 1) {
	    if (strcmp(a->vars[idx], b->vars[idx]) != 0) return 0;
      }
      return memcmp(a->table, b->table, 1UL << a->nvars) == 0;
}

/*
 * Apply a conditional IOPATH -- (COND <expr> (IOPATH ...)) or
 * (CONDELSE (IOPATH ...)) -- to the current cell. cond is the COND
 * expression, or nil for CONDELSE.
 *
 * Of the module paths that match src/dst/edge:
 *
 *   CONDELSE annotates the default path(s) of the arc, the one(s) that
 *   apply when no if() condition holds: the ifnone path(s), or, when
 *   the arc has no ifnone path, its unconditional path(s). IEEE
 *   1364-2005 14.2.4.3 does not allow an ifnone and an unconditional
 *   path for the same arc, so the two cannot compete. CONDELSE never
 *   annotates an if() path.
 *
 *   COND annotates the if() path(s) whose condition is the COND
 *   expression. A bare scalar identifier matches its original source
 *   identifier. Supported comparison and ordered AND expressions match their
 *   original source keys; other compound expressions compare as logic only
 *   against paths without a comparison/AND key (sdf_cond_same()).
 *   It never annotates an ifnone or unconditional path. A COND
 *   that is the condition of no if() path is an SDF ERROR. If some
 *   if() conditions could not be compared (they have no condition
 *   text) the COND may be one of them, so it is skipped with a warning
 *   (-sdf-warn) instead, but never applied to one of them.
 *
 *   Only when the COND expression itself cannot be evaluated is an
 *   if() path picked without comparing: a lone if() path per edge is
 *   annotated, with a warning (-sdf-warn), and two or more are
 *   skipped as ambiguous.
 */
enum sdf_path_kind_e { SDF_PATH_PLAIN, SDF_PATH_IFNONE, SDF_PATH_CONDIT };

static void sdf_cond_iopath_delays_one(int vpi_edge, const char*src,
                                       const char*dst,
                                       const struct sdf_delval_list_s*delval_list,
                                       const int sdf_lineno,
                                       const struct sdf_cond_fn_s*cond,
                                       const char*condition_key)
{
      const char*cond_kind = cond ? "COND" : "CONDELSE";
      vpiHandle iter, path;
      vpiHandle*paths = 0;
      enum sdf_path_kind_e*kind = 0;
      int*pick = 0;
      unsigned npaths = 0, maxpaths = 0, idx, jdx;
      unsigned n_ifnone = 0, n_condit = 0;
      unsigned n_pick = 0, n_unknown = 0;

      if (sdf_cur_cell == 0)
	    return;

      iter = vpi_iterate(vpiModPath, sdf_cur_cell);
      if (iter) while ( (path = vpi_scan(iter)) ) {
	    if (! sdf_path_matches(path, vpi_edge, src, dst))
		  continue;
	    if (npaths == maxpaths) {
		  maxpaths = maxpaths ? 2*maxpaths : 8;
		  paths = realloc(paths, maxpaths*sizeof(vpiHandle));
		  kind = realloc(kind, maxpaths*sizeof(enum sdf_path_kind_e));
	    }
	    if (vpi_get(vpiModPathHasIfNone, path)) {
		  kind[npaths] = SDF_PATH_IFNONE;
		  n_ifnone += 1;
	    } else if (vpi_get(_vpiModPathCondition, path)) {
		  kind[npaths] = SDF_PATH_CONDIT;
		  n_condit += 1;
	    } else {
		  kind[npaths] = SDF_PATH_PLAIN;
	    }
	    paths[npaths++] = path;
      }

      if (npaths == 0) {
	    vpi_printf("SDF ERROR: %s:%d: Unable to match %s ModPath %s%s -> %s in %s\n",
	               sdf_fname, sdf_lineno, cond_kind,
	               edge_str(vpi_edge), src, dst,
	               vpi_get_str(vpiFullName, sdf_cur_cell));
	    return;
      }

      pick = calloc(npaths, sizeof(int));

      if (cond == 0) {
	      /* CONDELSE: the ifnone path(s), else, on a state-dependent
	         arc (one with if() paths), the unconditional path(s). An
	         arc without if() paths has no default for CONDELSE. */
	    enum sdf_path_kind_e want = n_ifnone ? SDF_PATH_IFNONE
	                                         : SDF_PATH_PLAIN;
	    for (idx = 0 ; idx < npaths ; idx += 1) {
		  if (want == SDF_PATH_PLAIN && n_condit == 0) break;
		  if (kind[idx] == want) {
			pick[idx] = 1;
			n_pick += 1;
		  }
	    }

      } else if (n_condit == 0) {
	      /* A COND never identifies an unconditional or ifnone path. */

      } else if (cond->ok) {
	      /* COND: the if() path(s) with the same condition. */
	    for (idx = 0 ; idx < npaths ; idx += 1) {
		  const char*text;
		  int same = -1;
		  if (kind[idx] != SDF_PATH_CONDIT)
			continue;
                  const char*key = vpi_get_str(_vpiModPathConditionKey, paths[idx]);
                  if (condition_key && key) {
                        /* Source identities preserve comparison type, scalar
                           width and ordered AND grouping before optimization. */
                        same = strcmp(key, condition_key) == 0;
                  } else if (condition_key && condition_key[0] != ' ') {
                        text = vpi_get_str(_vpiModPathCondition, paths[idx]);
                        same = text ? 0 : -1;
                  } else if (key && key[0] == ' ' && strcmp(key, " U") != 0) {
                        /* A legacy expression must not alias an upstream
                           comparison or AND tree through Boolean equivalence. */
                        same = 0;
                  } else {
                        text = vpi_get_str(_vpiModPathCondition, paths[idx]);
                        if (text) same = sdf_cond_same(cond, sdf_cond_lookup(text));
                        else if (condition_key) same = 0;
                  }
		  if (same > 0) {
			pick[idx] = 1;
			n_pick += 1;
		  } else if (same < 0) {
			n_unknown += 1;
		  }
	    }

	    if (n_pick == 0 && n_unknown > 0) {
		  if (sdf_flag_warning)
			vpi_printf("SDF WARNING: %s:%d: COND is the condition of "
			           "no if() path %s%s -> %s in %s, but %u if() "
			           "path condition(s) cannot be compared -- "
			           "skipped.\n",
			           sdf_fname, sdf_lineno,
			           edge_str(vpi_edge), src, dst,
			           vpi_get_str(vpiFullName, sdf_cur_cell),
			           n_unknown);
		  free(pick);
		  free(kind);
		  free(paths);
		  return;
	    }

      } else {
	      /* The COND expression cannot be evaluated. A lone if()
	         path per edge is still the one it means; with two or
	         more on an edge the choice is ambiguous. */
	    for (idx = 0 ; idx < npaths ; idx += 1) {
		  if (kind[idx] != SDF_PATH_CONDIT) continue;
		  for (jdx = idx+1 ; jdx < npaths ; jdx += 1) {
			if (kind[jdx] == SDF_PATH_CONDIT
			    && vpi_get(vpiEdge, vpi_handle(vpiModPathIn, paths[idx]))
			    == vpi_get(vpiEdge, vpi_handle(vpiModPathIn, paths[jdx])))
			      break;
		  }
		  if (jdx < npaths) break;
	    }
	    if (idx < npaths) {
		  if (sdf_flag_warning)
			vpi_printf("SDF WARNING: %s:%d: COND selects %u module paths "
			           "%s%s -> %s in %s; cannot disambiguate the "
			           "conditional path -- skipped.\n",
			           sdf_fname, sdf_lineno, n_condit,
			           edge_str(vpi_edge), src, dst,
			           vpi_get_str(vpiFullName, sdf_cur_cell));
		  free(pick);
		  free(kind);
		  free(paths);
		  return;
	    }
	    for (idx = 0 ; idx < npaths ; idx += 1) {
		  if (kind[idx] == SDF_PATH_CONDIT) {
			pick[idx] = 1;
			n_pick += 1;
		  }
	    }
	    if (sdf_flag_warning)
		  vpi_printf("SDF WARNING: %s:%d: COND expression cannot be "
		             "compared with the path conditions; annotating the "
		             "only if() path %s%s -> %s in %s.\n",
		             sdf_fname, sdf_lineno,
		             edge_str(vpi_edge), src, dst,
		             vpi_get_str(vpiFullName, sdf_cur_cell));
      }

      if (n_pick == 0 && cond == 0) {
	    vpi_printf("SDF ERROR: %s:%d: Unable to match CONDELSE ModPath %s%s -> %s in %s\n",
	               sdf_fname, sdf_lineno, edge_str(vpi_edge), src, dst,
	               vpi_get_str(vpiFullName, sdf_cur_cell));
	    free(pick);
	    free(kind);
	    free(paths);
	    return;
      }

      if (n_pick == 0) {
	    vpi_printf("SDF ERROR: %s:%d: Unable to match %s ModPath %s%s -> %s in %s"
	               " (%s)\n",
	               sdf_fname, sdf_lineno, cond_kind,
	               edge_str(vpi_edge), src, dst,
	               vpi_get_str(vpiFullName, sdf_cur_cell),
	               cond == 0 ? "no ifnone or unconditional path"
	               : n_condit == 0 ? "no if() path"
	               : "no if() path has this condition");
	    free(pick);
	    free(kind);
	    free(paths);
	    return;
      }

      for (idx = 0 ; idx < npaths ; idx += 1) {
	    if (pick[idx] == 1)
		  sdf_put_path_delays(paths[idx], delval_list);
      }

      free(pick);
      free(kind);
      free(paths);
}

void sdf_cond_iopath_delays(int vpi_edge, const char*src, const char*dst,
                            const struct sdf_delval_list_s*delval_list,
                            const int sdf_lineno, const char*cond_text,
                            const char*condition_key)
{
      const struct sdf_cond_fn_s*cond;
      unsigned idx;

      if (sdf_wildcard_increment_refused(sdf_lineno)) return;
      cond = cond_text ? sdf_cond_lookup(cond_text) : 0;
      for (idx = 0 ; idx < sdf_cur_cells_cnt ; idx += 1) {
	    sdf_cur_cell = sdf_cur_cells[idx];
	    sdf_cond_iopath_delays_one(vpi_edge, src, dst, delval_list,
	                               sdf_lineno, cond, condition_key);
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

	    } else if (strcmp(vlog_info.argv[idx],"-sdf-disable-unsupplied-checks") == 0) {
		  sdf_flag_disable_unsupplied_checks = 1;

	    } else if (strcmp(vlog_info.argv[idx],"-sdf-keep-declared-limits") == 0) {
		  sdf_flag_disable_unsupplied_checks = 0;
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

/* Check the same scope-precision rounding and global tick range used by
 * the single-limit timing object's vpi_put_delays implementation. The VPI setter returns
 * void, so reject an unrepresentable SDF value before reporting annotation. */
static int sdf_tchk_limit_valid(double value, vpiHandle scope)
{
      if (!scope || !isfinite(value) || value < 0) return 0;
      int precision = vpi_get(vpiTimePrecision, scope);
      int local_shift = vpi_get(vpiTimeUnit, scope) - precision;
      int global_shift = precision - vpi_get(vpiTimePrecision, 0);
      if (local_shift < 0 || global_shift < 0) return 0;
      double scaled = value * pow(10.0, local_shift);
      if (!isfinite(scaled)) return 0;
      double rounded = floor(scaled + 0.5);
      long double total = (long double)rounded * powl(10.0L, global_shift);
      return isfinite(total) && total < ldexpl(1.0L, 64);
}

/* Match the supported source expression, not its value at annotation time.
 * An absent SDF condition is a wildcard; an explicit one requires the same
 * local scalar signal and expression form on that timing-check terminal. */
static int sdf_tchk_condition_matches(vpiHandle term,
                                     struct sdf_tchk_condition_s condition)
{
      if (condition.kind == SDF_TCHK_COND_NONE) return 1;
      vpiHandle expression = vpi_handle(vpiCondition, term);
      if (!expression) return 0;
      vpiHandle signal = expression;
      if (condition.kind == SDF_TCHK_COND_EQ0 ||
          condition.kind == SDF_TCHK_COND_EQ1) {
            if (vpi_get(vpiType, expression) != vpiOperation ||
                vpi_get(vpiOpType, expression) != vpiCaseEqOp) return 0;
            vpiHandle operands = vpi_iterate(vpiOperand, expression);
            vpiHandle operand, pair[2];
            unsigned count = 0;
            while (operands && (operand = vpi_scan(operands))) {
                  if (count == 2) {
                        vpi_free_object(operands);
                        return 0;
                  }
                  pair[count++] = operand;
            }
            if (count != 2 || vpi_get(vpiType, pair[1]) != vpiConstant ||
                vpi_get(vpiSize, pair[1]) != 1) return 0;
            s_vpi_value value;
            value.format = vpiScalarVal;
            vpi_get_value(pair[1], &value);
            int wanted = condition.kind == SDF_TCHK_COND_EQ0 ? vpi0 : vpi1;
            if (value.value.scalar != wanted) return 0;
            signal = pair[0];
      } else if (condition.kind != SDF_TCHK_COND_BARE) return 0;
      int type = vpi_get(vpiType, signal);
      if ((type != vpiNet && type != vpiReg) || vpi_get(vpiSize, signal) != 1)
            return 0;
      const char* name = vpi_get_str(vpiName, signal);
      return name && !strcmp(condition.name, name);
}

static int sdf_tchk_terminal_matches(vpiHandle check, int role,
                                    struct sdf_tchk_port_s event)
{
      struct port_with_edge_s port = event.port;
      vpiHandle term = vpi_handle(role, check);
      if (!term || (port.vpi_edge != vpiNoEdge &&
                    vpi_get(vpiEdge, term) != port.vpi_edge)) return 0;
      vpiHandle signal = vpi_handle(vpiExpr, term);
      return signal && !strcmp(port.string_val, vpi_get_str(vpiName, signal)) &&
            sdf_tchk_condition_matches(term, event.condition);
}

/* After an annotation, a timing check below the annotated scope whose limit
 * no SDF record supplied would otherwise run with the limit written in the
 * cell model, which for library cells is a placeholder (often 1.0), not the
 * characterized value. Disable it so it cannot fire a false violation, and
 * report how many of each kind were disabled. A later $sdf_annotate that
 * supplies the limit enables the check again. This is an opt-in library
 * model policy, not the default behavior of SDF backannotation. */
struct sdf_unsupplied_s {
      unsigned count[6];
};

static int sdf_tchk_kind_index(int type)
{
      switch (type) {
          case vpiSetup: return 0;
          case vpiHold: return 1;
          case vpiRecovery: return 2;
          case vpiRemoval: return 3;
          case vpiWidth: return 4;
          case vpiPeriod: return 5;
          default: return -1;
      }
}

static void sdf_disable_unsupplied_checks(vpiHandle scope,
                                          struct sdf_unsupplied_s*seen)
{
      vpiHandle checks = vpi_iterate(vpiTchk, scope);
      vpiHandle check;
      while (checks && (check = vpi_scan(checks))) {
            int kind = sdf_tchk_kind_index(vpi_get(vpiTchkType, check));
            if (kind < 0 || vpi_get(_vpiTchkLimitSupplied, check) == 1)
                  continue;
            if (vpi_get(_vpiTchkEnabled, check) != 1) continue;
            s_vpi_value off;
            off.format = vpiIntVal;
            off.value.integer = 0;
            vpi_put_value(check, &off, 0, vpiNoDelay);
            seen->count[kind] += 1;
      }
      vpiHandle children = vpi_iterate(vpiModule, scope);
      vpiHandle child;
      while (children && (child = vpi_scan(children)))
            sdf_disable_unsupplied_checks(child, seen);
}

static void sdf_report_unsupplied_checks(vpiHandle scope)
{
      if (!sdf_flag_disable_unsupplied_checks) return;
      static const char*names[6] = {"$setup", "$hold", "$recovery",
                                    "$removal", "$width", "$period"};
      struct sdf_unsupplied_s seen;
      memset(&seen, 0, sizeof seen);
      sdf_disable_unsupplied_checks(scope, &seen);
      for (unsigned idx = 0; idx < 6; idx += 1) {
            if (!seen.count[idx]) continue;
            vpi_printf("SDF WARNING: %s: %u %s timing check(s) under %s have "
                       "no SDF limit; disabled instead of using the "
                       "declared placeholder limit.\n",
                       sdf_fname, seen.count[idx], names[idx],
                       vpi_get_str(vpiFullName, scope));
      }
}

// A library wrapper can forward its clock to the module that declares
// the pulse-width check. Follow only a proved direct scalar port connection
// to one immediate child check. Local matches always take precedence.
static vpiHandle sdf_wrapper_width(struct sdf_tchk_port_s event)
{
      if (!sdf_cur_cell_type_matches || event.condition.kind != SDF_TCHK_COND_NONE)
            return NULL;
      vpiHandle port = find_scope(sdf_cur_cell, event.port.string_val, vpiPort);
      if (!port) return NULL;

      vpiHandle match = NULL;
      bool ambiguous = false;
      vpiHandle children = vpi_iterate(vpiModule, sdf_cur_cell), child;
      while (children && (child = vpi_scan(children))) {
            vpiHandle checks = vpi_iterate(vpiTchk, child), check;
            while (checks && (check = vpi_scan(checks))) {
                  if (vpi_get(vpiTchkType, check) != vpiWidth) continue;
                  vpiHandle term = vpi_handle(vpiTchkRefTerm, check);
                  if (!term || (event.port.vpi_edge != vpiNoEdge &&
                                vpi_get(vpiEdge, term) != event.port.vpi_edge) ||
                      vpi_handle(_vpiTchkCondition, term)) continue;
                  vpiHandle signal = vpi_handle(vpiExpr, term);
                  if (!signal) continue;
                  char* name = strdup(vpi_get_str(vpiName, signal));
                  vpiHandle input = find_scope(child, name, vpiPort);
                  free(name);
                  if (!input || !vpi_handle_multi(_vpiDirectScalarInput, port, input))
                        continue;
                  ambiguous |= match != NULL;
                  match = check;
            }
      }
      return ambiguous ? NULL : match;
}

static void sdf_apply_single_limit(vpiHandle check, const char* check_name,
                                   const char* reference, double limit, int lineno)
{
      vpiHandle scope = vpi_handle(vpiScope, check);
      double scaled_limit = limit * sdf_delay_scale(scope);
      if (!sdf_tchk_limit_valid(scaled_limit, scope)) {
            vpi_printf("SDF ERROR: %s:%d: unrepresentable %s limit for %s\n",
                       sdf_fname, lineno, check_name, reference);
            return;
      }
      s_vpi_time value = {.type = vpiScaledRealTime, .real = scaled_limit};
      s_vpi_delay delays = {.da = &value, .no_of_delays = 1,
                            .time_type = vpiScaledRealTime};
      vpi_put_delays(check, &delays);
      if (sdf_flag_inform)
            vpi_printf("SDF INFO: %s:%d: %s %s limit %g\n",
                       sdf_fname, lineno, check_name, reference, value.real);
}

/* Single-limit matching follows the timing-check object/terminal scheme
 * introduced by Leo Moser's timingcheck-width work. Values use the SDF header
 * timescale; object type prevents WIDTH/PERIOD cross-binding. */
static void sdf_single_limit_one(int check_type, const char* check_name,
                             struct sdf_tchk_port_s event,
                             struct sdf_delay_s limit, int lineno)
{
      int edge = event.port.vpi_edge;
      const char* reference = event.port.string_val;
      if (!reference || event.condition.kind == SDF_TCHK_COND_UNSUPPORTED) {
            vpi_printf("SDF WARNING: %s:%d: Unsupported event form for %s. Skipping this entry.\n",
                       sdf_fname, lineno, check_name);
            return;
      }
      if (!sdf_cur_cell || !limit.defined ||
          (check_type == vpiPeriod && !sdf_cur_cell_type_matches)) return;
      if (!isfinite(limit.value) || limit.value < 0) {
            vpi_printf("SDF ERROR: %s:%d: invalid %s limit\n", sdf_fname, lineno, check_name);
            return;
      }
      vpiHandle checks = vpi_iterate(vpiTchk, sdf_cur_cell);
      vpiHandle check;
      unsigned matches = 0;
      while (checks && (check = vpi_scan(checks))) {
            if (vpi_get(vpiTchkType, check) != check_type ||
                !sdf_tchk_terminal_matches(check, vpiTchkRefTerm, event)) continue;
            /* Count object bindings, not successful value updates. */
            matches += 1;
            sdf_apply_single_limit(check, check_name, reference, limit.value, lineno);
      }
      if (!matches && check_type == vpiWidth) {
            vpiHandle forwarded = sdf_wrapper_width(event);
            if (forwarded) {
                  sdf_apply_single_limit(forwarded, check_name, reference, limit.value, lineno);
                  matches = 1;
            }
      }
      if (!matches)
            vpi_printf("SDF ERROR: %s:%d: Unable to match %s %s%s in %s\n",
                       sdf_fname, lineno, check_name, edge_str(edge), reference,
                       vpi_get_str(vpiFullName, sdf_cur_cell));
}

/* Apply each record to every cell selected by INSTANCE, including (*). */
static void sdf_single_limit(int check_type, const char* check_name,
                             struct sdf_tchk_port_s event,
                             struct sdf_delay_s limit, int lineno)
{
      for (unsigned idx = 0; idx < sdf_cur_cells_cnt; ++idx) {
            sdf_cur_cell = sdf_cur_cells[idx];
            sdf_single_limit_one(check_type, check_name, event,
                                 limit, lineno);
      }
}

void sdf_width_limits(struct sdf_tchk_port_s reference,
                      struct sdf_delay_s limit, int lineno)
{
      sdf_single_limit(vpiWidth, "WIDTH", reference, limit, lineno);
}

void sdf_period_limits(struct sdf_tchk_port_s reference,
                       struct sdf_delay_s limit, int lineno)
{
      sdf_single_limit(vpiPeriod, "PERIOD", reference, limit, lineno);
}

/* Convert an already validated limit using the same local rounding and
 * integer global scaling as vpi_put_delays. Keeping omitted slots in simulation
 * ticks avoids a lossy round trip through double precision. */
static void sdf_tchk_limit_time(double value, vpiHandle scope, p_vpi_time time)
{
      int precision = vpi_get(vpiTimePrecision, scope);
      int local_shift = vpi_get(vpiTimeUnit, scope) - precision;
      int global_shift = precision - vpi_get(vpiTimePrecision, 0);
      PLI_UINT64 ticks = (PLI_UINT64)(value * pow(10.0, local_shift) + 0.5);
      for (int idx = 0; idx < global_shift; idx += 1) ticks *= 10;
      time->type = vpiSimTime;
      time->high = ticks >> 32;
      time->low = ticks & 0xffffffff;
}

/* No runnable check of the addressed kind is not a terminal mismatch. */
static void sdf_unmatched_two_event(const char* name,
      struct sdf_tchk_port_s first, struct sdf_tchk_port_s second,
      unsigned candidates, int standalone, int lineno)
{
      if (standalone && !candidates) {
            if (sdf_flag_warning)
                  vpi_printf("SDF WARNING: %s:%d: %s %s -> %s: %s executes no "
                             "%s check; not annotated.\n", sdf_fname, lineno,
                             name, first.port.string_val, second.port.string_val,
                             vpi_get_str(vpiFullName, sdf_cur_cell), name);
      } else {
            vpi_printf("SDF ERROR: %s:%d: Unable to match %s %s -> %s in %s\n",
                       sdf_fname, lineno, name, first.port.string_val,
                       second.port.string_val, vpi_get_str(vpiFullName, sdf_cur_cell));
      }
}

/* A single entry can match both standalone and combined checks. Report
 * each negative component once per target kind in this instance. */
struct sdf_negative_reports {
      bool standalone[2];
      bool combined[2];
};

static void sdf_report_negative_limits(int target, vpiHandle scope, int lineno,
                                       double first, double second,
                                       struct sdf_negative_reports *reported)
{
      if (first >= 0.0 && second >= 0.0) return;
      bool sh = target == vpiSetupHold || target == vpiSetup || target == vpiHold;
      bool combined = target == vpiSetupHold || target == vpiRecrem;
      unsigned standalone_slot = target == vpiHold || target == vpiRemoval;
      const char *component[] = {sh ? "SETUP" : "RECOVERY", sh ? "HOLD" : "REMOVAL"};
      const double limit[] = {first, second};
      for (unsigned slot = 0; slot < 2; ++slot) {
            if (limit[slot] >= 0.0) continue;
            if (combined && !reported->combined[slot]) {
                  vpi_printf("SDF %s: %s:%d: sorry: negative %s limit on combined %s in %s is not currently supported; using zero.\n",
                             sh ? "ERROR" : "WARNING", sdf_fname, lineno, component[slot],
                             sh ? "SETUPHOLD" : "RECREM",
                             vpi_get_str(vpiFullName, scope));
                  reported->combined[slot] = true;
            } else if (!combined && slot == standalone_slot && !reported->standalone[slot]) {
                  vpi_printf("SDF ERROR: %s:%d: negative %s limit on standalone %s in %s; using zero.\n",
                             sdf_fname, lineno, component[slot], component[slot],
                             vpi_get_str(vpiFullName, scope));
                  reported->standalone[slot] = true;
            }
      }
}

/* SDF lists asynchronous reference before clock/data for RECOVERY, REMOVAL
 * and RECREM.
 * Standard cross-mapping updates standalone checks and the corresponding
 * combined limit slots. An omitted slot retains the existing object value. */
static void sdf_record_combined_pair(vpiHandle check, struct sdf_delay_s before,
                                     struct sdf_delay_s after, int lineno);

// A signed window (and its delayed terminals) can only start at time zero.
// Later annotations retain the normal clamping and diagnostic path.
static bool sdf_can_pair(void)
{
      s_vpi_time now = {.type = vpiSimTime};
      vpi_get_time(NULL, &now);
      return !now.high && !now.low;
}

static void sdf_recovery_removal_values_one(int check_type, struct sdf_tchk_port_s reference,
                                  struct sdf_tchk_port_s data,
                                  struct sdf_delay_s recovery,
                                  struct sdf_delay_s removal, int lineno)
{
      const char* name = check_type == vpiRecovery ? "RECOVERY" :
                         check_type == vpiRemoval ? "REMOVAL" : "RECREM";
      assert(check_type == vpiRecovery || check_type == vpiRemoval ||
             check_type == vpiRecrem);
      if (!data.port.string_val || !reference.port.string_val ||
          data.condition.kind == SDF_TCHK_COND_UNSUPPORTED ||
          reference.condition.kind == SDF_TCHK_COND_UNSUPPORTED) {
            vpi_printf("SDF WARNING: %s:%d: conditional or hierarchical %s event not supported.\n",
                       sdf_fname, lineno, name);
            return;
      }
      if (!sdf_cur_cell || !sdf_cur_cell_type_matches ||
          (!recovery.defined && !removal.defined)) return;
      if ((recovery.defined && !isfinite(recovery.value)) ||
          (removal.defined && !isfinite(removal.value))) {
            vpi_printf("SDF ERROR: %s:%d: invalid %s limit\n",
                       sdf_fname, lineno, name);
            return;
      }
      vpiHandle checks = vpi_iterate(vpiTchk, sdf_cur_cell);
      vpiHandle check;
      unsigned matches = 0, candidates = 0;
      struct sdf_negative_reports reported = {0};
      bool can_pair = sdf_can_pair();
      while (checks && (check = vpi_scan(checks))) {
            int target = vpi_get(vpiTchkType, check);
            if (target != vpiRecrem && target != vpiRecovery && target != vpiRemoval)
                  continue;
            if (check_type != vpiRecrem && target != check_type &&
                target != vpiRecrem) continue;
            if ((target == vpiRecovery && !recovery.defined) ||
                (target == vpiRemoval && !removal.defined)) continue;
            candidates += 1;
            if (!sdf_tchk_terminal_matches(check, vpiTchkDataTerm, data) ||
                !sdf_tchk_terminal_matches(check, vpiTchkRefTerm, reference))
                  continue;
            matches += 1;
            vpiHandle scope = vpi_handle(vpiScope, check);
            double scale = sdf_delay_scale(scope);
            double scaled_recovery = fabs(recovery.value) * scale;
            double scaled_removal = fabs(removal.value) * scale;
            // Validate the record before any write, including both supplied
            // values when the record also addresses a standalone peer.
            if ((recovery.defined && !sdf_tchk_limit_valid(scaled_recovery, scope)) ||
                (removal.defined && !sdf_tchk_limit_valid(scaled_removal, scope))) {
                  vpi_printf("SDF ERROR: %s:%d: unrepresentable %s limit\n",
                             sdf_fname, lineno, name);
                  continue;
            }
            bool negative = (recovery.defined && recovery.value < 0.0) ||
                            (removal.defined && removal.value < 0.0);
            if (target == vpiRecrem && (can_pair || !negative)) {
                  if (can_pair) sdf_record_combined_pair(check, recovery, removal, lineno);
                  if (negative) {
                        continue;
                  }
                  if (vpi_get(_vpiTchkSignedSetup, check) == 1 ||
                      vpi_get(_vpiTchkSignedHold, check) == 1) {
                        vpi_printf("SDF ERROR: %s:%d: cannot update a signed combined check with an unsigned record\n",
                                   sdf_fname, lineno);
                        continue;
                  }
            } else {
                  sdf_report_negative_limits(target, scope, lineno, recovery.value,
                                             removal.value, &reported);
                  scaled_recovery = fmax(0.0, recovery.value) * scale;
                  scaled_removal = fmax(0.0, removal.value) * scale;
            }
            s_vpi_time values[2];
            s_vpi_delay delays;
            memset(values, 0, sizeof values);
            memset(&delays, 0, sizeof delays);
            delays.da = values;
            delays.no_of_delays = target == vpiRecrem ? 2 : 1;
            delays.time_type = vpiScaledRealTime;
            if (target == vpiRecrem) {
                  delays.time_type = vpiSimTime;
                  vpi_get_delays(check, &delays);
                  if (recovery.defined)
                        sdf_tchk_limit_time(scaled_recovery, scope, &values[0]);
                  if (removal.defined)
                        sdf_tchk_limit_time(scaled_removal, scope, &values[1]);
            } else {
                  values[0].type = vpiScaledRealTime;
                  values[0].real = target == vpiRecovery ? scaled_recovery : scaled_removal;
            }
            vpi_put_delays(check, &delays);
            if (sdf_flag_inform) {
                  if (check_type == vpiRecrem)
                        vpi_printf("SDF INFO: %s:%d: RECREM %s -> %s annotated\n",
                                   sdf_fname, lineno, reference.port.string_val, data.port.string_val);
                  else
                        vpi_printf("SDF INFO: %s:%d: %s %s -> %s limit %g\n",
                                   sdf_fname, lineno, name, reference.port.string_val,
                                   data.port.string_val,
                                   check_type == vpiRecovery ? scaled_recovery : scaled_removal);
            }
      }
      if (!matches)
            sdf_unmatched_two_event(name, reference, data, candidates,
                                    check_type != vpiRecrem, lineno);
}

static void sdf_recovery_removal_values(int check_type, struct sdf_tchk_port_s reference,
                                   struct sdf_tchk_port_s data,
                                   struct sdf_delay_s recovery,
                                   struct sdf_delay_s removal, int lineno)
{
      for (unsigned idx = 0; idx < sdf_cur_cells_cnt; ++idx) {
            sdf_cur_cell = sdf_cur_cells[idx];
            sdf_recovery_removal_values_one(check_type, reference, data, recovery, removal, lineno);
      }
}

static void sdf_recovery_removal_limits(int check_type, struct sdf_tchk_port_s reference,
                           struct sdf_tchk_port_s data,
                           struct sdf_delay_s limit, int lineno)
{
      struct sdf_delay_s omitted = {0, 0.0};
      assert(check_type == vpiRecovery || check_type == vpiRemoval);
      sdf_recovery_removal_values(check_type, reference, data,
                            check_type == vpiRecovery ? limit : omitted,
                            check_type == vpiRemoval ? limit : omitted, lineno);
}

void sdf_recrem_limits(struct sdf_tchk_port_s reference,
                          struct sdf_tchk_port_s data,
                          struct sdf_delay_s recovery,
                          struct sdf_delay_s removal, int lineno)
{
      sdf_recovery_removal_values(vpiRecrem, reference, data, recovery, removal, lineno);
}

static bool sdf_same_split_terminal(vpiHandle setup, vpiHandle hold, int role)
{
      vpiHandle lhs = vpi_handle(role, setup);
      vpiHandle rhs = vpi_handle(role, hold);
      if (!lhs || !rhs) return false;
      return vpi_handle(vpiExpr, lhs) == vpi_handle(vpiExpr, rhs) &&
             vpi_get(vpiEdge, lhs) == vpi_get(vpiEdge, rhs) &&
             vpi_handle(_vpiTchkCondition, lhs) == vpi_handle(_vpiTchkCondition, rhs) &&
             vpi_get(_vpiTchkConditionValue, lhs) == vpi_get(_vpiTchkConditionValue, rhs);
}

/* Only an installed signed pair replaces the ordinary cross-mapping. */
static bool sdf_signed_split_setuphold(struct sdf_tchk_port_s data,
                                      struct sdf_tchk_port_s reference,
                                      double setup, double hold)
{
      if (setup < -hold) return false;

      vpiHandle checks = vpi_iterate(vpiTchk, sdf_cur_cell);
      vpiHandle check, split_setup = 0, split_hold = 0;
      unsigned matches = 0;
      bool combined = false;
      while (checks && (check = vpi_scan(checks))) {
            int kind = vpi_get(vpiTchkType, check);
            if (kind != vpiSetup && kind != vpiHold && kind != vpiSetupHold)
                  continue;
            if (!sdf_tchk_terminal_matches(check, vpiTchkDataTerm, data) ||
                !sdf_tchk_terminal_matches(check, vpiTchkRefTerm, reference))
                  continue;
            ++matches;
            if (kind == vpiSetup) split_setup = check;
            if (kind == vpiHold) split_hold = check;
            if (kind == vpiSetupHold) combined = true;
      }
      if (combined) return false;
      if (!split_setup || !split_hold || matches != 2 ||
          !sdf_same_split_terminal(split_setup, split_hold, vpiTchkRefTerm) ||
          !sdf_same_split_terminal(split_setup, split_hold, vpiTchkDataTerm) ||
          vpi_handle(vpiTchkNotifier, split_setup) != vpi_handle(vpiTchkNotifier, split_hold) ||
          vpi_get(_vpiTchkLimitSupplied, split_setup) ||
          vpi_get(_vpiTchkLimitSupplied, split_hold))
            return false;
      s_vpi_time now = {.type = vpiSimTime};
      vpi_get_time(NULL, &now);
      if (now.high || now.low) return false;

      vpiHandle scope = vpi_handle(vpiScope, split_setup);
      double scale = sdf_delay_scale(scope);
      double scaled_setup = setup * scale;
      double cutoff = -hold * scale;
      if (scaled_setup < cutoff || !sdf_tchk_limit_valid(scaled_setup, scope) ||
          !sdf_tchk_limit_valid(cutoff, scope))
            return false;

      s_vpi_time values[2] = {{0}};
      s_vpi_delay delays = {.da = values, .no_of_delays = 2, .time_type = _vpiTchkSignedHold};
      sdf_tchk_limit_time(scaled_setup, scope, &values[0]);
      sdf_tchk_limit_time(cutoff, scope, &values[1]);
      vpi_put_delays(split_setup, &delays);
      vpi_put_delays(split_hold, &delays);
      return vpi_get(_vpiTchkSignedHold, split_setup) &&
             vpi_get(_vpiTchkSignedHold, split_hold);
}

/* OpenSTA can emit the negative HOLD before the corresponding SETUP.
 * Collect both values against the same native timing check in the same CELL.
 * Keep the regular cross-mapping for unsigned limits and standalone checks. */
struct sdf_combined_pair {
      vpiHandle check;
      unsigned setup_count, hold_count;
      double setup, hold;
      int negative_line;
      struct sdf_combined_pair* next;
};

static struct sdf_combined_pair* sdf_combined_pairs;

static void sdf_record_combined_pair(vpiHandle check, struct sdf_delay_s setup,
                                     struct sdf_delay_s hold, int lineno)
{
      struct sdf_combined_pair* pair = sdf_combined_pairs;
      while (pair && pair->check != check) pair = pair->next;
      if (!pair) {
            pair = calloc(1, sizeof *pair);
            pair->check = check;
            pair->next = sdf_combined_pairs;
            sdf_combined_pairs = pair;
      }
      if (setup.defined) {
            ++pair->setup_count;
            pair->setup = setup.value;
            if (setup.value < 0.0) pair->negative_line = lineno;
      }
      if (hold.defined) {
            ++pair->hold_count;
            pair->hold = hold.value;
            if (hold.value < 0.0) pair->negative_line = lineno;
      }
}

static void sdf_forget_combined_pair(vpiHandle check)
{
      struct sdf_combined_pair** link = &sdf_combined_pairs;
      while (*link && (*link)->check != check) link = &(*link)->next;
      if (*link) {
            struct sdf_combined_pair* pair = *link;
            *link = pair->next;
            free(pair);
      }
}

static void sdf_clear_combined_pairs(void)
{
      while (sdf_combined_pairs) {
            struct sdf_combined_pair* pair = sdf_combined_pairs;
            sdf_combined_pairs = pair->next;
            free(pair);
      }
}

static PLI_UINT64 sdf_time_ticks(const s_vpi_time* time)
{
      return ((PLI_UINT64)time->high << 32) | time->low;
}

/* IEEE 1364-2005 15.3.3 requires setup + hold above the simulation precision
 * when one limit is negative. A sum of zero ticks or less leaves no delayed
 * reference and data signals that satisfy the window (15.5.1), and the signed
 * window refuses such limits. */
static bool sdf_negative_sum(const s_vpi_time values[2], bool negative_setup)
{
      const unsigned negative_slot = negative_setup ? 0 : 1;
      return sdf_time_ticks(&values[!negative_slot]) <= sdf_time_ticks(&values[negative_slot]);
}

static void sdf_report_nonpositive_setuphold(vpiHandle scope, int lineno)
{
      vpi_printf("SDF ERROR: %s:%d: nonpositive SETUPHOLD window in %s; "
                 "negative HOLD must be zero.\n", sdf_fname, lineno,
                 vpi_get_str(vpiFullName, scope));
}

/* IEEE 1364-2005 15.5.1 resolves limits without a delayed-signal solution by
 * changing the negative limit to 0, with a warning. That only widens the
 * window; the other limit is evaluated unchanged. */
static bool sdf_resolve_negative_sum(const struct sdf_combined_pair* pair,
                                     vpiHandle scope, const char* kind,
                                     const s_vpi_time limits[2], bool negative_setup)
{
      s_vpi_time values[2] = {limits[0], limits[1]};
      const unsigned negative_slot = negative_setup ? 0 : 1;
      values[negative_slot].high = values[negative_slot].low = 0;
      s_vpi_delay delays = {.da = values, .no_of_delays = 2, .time_type = vpiSimTime};
      vpi_put_delays(pair->check, &delays);
      s_vpi_time applied[2] = {{0}};
      s_vpi_delay readback = {.da = applied, .no_of_delays = 2, .time_type = vpiSimTime};
      vpi_get_delays(pair->check, &readback);
      if (vpi_get(_vpiTchkSignedSetup, pair->check) == 1 ||
          vpi_get(_vpiTchkSignedHold, pair->check) == 1 ||
          sdf_time_ticks(&applied[0]) != sdf_time_ticks(&values[0]) ||
          sdf_time_ticks(&applied[1]) != sdf_time_ticks(&values[1]))
            return false;
      bool recrem = vpi_get(vpiTchkType, pair->check) == vpiRecrem;
      if (!recrem && !negative_setup) {
            sdf_report_nonpositive_setuphold(scope, pair->negative_line);
            return true;
      }
      const char* first = recrem ? "RECOVERY" : "SETUP";
      const char* second = recrem ? "REMOVAL" : "HOLD";
      vpi_printf("SDF WARNING: %s:%d: signed %s in %s (%s %g, %s %g) does not sum above "
                 "the time precision, so no delayed-signal solution exists; %s evaluated as 0 "
                 "(IEEE 1364-2005 15.5.1)\n",
                 sdf_fname, pair->negative_line, kind, vpi_get_str(vpiFullName, scope),
                 first, pair->setup, second, pair->hold,
                 negative_setup ? first : second);
      return true;
}

/* Apply a complete SETUPHOLD or revise an active signed window. Separate
 * initial signed records still use the cell's order-independent pairing. */
static bool sdf_put_setuphold_pair(vpiHandle check, vpiHandle scope,
                                  struct sdf_delay_s setup, struct sdf_delay_s hold,
                                  int lineno)
{
      s_vpi_time values[2] = {{0}};
      bool negative_setup = vpi_get(_vpiTchkSignedSetup, check) == 1;
      bool negative_hold = vpi_get(_vpiTchkSignedHold, check) == 1;
      s_vpi_delay delays = {.da = values, .no_of_delays = 2,
          .time_type = negative_setup ? _vpiTchkSignedSetup :
                       negative_hold ? _vpiTchkSignedHold : vpiSimTime};
      vpi_get_delays(check, &delays);
      double scale = sdf_delay_scale(scope);
      if (setup.defined) {
            sdf_tchk_limit_time(fabs(setup.value) * scale, scope, &values[0]);
            negative_setup = setup.value < 0 && sdf_time_ticks(&values[0]);
      }
      if (hold.defined) {
            sdf_tchk_limit_time(fabs(hold.value) * scale, scope, &values[1]);
            negative_hold = hold.value < 0 && sdf_time_ticks(&values[1]);
      }
      if (negative_setup && negative_hold) {
            vpi_printf("SDF ERROR: %s:%d: cannot annotate two negative SETUPHOLD limits in %s\n",
                       sdf_fname, lineno, vpi_get_str(vpiFullName, scope));
            return false;
      }
      if ((negative_setup || negative_hold) && sdf_negative_sum(values, negative_setup)) {
            const unsigned slot = negative_setup ? 0 : 1;
            if (negative_hold) {
                  sdf_report_nonpositive_setuphold(scope, lineno);
            } else {
                  vpi_printf("SDF WARNING: %s:%d: nonpositive SETUPHOLD window in %s; "
                             "negative SETUP evaluated as 0 (IEEE 1364-2005 15.5.1)\n",
                             sdf_fname, lineno, vpi_get_str(vpiFullName, scope));
            }
            values[slot].high = values[slot].low = 0;
            negative_setup = negative_hold = false;
      }
      const PLI_UINT64 before = sdf_time_ticks(&values[0]);
      const PLI_UINT64 after = sdf_time_ticks(&values[1]);
      if (!before && !after)
            vpi_printf("SDF WARNING: %s:%d: both SETUPHOLD limits in %s are zero; "
                       "these limits cannot trigger a violation.\n",
                       sdf_fname, lineno, vpi_get_str(vpiFullName, scope));
      else if ((negative_setup && after - before == 1) ||
               (negative_hold && before - after == 1))
            vpi_printf("SDF WARNING: %s:%d: SETUPHOLD window in %s contains "
                       "no simulation tick; these limits cannot trigger a violation.\n",
                       sdf_fname, lineno, vpi_get_str(vpiFullName, scope));
      delays.time_type = negative_setup ? _vpiTchkSignedSetup :
                         negative_hold ? _vpiTchkSignedHold : vpiSimTime;
      vpi_put_delays(check, &delays);
      vpi_get_delays(check, &delays);
      if (sdf_time_ticks(&values[0]) != before || sdf_time_ticks(&values[1]) != after ||
          (vpi_get(_vpiTchkSignedSetup, check) == 1) != negative_setup ||
          (vpi_get(_vpiTchkSignedHold, check) == 1) != negative_hold) {
            vpi_printf("SDF ERROR: %s:%d: SETUPHOLD limit update did not take effect in %s.\n",
                       sdf_fname, lineno, vpi_get_str(vpiFullName, scope));
            return false;
      }
      return true;
}

void sdf_finish_cell(void)
{
      for (struct sdf_combined_pair* pair = sdf_combined_pairs; pair; pair = pair->next) {
            if (!pair->negative_line) continue;
            vpiHandle scope = vpi_handle(vpiScope, pair->check);
            double scale = sdf_delay_scale(scope);
            double setup = fabs(pair->setup) * scale;
            double hold = fabs(pair->hold) * scale;
            bool negative_setup = pair->setup < 0.0;
            const char* kind = vpi_get(vpiTchkType, pair->check) == vpiRecrem
                              ? "RECREM" : "SETUPHOLD";
            if (pair->setup_count == 1 && pair->hold_count == 1 &&
                negative_setup != (pair->hold < 0.0) &&
                sdf_tchk_limit_valid(setup, scope) && sdf_tchk_limit_valid(hold, scope)) {
                  int signed_type = negative_setup ? _vpiTchkSignedSetup : _vpiTchkSignedHold;
                  s_vpi_time values[2] = {{0}};
                  s_vpi_delay delays = {.da = values, .no_of_delays = 2,
                                        .time_type = signed_type};
                  sdf_tchk_limit_time(setup, scope, &values[0]);
                  sdf_tchk_limit_time(hold, scope, &values[1]);
                  if (sdf_negative_sum(values, negative_setup)) {
                        if (sdf_resolve_negative_sum(pair, scope, kind, values, negative_setup))
                              continue;
                  } else {
                        vpi_put_delays(pair->check, &delays);
                        if (vpi_get(signed_type, pair->check) == 1) {
                              if (sdf_flag_inform)
                                    vpi_printf("SDF INFO: %s:%d: signed combined %s annotated in %s\n",
                                               sdf_fname, pair->negative_line, kind,
                                               vpi_get_str(vpiFullName, scope));
                              continue;
                        }
                  }
            }
            vpi_printf("SDF ERROR: %s:%d: cannot annotate incomplete, ambiguous or invalid signed %s in %s\n",
                       sdf_fname, pair->negative_line, kind, vpi_get_str(vpiFullName, scope));
      }
      sdf_clear_combined_pairs();
}

/* SDF lists data before reference for SETUP, HOLD and SETUPHOLD.
 * Standard cross-mapping updates standalone checks and the corresponding
 * combined limit slots. An omitted slot retains the existing object value. */
/* A negative HOLD with a SETUP larger than its magnitude needs a signed
 * window, which can only start at time zero. An unconditioned combined
 * SETUPHOLD that receives one later keeps its previous limit pair rather
 * than a clamped approximation of the record. A pair without a solution
 * (SETUP not larger than the HOLD magnitude) evaluates the negative HOLD
 * as zero, as at time zero. */
static bool sdf_late_signed_hold_retained(vpiHandle check, vpiHandle scope,
                                          struct sdf_delay_s setup,
                                          struct sdf_delay_s hold)
{
      if (!hold.defined || hold.value >= 0.0 || (setup.defined && setup.value < 0.0))
            return false;
      vpiHandle ref_term = vpi_handle(vpiTchkRefTerm, check);
      vpiHandle data_term = vpi_handle(vpiTchkDataTerm, check);
      if (!ref_term || !data_term || vpi_handle(vpiCondition, ref_term) ||
          vpi_handle(vpiCondition, data_term))
            return false;
      double scale = sdf_delay_scale(scope);
      double setup_limit;
      if (setup.defined) {
            setup_limit = setup.value * scale;
      } else {
            s_vpi_time values[2];
            s_vpi_delay delays;
            memset(values, 0, sizeof values);
            memset(&delays, 0, sizeof delays);
            delays.da = values;
            delays.no_of_delays = 2;
            delays.time_type = vpiScaledRealTime;
            vpi_get_delays(check, &delays);
            setup_limit = values[0].real;
      }
      return setup_limit > -hold.value * scale;
}

static void sdf_setup_hold_values_one(int check_type, struct sdf_tchk_port_s data,
                                  struct sdf_tchk_port_s reference,
                                  struct sdf_delay_s setup,
                                  struct sdf_delay_s hold, int lineno)
{
      const char* name = check_type == vpiSetup ? "SETUP" :
                         check_type == vpiHold ? "HOLD" : "SETUPHOLD";
      assert(check_type == vpiSetup || check_type == vpiHold ||
             check_type == vpiSetupHold);
      if (!data.port.string_val || !reference.port.string_val ||
          data.condition.kind == SDF_TCHK_COND_UNSUPPORTED ||
          reference.condition.kind == SDF_TCHK_COND_UNSUPPORTED) {
            vpi_printf("SDF WARNING: %s:%d: conditional or hierarchical %s event not supported.\n",
                       sdf_fname, lineno, name);
            return;
      }
      if (!sdf_cur_cell || !sdf_cur_cell_type_matches ||
          (!setup.defined && !hold.defined)) return;
      if ((setup.defined && !isfinite(setup.value)) ||
          (hold.defined && !isfinite(hold.value))) {
            vpi_printf("SDF ERROR: %s:%d: invalid %s limit\n",
                       sdf_fname, lineno, name);
            return;
      }
      bool signed_hold = check_type == vpiSetupHold && setup.defined &&
                         hold.defined && hold.value < 0.0;
      if (signed_hold && sdf_signed_split_setuphold(data, reference, setup.value, hold.value)) {
            if (sdf_flag_inform)
                  vpi_printf("SDF INFO: %s:%d: signed SETUPHOLD %s -> %s annotated\n",
                             sdf_fname, lineno, data.port.string_val, reference.port.string_val);
            return;
      }
      vpiHandle checks = vpi_iterate(vpiTchk, sdf_cur_cell);
      vpiHandle check;
      unsigned matches = 0, candidates = 0;
      bool rejected = false, deferred_signed_hold = false;
      struct sdf_negative_reports reported = {0};
      bool can_pair = sdf_can_pair();
      while (checks && (check = vpi_scan(checks))) {
            int target = vpi_get(vpiTchkType, check);
            if (target != vpiSetupHold && target != vpiSetup && target != vpiHold)
                  continue;
            if (check_type != vpiSetupHold && target != check_type &&
                target != vpiSetupHold) continue;
            if ((target == vpiSetup && !setup.defined) ||
                (target == vpiHold && !hold.defined)) continue;
            candidates += 1;
            if (!sdf_tchk_terminal_matches(check, vpiTchkDataTerm, data) ||
                !sdf_tchk_terminal_matches(check, vpiTchkRefTerm, reference))
                  continue;
            matches += 1;
            vpiHandle scope = vpi_handle(vpiScope, check);
            double scale = sdf_delay_scale(scope);
            double scaled_setup = fabs(setup.value) * scale;
            double scaled_hold = fabs(hold.value) * scale;
            // Validate the record before any write, including both supplied
            // values when the record also addresses a standalone peer.
            if ((setup.defined && !sdf_tchk_limit_valid(scaled_setup, scope)) ||
                (hold.defined && !sdf_tchk_limit_valid(scaled_hold, scope))) {
                  vpi_printf("SDF ERROR: %s:%d: unrepresentable %s limit\n",
                             sdf_fname, lineno, name);
                  rejected = true;
                  continue;
            }
            bool negative = (setup.defined && setup.value < 0.0) ||
                            (hold.defined && hold.value < 0.0);
            if (target == vpiSetupHold && can_pair &&
                ((negative && setup.defined && hold.defined) ||
                 vpi_get(_vpiTchkSignedSetup, check) == 1 ||
                 vpi_get(_vpiTchkSignedHold, check) == 1)) {
                  if (sdf_put_setuphold_pair(check, scope, setup, hold, lineno)) {
                        sdf_forget_combined_pair(check);
                        if (sdf_flag_inform)
                              vpi_printf("SDF INFO: %s:%d: SETUPHOLD %s -> %s annotated\n",
                                         sdf_fname, lineno, data.port.string_val,
                                         reference.port.string_val);
                  }
                  deferred_signed_hold = true;
                  continue;
            }
            if (target == vpiSetupHold && (can_pair || !negative)) {
                  if (can_pair) sdf_record_combined_pair(check, setup, hold, lineno);
                  if (negative) {
                        deferred_signed_hold = true;
                        continue;
                  }
                  if (vpi_get(_vpiTchkSignedSetup, check) == 1 ||
                      vpi_get(_vpiTchkSignedHold, check) == 1) {
                        vpi_printf("SDF ERROR: %s:%d: cannot update a signed combined check with an unsigned record\n",
                                   sdf_fname, lineno);
                        continue;
                  }
            } else {
                  if (target == vpiSetupHold &&
                      sdf_late_signed_hold_retained(check, scope, setup, hold)) {
                        vpi_printf("SDF ERROR: %s:%d: negative HOLD limit on combined "
                                   "SETUPHOLD in %s can only be annotated at time zero; "
                                   "keeping its previous limits.\n",
                                   sdf_fname, lineno, vpi_get_str(vpiFullName, scope));
                        continue;
                  }
                  sdf_report_negative_limits(target, scope, lineno, setup.value,
                                             hold.value, &reported);
                  scaled_setup = fmax(0.0, setup.value) * scale;
                  scaled_hold = fmax(0.0, hold.value) * scale;
            }
            s_vpi_time values[2];
            s_vpi_delay delays;
            memset(values, 0, sizeof values);
            memset(&delays, 0, sizeof delays);
            delays.da = values;
            delays.no_of_delays = target == vpiSetupHold ? 2 : 1;
            delays.time_type = vpiScaledRealTime;
            if (target == vpiSetupHold) {
                  delays.time_type = vpiSimTime;
                  vpi_get_delays(check, &delays);
                  if (setup.defined)
                        sdf_tchk_limit_time(scaled_setup, scope, &values[0]);
                  if (hold.defined)
                        sdf_tchk_limit_time(scaled_hold, scope, &values[1]);
                  if (setup.defined && hold.defined &&
                      !sdf_time_ticks(&values[0]) && !sdf_time_ticks(&values[1]))
                        vpi_printf("SDF WARNING: %s:%d: both SETUPHOLD limits in %s are zero; "
                                   "these limits cannot trigger a violation.\n",
                                   sdf_fname, lineno, vpi_get_str(vpiFullName, scope));
            } else {
                  values[0].type = vpiScaledRealTime;
                  values[0].real = target == vpiSetup ? scaled_setup : scaled_hold;
            }
            vpi_put_delays(check, &delays);
            if (sdf_flag_inform) {
                  if (check_type == vpiSetupHold)
                        vpi_printf("SDF INFO: %s:%d: SETUPHOLD %s -> %s annotated\n",
                                   sdf_fname, lineno, data.port.string_val, reference.port.string_val);
                  else
                        vpi_printf("SDF INFO: %s:%d: %s %s -> %s limit %g\n",
                                   sdf_fname, lineno, name, data.port.string_val,
                                   reference.port.string_val,
                                   check_type == vpiSetup ? scaled_setup : scaled_hold);
            }
      }
      if (!matches)
            sdf_unmatched_two_event(name, data, reference, candidates,
                                    check_type != vpiSetupHold, lineno);
      else if (signed_hold && !deferred_signed_hold && !rejected &&
               !reported.standalone[1] && !reported.combined[1])
            // Setup-only cross-mapping did not consume the signed hold limit.
            vpi_printf("SDF ERROR: %s:%d: unable to apply signed SETUPHOLD %s -> %s in %s; applying supported limits\n",
                       sdf_fname, lineno, data.port.string_val, reference.port.string_val,
                       vpi_get_str(vpiFullName, sdf_cur_cell));
}

static void sdf_setup_hold_values(int check_type, struct sdf_tchk_port_s data,
                                   struct sdf_tchk_port_s reference,
                                   struct sdf_delay_s setup,
                                   struct sdf_delay_s hold, int lineno)
{
      for (unsigned idx = 0; idx < sdf_cur_cells_cnt; ++idx) {
            sdf_cur_cell = sdf_cur_cells[idx];
            sdf_setup_hold_values_one(check_type, data, reference, setup, hold, lineno);
      }
}

static void sdf_setup_hold_limits(int check_type, struct sdf_tchk_port_s data,
                           struct sdf_tchk_port_s reference,
                           struct sdf_delay_s limit, int lineno)
{
      struct sdf_delay_s omitted = {0, 0.0};
      assert(check_type == vpiSetup || check_type == vpiHold);
      sdf_setup_hold_values(check_type, data, reference,
                            check_type == vpiSetup ? limit : omitted,
                            check_type == vpiHold ? limit : omitted, lineno);
}

void sdf_setuphold_limits(struct sdf_tchk_port_s data,
                          struct sdf_tchk_port_s reference,
                          struct sdf_delay_s setup,
                          struct sdf_delay_s hold, int lineno)
{
      sdf_setup_hold_values(vpiSetupHold, data, reference, setup, hold, lineno);
}

/* SETUP/HOLD SDF records list data before reference. RECOVERY/REMOVAL
 * records list the asynchronous reference before the clock/data event. */
void sdf_two_event_limits(int check_type, struct sdf_tchk_port_s first,
                          struct sdf_tchk_port_s second,
                          struct sdf_delay_s limit, int lineno)
{
      if (check_type == vpiRecovery || check_type == vpiRemoval)
            sdf_recovery_removal_limits(check_type, first, second, limit, lineno);
      else
            sdf_setup_hold_limits(check_type, first, second, limit, lineno);
}

static PLI_INT32 sys_sdf_annotate_calltf(ICARUS_VPI_CONST PLI_BYTE8*name)
{
	/* IEEE 1497: a file with no (TIMESCALE ...) entry defaults to 1ns. Reset
	   here so a second $sdf_annotate cannot inherit the previous file's
	   timescale. */
      sdf_timescale = 1.0e-9;
      sdf_cur_cell_type_matches = 0;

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
      // An unterminated CELL may leave staged records after a parser error.
      sdf_clear_combined_pairs();
      sdf_report_unsupplied_checks(sdf_scope);
      sdf_cond_cache_clear();
      sdf_scope_index_clear();
	/* The cell list is only used while a file is processed. Free
	   it, since the module (and so the pointer) is gone at exit. */
      free(sdf_cur_cells);
      sdf_cur_cells = NULL;
      sdf_cur_cells_cnt = 0;
      sdf_cur_cells_max = 0;
      sdf_callh = 0;

      fclose(sdf_fd);
      sdf_fname = NULL;
      free(fname);
      return 0;
}

/*
 * vvp -tchk-notifier-off=<file>: each line of <file> names a hierarchical
 * instance and, optionally, a data terminal ('#' starts a comment):
 *
 *     tb.dut._2138_ D
 *
 * At the start of simulation the $setup and $hold checks declared in that
 * instance (only those whose data terminal is the named one, when a terminal
 * is given) keep running and reporting, but their violations leave the
 * declared notifier unchanged. $recovery, $removal, $width and $period checks
 * and every check of an unlisted instance are untouched. A gate-level flow
 * uses this for the data pin of the first flop of a synchronizer that samples
 * an asynchronous input. Each line must select at least one check; the outcome
 * is always printed.
 */
static char*tchk_notifier_off_file = 0;

static PLI_INT32 tchk_notifier_off_cb(p_cb_data cb)
{
      (void)cb;
      FILE*fd = fopen(tchk_notifier_off_file, "r");
      if (fd == 0) {
	    vpi_printf("TCHK ERROR: cannot open notifier-off list %s\n",
	               tchk_notifier_off_file);
	    return 0;
      }
      char line[4096];
      unsigned listed = 0, applied = 0, checks = 0;
      while (fgets(line, sizeof line, fd)) {
	    char*hash = strchr(line, '#');
	    if (hash) *hash = 0;
	    char*name = line;
	    while (*name && isspace((unsigned char)*name)) name += 1;
	    char*end = name + strlen(name);
	    while (end > name && isspace((unsigned char)end[-1])) end -= 1;
	    *end = 0;
	    if (!*name) continue;
	    listed += 1;
	    char*pin = name;
	    while (*pin && !isspace((unsigned char)*pin)) pin += 1;
	    if (*pin) {
		  *pin++ = 0;
		  while (*pin && isspace((unsigned char)*pin)) pin += 1;
	    }
	    vpiHandle scope = vpi_handle_by_name(name, 0);
	    unsigned here = 0;
	    if (scope && vpi_get(vpiType, scope) == vpiModule) {
		  vpiHandle iter = vpi_iterate(vpiTchk, scope);
		  vpiHandle check;
		  while (iter && (check = vpi_scan(iter))) {
			int type = vpi_get(vpiTchkType, check);
			if (type != vpiSetup && type != vpiHold) continue;
			if (*pin) {
			      vpiHandle term = vpi_handle(vpiTchkDataTerm, check);
			      vpiHandle expr = term ? vpi_handle(vpiExpr, term) : 0;
			      if (!expr || strcmp(pin, vpi_get_str(vpiName, expr)) != 0)
				    continue;
			}
			s_vpi_value off;
			off.format = vpiScalarVal;
			off.value.scalar = vpi0;
			vpi_put_value(check, &off, 0, vpiNoDelay);
			here += 1;
		  }
	    }
	    if (here) {
		  applied += 1;
		  checks += here;
	    } else {
		  vpi_printf("TCHK ERROR: %s: %s%s%s selects no $setup/$hold check\n",
		             tchk_notifier_off_file, name, *pin ? " " : "", pin);
	    }
      }
      fclose(fd);
      vpi_printf("TCHK INFO: notifier off for %u $setup/$hold check(s) in %u of %u "
                 "listed instance(s) from %s\n", checks, applied, listed,
                 tchk_notifier_off_file);
      return 0;
}

void sys_sdf_register(void)
{
      s_vpi_systf_data tf_data;
      vpiHandle res;

      {
	    struct t_vpi_vlog_info vlog_info;
	    static const char key[] = "-tchk-notifier-off=";
	    vpi_get_vlog_info(&vlog_info);
	    for (int idx = 0 ; idx < vlog_info.argc ; idx += 1) {
		  if (strncmp(vlog_info.argv[idx], key, sizeof key - 1) == 0)
			tchk_notifier_off_file = vlog_info.argv[idx] + sizeof key - 1;
	    }
	    if (tchk_notifier_off_file) {
		  s_cb_data cb;
		  memset(&cb, 0, sizeof cb);
		  cb.reason = cbStartOfSimulation;
		  cb.cb_rtn = tchk_notifier_off_cb;
		  vpi_register_cb(&cb);
	    }
      }

      tf_data.type      = vpiSysTask;
      tf_data.tfname    = "$sdf_annotate";
      tf_data.calltf    = sys_sdf_annotate_calltf;
      tf_data.compiletf = sys_sdf_annotate_compiletf;
      tf_data.sizetf    = 0;
      tf_data.user_data = "$sdf_annotate";
      res = vpi_register_systf(&tf_data);
      vpip_make_systf_system_defined(res);
}
