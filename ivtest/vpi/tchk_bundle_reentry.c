/*
 * A cbTchkViolation callback that drives the checked clock net at once
 * (vpiNoDelay). The new value is delivered to the timing checks of that net
 * while the delivery that found the violation is still in progress.
 */
#include <vpi_user.h>

static vpiHandle clock_net;
static unsigned calls;

static unsigned long long now(void)
{
    s_vpi_time t = {0};
    t.type = vpiSimTime;
    vpi_get_time(NULL, &t);
    return ((unsigned long long)t.high << 32) | t.low;
}

static PLI_INT32 violation(p_cb_data cb)
{
    static const PLI_INT32 drive[] = {vpi0, vpi1, vpiX, vpi1, vpi0, vpi1};
    s_vpi_value value;
    (void)cb;
    calls += 1;
    if (calls > sizeof drive / sizeof drive[0] || (calls % 2) == 0) {
        vpi_printf("callback %u at %llu\n", calls, now());
        return 0;
    }
    value.format = vpiScalarVal;
    value.value.scalar = drive[calls - 1];
    vpi_printf("callback %u at %llu drives %d\n", calls, now(), (int)value.value.scalar);
    vpi_put_value(clock_net, &value, NULL, vpiNoDelay);
    return 0;
}

static PLI_INT32 calltf(PLI_BYTE8 *unused)
{
    s_cb_data cb = {0};
    vpiHandle call = vpi_handle(vpiSysTfCall, NULL);
    vpiHandle args = vpi_iterate(vpiArgument, call);
    (void)unused;
    clock_net = args ? vpi_scan(args) : NULL;
    if (args && clock_net) vpi_free_object(args);
    if (!clock_net) {
        vpi_printf("FAILED: $tchk_reentry needs the clock net\n");
        return 0;
    }
    cb.reason = cbTchkViolation;
    cb.cb_rtn = violation;
    vpi_register_cb(&cb);
    return 0;
}

static void register_all(void)
{
    s_vpi_systf_data tf = {0};
    tf.type = vpiSysTask;
    tf.tfname = "$tchk_reentry";
    tf.calltf = calltf;
    vpi_register_systf(&tf);
}

void (*vlog_startup_routines[])(void) = {register_all, 0};
