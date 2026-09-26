/*
 * $put(name, value, flag) and $putbit(name, index, value, flag) write
 * a net through VPI: flag 0 deposits (vpiNoDelay), 1 forces, 2 releases.
 * Used by interconnect_inout_vpi.v, which checks that a VPI write acts on
 * a connection through an inout port the same with -ginterconnect (which
 * may give the port a directed buffer) as without it.
 */
# include  <string.h>
# include  <vpi_user.h>

static int flag_of(int fl)
{
      switch (fl) {
	  case 1: return vpiForceFlag;
	  case 2: return vpiReleaseFlag;
	  default: return vpiNoDelay;
      }
}

static PLI_INT32 put_calltf(PLI_BYTE8*user)
{
      vpiHandle sys = vpi_handle(vpiSysTfCall, 0);
      vpiHandle argv = vpi_iterate(vpiArgument, sys);
      int bit_flag = user != 0;
      s_vpi_value val;
      char name[256], str[64];
      int index = 0, fl;
      vpiHandle arg, obj;

      arg = vpi_scan(argv);
      val.format = vpiStringVal;
      vpi_get_value(arg, &val);
      strncpy(name, val.value.str, sizeof name - 1);
      name[sizeof name - 1] = 0;

      if (bit_flag) {
	    arg = vpi_scan(argv);
	    val.format = vpiIntVal;
	    vpi_get_value(arg, &val);
	    index = val.value.integer;
      }

      arg = vpi_scan(argv);
      val.format = vpiStringVal;
      vpi_get_value(arg, &val);
      strncpy(str, val.value.str, sizeof str - 1);
      str[sizeof str - 1] = 0;

      arg = vpi_scan(argv);
      val.format = vpiIntVal;
      vpi_get_value(arg, &val);
      fl = val.value.integer;
      vpi_free_object(argv);

      obj = vpi_handle_by_name(name, 0);
      if (obj && bit_flag)
	    obj = vpi_handle_by_index(obj, index);
      if (obj == 0) {
	    vpi_printf("FAILED: no handle for %s\n", name);
	    return 0;
      }

      val.format = vpiBinStrVal;
      val.value.str = str;
      vpi_put_value(obj, &val, 0, flag_of(fl));
      return 0;
}

static void register_put(void)
{
      s_vpi_systf_data tf;
      memset(&tf, 0, sizeof tf);
      tf.type = vpiSysTask;
      tf.tfname = "$put";
      tf.calltf = put_calltf;
      tf.user_data = 0;
      vpi_register_systf(&tf);

      tf.tfname = "$putbit";
      tf.user_data = (PLI_BYTE8*)"bit";
      vpi_register_systf(&tf);
}

void (*vlog_startup_routines[])(void) = { register_put, 0 };
