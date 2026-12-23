/*
  rtcp.c - RTCP (rotation around tool center point) kinematics for 5-axis machines with
           two stacked rotary tables: a tilting A table carrying a B or a C table.

  Part of grblHAL driver for NXP LPC176x

  grblHAL is free software: you can redistribute it and/or modify
  it under the terms of the GNU General Public License as published by
  the Free Software Foundation, either version 3 of the License, or
  (at your option) any later version.

  grblHAL is distributed in the hope that it will be useful,
  but WITHOUT ANY WARRANTY; without even the implied warranty of
  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
  GNU General Public License for more details.

  You should have received a copy of the GNU General Public License
  along with grblHAL. If not, see <http://www.gnu.org/licenses/>.
*/

/*
  Enable by adding compiler symbols (NOT in my_machine.h, the core does not include that file):

    RTCP_ENABLE=1, KINEMATICS_API, N_AXIS=5, DEFAULT_PLANNER_BUFFER_BLOCKS=60

  Add AXIS4_LETTER='C' for a XYZAC machine, default is XYZAB.

  M851 switches RTCP on, M850 (or a reset, or homing) switches it off.

  When RTCP is on X, Y and Z are coordinates fixed to the upper table. These are equal to the machine
  coordinates when both rotary axes are at their zero angle ($646, $647), so the X, Y and Z offsets of
  G54 etc. are to be set with the rotary axes there.

    V   programmed position, incl. work and tool length offsets
    L   tool length offset
    Ca  a point on the A axis, Ct a point on the upper table axis when A is at its zero angle
    A,T rotary axes positions relative to their zero angles
    M   machine (motor) position

    M = Ra(A) * (Rt(T) * (V - L - Ct) + Ct - Ca) + Ca + L

  Positive angles turn the table counterclockwise as seen from the positive end of the linear axis
  (right hand rule), $645 is for machines, or CAM postprocessors, using the opposite direction.
*/

#include "driver.h"

#if RTCP_ENABLE

#if N_AXIS != 5 || !defined(KINEMATICS_API)
#error RTCP requires the compiler symbols N_AXIS=5 and KINEMATICS_API!
#endif

#include <math.h>
#include <string.h>

#include "grbl/hal.h"
#include "grbl/settings.h"
#include "grbl/nvs_buffer.h"
#include "grbl/planner.h"
#include "grbl/motion_control.h"
#include "grbl/protocol.h"
#include "grbl/state_machine.h"
#include "grbl/machine_limits.h"
#include "grbl/report.h"
#include "grbl/kinematics/interface.h"

#if AXIS3_LETTER != 'A' || !(AXIS4_LETTER == 'B' || AXIS4_LETTER == 'C')
#error RTCP requires a XYZAB or a XYZAC machine!
#endif

#if ENABLE_BACKLASH_COMPENSATION
#error RTCP cannot be combined with backlash compensation!
#endif

#define TILT  3 // index of A axis
#define TABLE 4 // index of B or C axis
#define TABLE_IS_C (AXIS4_LETTER == 'C')

#define MAX_LIMIT_SAMPLES 720
#define EPS_ANGLE         1e-5f

typedef struct {
    float tilt_y;       // A axis position
    float tilt_z;
    float table_x;      // B or C axis position with A = 0
    float table_yz;     // Z for B axis, Y for C axis
    float tilt_zero;    // machine position of A with the upper table level
    float table_zero;   // machine position of B or C with the table aligned with the linear axes
    float max_angle;    // max rotation per segment, degrees
    uint8_t reverse;    // bit 0: A, bit 1: B or C
} rtcp_settings_t;

typedef struct {
    bool on;            // RTCP was on when the line was started
    bool inverse_time;  // original feed mode
    bool feed_changed;
    uint_fast16_t n, i;
    float feed_scale;
    coord_data_t start, end, target;
} rtcp_line_t;

static volatile bool rtcp_on = false;
static coord_data_t tlo;
static rtcp_line_t line;
static rtcp_settings_t rtcp;
static nvs_address_t nvs_address;
static user_mcode_ptrs_t user_mcode;
static on_reset_ptr on_reset;
static on_wco_changed_ptr on_wco_changed;
static on_report_options_ptr on_report_options;
static on_realtime_report_ptr on_realtime_report;
static travel_limits_ptr check_travel_limits;
static apply_travel_limits_ptr apply_travel_limits;

static void sin_cos (float deg, bool reverse, float *s, float *c)
{
    deg = fmodf(deg, 360.0f);

    // Be exact for the common angles
    if(deg == 0.0f) {
        *s = 0.0f;
        *c = 1.0f;
    } else {
        *s = sinf(deg * RADDEG);
        *c = cosf(deg * RADDEG);
        if(reverse)
            *s = -*s;
    }
}

// Programmed position to machine position.
static coord_data_t *to_machine (coord_data_t *m, const coord_data_t *v)
{
    float s, c, x, y, z, u, w;

    x = v->x - tlo.x;
    y = v->y - tlo.y;
    z = v->z - tlo.z;

    sin_cos(v->values[TABLE] - rtcp.table_zero, !!(rtcp.reverse & 0b10), &s, &c);

    u = x - rtcp.table_x;
#if TABLE_IS_C
    w = y - rtcp.table_yz;
    x = u * c - w * s + rtcp.table_x;
    y = u * s + w * c + rtcp.table_yz;
#else
    w = z - rtcp.table_yz;
    x = u * c + w * s + rtcp.table_x;
    z = w * c - u * s + rtcp.table_yz;
#endif

    sin_cos(v->values[TILT] - rtcp.tilt_zero, !!(rtcp.reverse & 0b01), &s, &c);

    u = y - rtcp.tilt_y;
    w = z - rtcp.tilt_z;

    m->values[TILT] = v->values[TILT];
    m->values[TABLE] = v->values[TABLE];
    m->x = x + tlo.x;
    m->y = u * c - w * s + rtcp.tilt_y + tlo.y;
    m->z = u * s + w * c + rtcp.tilt_z + tlo.z;

    return m;
}

// Machine position to programmed position.
static coord_data_t *from_machine (coord_data_t *v, const coord_data_t *m)
{
    float s, c, x, y, z, u, w;

    x = m->x - tlo.x;
    u = m->y - tlo.y - rtcp.tilt_y;
    w = m->z - tlo.z - rtcp.tilt_z;

    sin_cos(m->values[TILT] - rtcp.tilt_zero, !!(rtcp.reverse & 0b01), &s, &c);

    y = u * c + w * s + rtcp.tilt_y;
    z = w * c - u * s + rtcp.tilt_z;

    sin_cos(m->values[TABLE] - rtcp.table_zero, !!(rtcp.reverse & 0b10), &s, &c);

    u = x - rtcp.table_x;
#if TABLE_IS_C
    w = y - rtcp.table_yz;
    x = u * c + w * s + rtcp.table_x;
    y = w * c - u * s + rtcp.table_yz;
#else
    w = z - rtcp.table_yz;
    x = u * c - w * s + rtcp.table_x;
    z = u * s + w * c + rtcp.table_yz;
#endif

    v->values[TILT] = m->values[TILT];
    v->values[TABLE] = m->values[TABLE];
    v->x = x + tlo.x;
    v->y = y + tlo.y;
    v->z = z + tlo.z;

    return v;
}

static void interpolate (coord_data_t *v, const coord_data_t *start, const coord_data_t *end, float t)
{
    uint_fast8_t idx = N_AXIS;

    do {
        idx--;
        v->values[idx] = start->values[idx] + (end->values[idx] - start->values[idx]) * t;
    } while(idx);
}

static uint_fast16_t get_segments (const coord_data_t *start, const coord_data_t *end)
{
    float angle = max(fabsf(end->values[TILT] - start->values[TILT]), fabsf(end->values[TABLE] - start->values[TABLE]));

    return angle < EPS_ANGLE ? 1 : (uint_fast16_t)min(ceilf(angle / rtcp.max_angle), 65000.0f);
}

// The linear axes follow curves when the table rotates and may leave the work envelope even if both
// ends of the move are inside it. Returns the last valid position in valid, as a fraction of the move.
static bool check_path (const coord_data_t *start, const coord_data_t *end, float *valid)
{
    coord_data_t v, m;
    uint_fast16_t i, n = min(get_segments(start, end), MAX_LIMIT_SAMPLES);

    for(i = 1; i <= n; i++) {
        interpolate(&v, start, end, (float)i / (float)n);
        if(!check_travel_limits(to_machine(&m, &v)->values, sys.soft_limits, true, &sys.work_envelope)) {
            if(valid)
                *valid = (float)(i - 1) / (float)n;
            return false;
        }
    }

    return true;
}

static coord_data_t *segment_line (coord_data_t *target, coord_data_t *position, plan_line_data_t *pl_data, bool init)
{
    if(init) {

        line.i = 0;
        line.n = 1;
        line.feed_changed = false;
        memcpy(&line.end, target, sizeof(coord_data_t));

        if((line.on = rtcp_on)) {

            from_machine(&line.start, position);
            line.n = get_segments(&line.start, &line.end);

            if(sys.soft_limits.mask) {
                pl_data->condition.target_validated = On;
                pl_data->condition.target_valid = check_path(&line.start, &line.end, NULL);
            }

            if(!pl_data->condition.rapid_motion && !pl_data->condition.units_per_rev && !pl_data->spindle.state.synchronized &&
                (line.end.values[TILT] != line.start.values[TILT] || line.end.values[TABLE] != line.start.values[TABLE])) {

                // Each segment is to take an equal part of the time of the complete move, the feed rate
                // is for the tool tip relative to the workpiece - or degrees/min if it does not move.
                float d0 = line.end.x - line.start.x, d1 = line.end.y - line.start.y, d2 = line.end.z - line.start.z;
                float distance = sqrtf(d0 * d0 + d1 * d1 + d2 * d2);

                line.feed_scale = (float)line.n;
                if(!pl_data->condition.inverse_time) {
                    if(distance < 0.001f) {
                        d0 = line.end.values[TILT] - line.start.values[TILT];
                        d1 = line.end.values[TABLE] - line.start.values[TABLE];
                        distance = sqrtf(d0 * d0 + d1 * d1);
                        if(gc_state.modal.units_imperial && settings.flags.revert_metric_conversion)
                            line.feed_scale *= INCH_PER_MM;
                    }
                    line.feed_scale /= distance;
                }

                line.feed_changed = true;
                line.inverse_time = pl_data->condition.inverse_time;
            }

            to_machine(&line.target, &line.end);
        } else
            memcpy(&line.target, target, sizeof(coord_data_t));

        return &line.target;
    }

    if(line.i == line.n) {
        if(line.feed_changed)
            pl_data->condition.inverse_time = line.inverse_time;
        return NULL;
    }

    line.i++;

    if(line.on) {

        if(line.i == line.n)
            to_machine(&line.target, &line.end);
        else {
            coord_data_t v;
            interpolate(&v, &line.start, &line.end, (float)line.i / (float)line.n);
            to_machine(&line.target, &v);
        }

        // NOTE: mc_line() restores the feed rate after each segment
        if(line.feed_changed) {
            pl_data->condition.inverse_time = On;
            pl_data->feed_rate *= line.feed_scale;
        }
    }

    return &line.target;
}

static coord_data_t *steps_to_position (coord_data_t *position, mpos_t *steps)
{
    coord_data_t m;
    uint_fast8_t idx = N_AXIS;

    do {
        idx--;
        m.values[idx] = steps->values[idx] / settings.axis[idx].steps_per_mm;
    } while(idx);

    if(rtcp_on)
        from_machine(position, &m);
    else
        memcpy(position, &m, sizeof(coord_data_t));

    return position;
}

// Only used when homing, RTCP is then off.
static coord_data_t *from_cartesian (coord_data_t *target, coord_data_t *position)
{
    memcpy(target, position, sizeof(coord_data_t));

    return target;
}

// NOTE: the core sets is_cartesian to false when target is a machine position.
static bool rtcp_check_travel_limits (float *target, axes_signals_t axes, bool is_cartesian, work_envelope_t *envelope)
{
    coord_data_t m;

    return check_travel_limits(is_cartesian && rtcp_on ? to_machine(&m, (coord_data_t *)target)->values : target, axes, true, envelope);
}

// Shortens jog moves to stay within the work envelope.
static void rtcp_apply_travel_limits (float *target, float *position, work_envelope_t *envelope)
{
    if(!rtcp_on)
        apply_travel_limits(target, position, envelope);

    else if(position && sys.soft_limits.mask) {

        float good = 0.0f, bad = 1.0f, t;
        coord_data_t v;

        if(!check_path((coord_data_t *)position, (coord_data_t *)target, &good)) {

            bad = min(1.0f, good + 1.0f / (float)min(get_segments((coord_data_t *)position, (coord_data_t *)target), MAX_LIMIT_SAMPLES));

            uint_fast8_t i = 16;
            do {
                t = (good + bad) * 0.5f;
                interpolate(&v, (coord_data_t *)position, (coord_data_t *)target, t);
                if(rtcp_check_travel_limits(v.values, sys.soft_limits, true, envelope))
                    good = t;
                else
                    bad = t;
            } while(--i);

            interpolate(&v, (coord_data_t *)position, (coord_data_t *)target, good);
            memcpy(target, &v, sizeof(coord_data_t));
        }
    }
}

FLASHMEM static void rtcp_enable (bool on)
{
    if(on)
        memcpy(&tlo, gc_state.modal.tool_length_offset, sizeof(coord_data_t));

    if(on != rtcp_on) {
        rtcp_on = on;
        sync_position();
        system_flag_wco_change();
        report_message(on ? "RTCP on" : "RTCP off", Message_Info);
    }
}

// Called when any offset has been changed, only the tool length offset is a part of the transform.
FLASHMEM static void rtcp_wco_changed (void)
{
    if(rtcp_on && memcmp(&tlo, gc_state.modal.tool_length_offset, sizeof(coord_data_t)) && protocol_buffer_synchronize()) {
        memcpy(&tlo, gc_state.modal.tool_length_offset, sizeof(coord_data_t));
        sync_position();
    }

    if(on_wco_changed)
        on_wco_changed();
}

FLASHMEM static user_mcode_type_t mcode_check (user_mcode_t mcode)
{
    return mcode == 850 || mcode == 851
                     ? UserMCode_Normal
                     : (user_mcode.check ? user_mcode.check(mcode) : UserMCode_Unsupported);
}

FLASHMEM static status_code_t mcode_validate (parser_block_t *gc_block)
{
    if(!(gc_block->user_mcode == 850 || gc_block->user_mcode == 851))
        return user_mcode.validate ? user_mcode.validate(gc_block) : Status_Unhandled;

    // The target of a move in the same block would be for the wrong coordinate system
    if(gc_block->words.x || gc_block->words.y || gc_block->words.z || gc_block->words.a ||
#if TABLE_IS_C
        gc_block->words.c
#else
        gc_block->words.b
#endif
    )
        return Status_GcodeAxisWordsExist;

    if(gc_block->user_mcode == 851) {

        if((sys.homed.mask & 0b111) != 0b111)
            return Status_HomingRequired;

        // Not configured, or the parking motion will not be correct
        if((rtcp.tilt_y == 0.0f && rtcp.tilt_z == 0.0f && rtcp.table_x == 0.0f && rtcp.table_yz == 0.0f) ||
             settings.parking.flags.enabled)
            return Status_SettingDisabled;
    }

    gc_block->user_mcode_sync = On;

    return Status_OK;
}

FLASHMEM static void mcode_execute (uint_fast16_t state, parser_block_t *gc_block)
{
    if(gc_block->user_mcode == 850 || gc_block->user_mcode == 851)
        rtcp_enable(gc_block->user_mcode == 851);
    else if(user_mcode.execute)
        user_mcode.execute(state, gc_block);
}

// May be called from an interrupt context. The core syncs the positions after a reset.
static void rtcp_reset (void)
{
    rtcp_on = false;

    if(on_reset)
        on_reset();
}

static void rtcp_realtime_report (stream_write_ptr stream_write, report_tracking_flags_t report)
{
    if(rtcp_on)
        stream_write("|RTCP:1");

    if(on_realtime_report)
        on_realtime_report(stream_write, report);
}

FLASHMEM static void rtcp_report_options (bool newopt)
{
    on_report_options(newopt);

    if(!newopt)
        report_plugin(TABLE_IS_C ? "RTCP AC" : "RTCP AB", "0.01");
}

// Homing API

FLASHMEM static uint_fast8_t get_axis_mask (uint_fast8_t idx)
{
    return bit(idx);
}

FLASHMEM static void set_target_pos (uint_fast8_t idx)
{
    sys.position[idx] = 0;
}

FLASHMEM static void set_machine_positions (axes_signals_t cycle)
{
    // As the core does without kinematics: no pulloff when axes are not homed with switches.
    limits_set_machine_positions(cycle, !(settings.homing.flags.manual && (cycle.mask & sys.homing.mask) == 0));
}

FLASHMEM static axes_signals_t homing_cycle_validate (axes_signals_t cycle)
{
    rtcp_enable(false);

    return cycle;
}

FLASHMEM static float homing_cycle_get_feedrate (axes_signals_t cycle, float feedrate, homing_mode_t mode)
{
    return feedrate;
}

// Settings

#if TABLE_IS_C
#define TABLE_NAME "C"
#define TABLE_POS2 "Y"
#else
#define TABLE_NAME "B"
#define TABLE_POS2 "Z"
#endif

PROGMEM static const setting_group_detail_t rtcp_groups[] = {
    { Group_Root, Group_Kinematics, "RTCP" }
};

PROGMEM static const setting_detail_t rtcp_setting_details[] = {
    { Setting_Kinematics0, Group_Kinematics, "A axis center Y", "mm", Format_Decimal, "-####0.000", "-2000", "2000", Setting_IsExtended, &rtcp.tilt_y },
    { Setting_Kinematics1, Group_Kinematics, "A axis center Z", "mm", Format_Decimal, "-####0.000", "-2000", "2000", Setting_IsExtended, &rtcp.tilt_z },
    { Setting_Kinematics2, Group_Kinematics, TABLE_NAME " axis center X", "mm", Format_Decimal, "-####0.000", "-2000", "2000", Setting_IsExtended, &rtcp.table_x },
    { Setting_Kinematics3, Group_Kinematics, TABLE_NAME " axis center " TABLE_POS2, "mm", Format_Decimal, "-####0.000", "-2000", "2000", Setting_IsExtended, &rtcp.table_yz },
    { Setting_Kinematics4, Group_Kinematics, "RTCP max rotation per segment", "deg", Format_Decimal, "#0.00", "0.1", "5", Setting_IsExtended, &rtcp.max_angle },
    { Setting_Kinematics5, Group_Kinematics, "RTCP reverse rotation", NULL, Format_Bitfield, "A axis," TABLE_NAME " axis", NULL, NULL, Setting_IsExtended, &rtcp.reverse },
    { Setting_Kinematics6, Group_Kinematics, "A axis zero angle", "deg", Format_Decimal, "-##0.000", "-360", "360", Setting_IsExtended, &rtcp.tilt_zero },
    { Setting_Kinematics7, Group_Kinematics, TABLE_NAME " axis zero angle", "deg", Format_Decimal, "-##0.000", "-360", "360", Setting_IsExtended, &rtcp.table_zero }
};

FLASHMEM static void rtcp_settings_save (void)
{
    // The position is not valid after changing the geometry
    if(rtcp_on)
        rtcp_enable(false);

    hal.nvs.memcpy_to_nvs(nvs_address, (uint8_t *)&rtcp, sizeof(rtcp_settings_t), true);
}

FLASHMEM static void rtcp_settings_restore (void)
{
    memset(&rtcp, 0, sizeof(rtcp_settings_t));
    rtcp.max_angle = 0.5f;

    rtcp_settings_save();
}

FLASHMEM static void rtcp_settings_load (void)
{
    if(hal.nvs.memcpy_from_nvs((uint8_t *)&rtcp, nvs_address, sizeof(rtcp_settings_t), true) != NVS_TransferResult_OK ||
         !(rtcp.max_angle >= 0.1f && rtcp.max_angle <= 5.0f))
        rtcp_settings_restore();
}

// To be called from driver_init()
FLASHMEM void rtcp_init (void)
{
    static setting_details_t setting_details = {
        .groups = rtcp_groups,
        .n_groups = sizeof(rtcp_groups) / sizeof(setting_group_detail_t),
        .settings = rtcp_setting_details,
        .n_settings = sizeof(rtcp_setting_details) / sizeof(setting_detail_t),
        .save = rtcp_settings_save,
        .load = rtcp_settings_load,
        .restore = rtcp_settings_restore
    };

    // The core requires these to be set, also when RTCP is not available.
    kinematics.transform_from_cartesian = from_cartesian;
    kinematics.transform_steps_to_cartesian = steps_to_position;
    kinematics.segment_line = segment_line;
    kinematics.limits_set_target_pos = set_target_pos;
    kinematics.limits_get_axis_mask = get_axis_mask;
    kinematics.limits_set_machine_positions = set_machine_positions;
    kinematics.homing_cycle_validate = homing_cycle_validate;
    kinematics.homing_cycle_get_feedrate = homing_cycle_get_feedrate;

    check_travel_limits = grbl.check_travel_limits;
    grbl.check_travel_limits = rtcp_check_travel_limits;

    if((nvs_address = nvs_alloc(sizeof(rtcp_settings_t)))) {

        settings_register(&setting_details);

        apply_travel_limits = grbl.apply_travel_limits;
        grbl.apply_travel_limits = rtcp_apply_travel_limits;

        on_reset = grbl.on_reset;
        grbl.on_reset = rtcp_reset;

        on_wco_changed = grbl.on_wco_changed;
        grbl.on_wco_changed = rtcp_wco_changed;

        on_realtime_report = grbl.on_realtime_report;
        grbl.on_realtime_report = rtcp_realtime_report;

        on_report_options = grbl.on_report_options;
        grbl.on_report_options = rtcp_report_options;

        memcpy(&user_mcode, &grbl.user_mcode, sizeof(user_mcode_ptrs_t));

        grbl.user_mcode.check = mcode_check;
        grbl.user_mcode.validate = mcode_validate;
        grbl.user_mcode.execute = mcode_execute;
    }
}

#endif // RTCP_ENABLE
