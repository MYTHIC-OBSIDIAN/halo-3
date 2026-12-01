// objectslibxbox/motor_programs.obj: from the records 0xdc038 0x110ca0 0x36d448 0x36d508 0x36d598
// @flags /TP /O2 /Oc
#include "tag_files/tag_types.h"
#include "objects/object_datum.h"
#include "objects/object_header.h"
#include "tag_files/tag_groups.h"
#include "units/motor_enums.h"
#include "units/motor_request.h"
#include "units/motor_program_state.h"
#include "motor/motor_programs.h"
#include "objects/mover_datum.h"
#include "motor/motor_programs.h"
#include "motor/action_system.h"
// @address 0x110ca0 ?motor_program_update@@YAXJ@Z
// @address 0x36d448 ?generic_motor_program_submit@@YA?AW4e_motor_result@@JPBVc_motor_request@@@Z
// @address 0x36d508 ?set_program@c_motor_program_state@@QAA_NJW4e_motor_program@@@Z

#include "motor/motor_program_definition.h"
#include "units/biped_definitions.h"


typedef bool (*object_handler)(long object_index);
#if !defined(_XBOX) || defined(__clang__)
#include "motor/motor_tasks_common.h"

struct s_biped_attach_request;
struct s_actions_equipment_pickup_request;
struct s_dead_flag_holder;
struct s_animation_control_data;
struct s_animation_state_change_settings;
struct real_matrix4x3;
struct real_orientation;
union real_point3d;
struct action_request;
template<long k_maximum_count> class c_static_flags;

e_motor_result generic_motor_program_submit(long object_index, const c_motor_request *request);

bool action_custom_animation_submit(long object_index, const action_request *request);
bool action_draw_submit(long object_index, const action_request *request);
void action_flurry_event(long object_index, e_action action, long event);
bool action_get_infected_submit(long object_index, const action_request *request);
bool action_hoist_submit(long object_index, const action_request *request);
bool action_infect_submit(long object_index, const action_request *request);
bool action_phase_submit(long object_index, const action_request *request);
bool action_posture_exit_submit(long object_index, const action_request *request);
bool action_posture_submit(long object_index, const action_request *request);
bool action_stop_custom_animation_submit(long object_index, const action_request *request);
bool action_stow_submit(long object_index, const action_request *request);
void action_surge_finished(long object_index, e_action action);
bool action_surge_submit(long object_index, const action_request *request);
bool action_vault_submit(long object_index, const action_request *request);
e_motor_result biped_accelerate_submit(long object_index, const c_motor_request *request);
bool biped_airborne_activate(long object_index);
e_motor_program biped_airborne_move(long object_index, c_motor_request *request);
extern "C" void biped_airborne_reset_falling_cooldown(long object_index);
bool biped_airborne_update(long object_index, s_animation_control_data *animation_control);
bool biped_bunker_activate(long object_index);
e_motor_program biped_bunker_move(long object_index, c_motor_request *request);
bool biped_bunker_update(long object_index, s_animation_control_data *animation_control);
bool biped_climb_activate(long object_index);
bool biped_climb_default_event(long object_index, c_motor_task *task, enum e_motor_event motor_event);
e_motor_program biped_climb_move(long object_index, c_motor_request *request);
extern "C" e_motor_result biped_climb_submit(long object_index, const c_motor_request *request);
bool biped_climb_update(long object_index);
struct s_dead_flag_holder *biped_dead_clear_dead_flag(long object_index);
e_motor_result biped_dead_force_airborne_submit(long object_index, const c_motor_request *request);
e_motor_result biped_dead_force_relaxation_state_submit(long object_index, const c_motor_request *request);
e_motor_result biped_dead_handle_simulation_warp(long object_index, const c_motor_request *request);
bool biped_dead_in_airborne_state(long object_index);
extern "C" int biped_dead_initialize_motor(long object_index);
void biped_dead_motor_program_early_mover_localize_callback(long object_index);
e_motor_program biped_dead_move(long object_index, c_motor_request *request);
short biped_dead_relaxation_state(long object_index);
e_motor_result biped_dead_resurrect_submit(long object_index, const c_motor_request *request);
bool biped_dead_resurrect_update(long object_index, c_motor_task *task);
extern "C" bool biped_dead_test_recent_death(long object_index);
bool biped_dead_update(long object_index, s_animation_control_data *animation_control);
bool biped_flying_activate(long object_index);
bool biped_flying_land_finished(long object_index, c_motor_task *task);
e_motor_result biped_flying_land_submit(long object_index, const c_motor_request *request);
e_motor_program biped_flying_move(long object_index, c_motor_request *request);
bool biped_flying_update(long object_index, s_animation_control_data *animation_control);
e_motor_result biped_force_airborne_submit(long object_index, const c_motor_request *request);
e_motor_result biped_force_heavy_submit(long object_index, const c_motor_request *request);
bool biped_ground_activate(long object_index);
e_motor_result biped_ground_dash_submit(long object_index, const c_motor_request *request);
bool biped_ground_default_event(long object_index, c_motor_task *task, enum e_motor_event motor_event);
bool biped_ground_default_finished(long object_index, c_motor_task *task);
bool biped_ground_jump_finished(long object_index, c_motor_task *task);
e_motor_result biped_ground_jump_submit(long object_index, const c_motor_request *request);
e_motor_result biped_ground_land_submit(long object_index, const c_motor_request *request);
e_motor_program biped_ground_move(long object_index, c_motor_request *request);
void biped_ground_plane_fix_transform_from_physics(long biped_index, real_matrix4x3 *transform);
void biped_ground_plane_fix_transform_to_physics(long object_index, real_matrix4x3 *matrix);
extern "C" int biped_ground_reset_jump(int object_index);
extern "C" void biped_ground_reset_motor_program(int index);
bool biped_ground_takeoff_interrupted(long object_index, c_motor_task *task);
e_motor_result biped_ground_takeoff_submit(long object_index, const c_motor_request *request);
bool biped_ground_takeoff_update(long object_index);
bool biped_ground_update(long object_index, s_animation_control_data *animation_control);
bool biped_leap_activate(long object_index);
e_motor_program biped_leap_move(long object_index, c_motor_request *request);
e_motor_result biped_leap_submit(long object_index, const c_motor_request *request);
bool biped_leap_update(long object_index, s_animation_control_data *animation_control);
bool biped_perch_activate(long object_index);
bool biped_perch_attach_finished(long object_index, c_motor_task *task);
long biped_perch_attach_submit(long object_index, const struct s_biped_attach_request *request);
bool biped_perch_default_finished(long object_index, c_motor_task *task);
bool biped_perch_detach_finished(long object_index, c_motor_task *task);
e_motor_result biped_perch_detach_submit(long object_index, const c_motor_request *request);
e_motor_program biped_perch_move(long object_index, c_motor_request *request);
e_motor_result biped_perch_submit(long object_index, const c_motor_request *request);
bool biped_perch_takeoff_finished(long object_index, c_motor_task *task);
e_motor_result biped_perch_takeoff_submit(long object_index, const c_motor_request *request);
extern "C" long biped_perch_try_exit(long object_index);
bool biped_perch_update(long object_index, s_animation_control_data *animation_control);
bool biped_posture_activate(long object_index);
void biped_posture_deactivate(long object_index);
bool biped_posture_update(long object_index, s_animation_control_data *animation_control);
e_motor_result biped_relaxation_pose_rebuild(long object_index, const c_motor_request *request);
e_motor_result biped_stun_submit(long object_index, const c_motor_request *request);
bool biped_vehicle_activate(long object_index);
bool biped_vehicle_board_interrupted(long object_index, c_motor_task *task);
e_motor_result biped_vehicle_board_submit(long object_index, const c_motor_request *request);
extern "C" bool biped_vehicle_ejection_end(long object_index, c_motor_task *task);
bool biped_vehicle_ejection_finished(long object_index, c_motor_task *task);
e_motor_result biped_vehicle_ejection_submit(long object_index, const c_motor_request *request);
e_motor_program biped_vehicle_move(long object_index, c_motor_request *request);
bool biped_vehicle_update(long object_index, s_animation_control_data *animation_control);
bool creature_flying_activate(long object_index);
e_motor_program creature_flying_move(long object_index, c_motor_request *request);
bool creature_flying_update(long object_index, s_animation_control_data *animation_control);
bool creature_ground_activate(long object_index);
bool creature_ground_default_finished(long object_index, c_motor_task *task);
bool creature_ground_in_airborne_state(long object_index);
e_motor_program creature_ground_move(long object_index, c_motor_request *request);
bool creature_ground_update(long object_index, s_animation_control_data *animation_control);
extern "C" long external_biped_posture_submit(long object_index, const c_motor_request *request);
e_motor_result get_infected_task_submit(long object_index, const c_motor_request *request);
bool giant_scarab_activate(long object_index);
bool giant_scarab_update(long object_index, s_animation_control_data *animation_control);
e_motor_result hoist_task_submit(long object_index, const c_motor_request *request);
bool hoist_task_update(long object_index, c_motor_task *task);
bool infect_task_interrupted(long object_index, c_motor_task *task);
e_motor_result infect_task_submit(long object_index, const c_motor_request *request);
bool infect_task_update(long object_index, c_motor_task *task);
void leap_anticipation_finished(long object_index, e_action action);
bool leap_anticipation_submit(long object_index, const action_request *request);
e_motor_result leap_anticipation_task_submit(long object_index, const c_motor_request *request);
bool leap_anticipation_update(long object_index, e_action action);
e_motor_result leap_recovery_task_submit(long object_index, const c_motor_request *request);
void leaping_biped_ground_plane_fix_transform_from_physics(long object_index, real_matrix4x3 *matrix);
void leaping_biped_ground_plane_fix_transform_to_physics(long object_index, real_matrix4x3 *matrix);
void leaping_preprocess_node_orientations(long object_index, const c_static_flags<255> *node_flags, long node_count, real_orientation *orientations);
void melee_ai_event(long object_index, e_action action, long event);
void melee_ai_finished(long object_index, e_action action);
e_motor_result melee_task_submit(long object_index, const c_motor_request *request);
extern "C" void player_reset_equipment_throw(long p0);
bool player_teleport(long p0, long p1, const union real_point3d *p2);
extern "C" bool player_try_to_use_equipment(long object_index, const action_request *request);
e_motor_result posture_animation_task_submit(long object_index, const c_motor_request *request);
bool posture_exit_finished(long object_index, c_motor_task *task);
bool posture_exit_interrupted(long object_index, c_motor_task *task);
e_motor_result posture_exit_submit(long object_index, const c_motor_request *request);
e_motor_result posture_ping_task_submit(long object_index, const c_motor_request *request);
e_motor_result probe_common_animation_task_submit(long object_index, const c_motor_request *request);
e_motor_result probe_ground_animation_task_submit(long object_index, const c_motor_request *request);
e_motor_result probe_ground_bunker_close_submit(long object_index, const c_motor_request *request);
e_motor_result probe_ground_bunker_open_submit(long object_index, const c_motor_request *request);
e_motor_result probe_perch_bunker_close_submit(long object_index, const c_motor_request *request);
e_motor_result probe_perch_bunker_open_submit(long object_index, const c_motor_request *request);
extern "C" bool scenery_animation_has_active_overlay(long scenery_index);
extern "C" int stand_submit(long object_index, const c_motor_request *request);
e_motor_result throw_grenade_submit(long object_index, const c_motor_request *request);
bool transient_posture_task_interrupted(long object_index, c_motor_task *task);
e_motor_result transient_posture_task_submit(long object_index, const c_motor_request *request);
bool transient_posture_task_update(long object_index, c_motor_task *task);
bool unit_action_ai_impulse_submit(long object_index, const action_request *request);
void unit_action_berserk_event(long object_index, e_action action, long event);
void unit_action_berserk_finished(long object_index, e_action action);
void unit_action_berserk_interrupt(long object_index, e_action action);
bool unit_action_berserk_submit(long object_index, const action_request *request);
extern "C" void unit_action_clear_target(long unit_index, long action);
bool unit_action_climb_attach_submit(long object_index, const action_request *request);
bool unit_action_climb_detach_submit(long object_index, const action_request *request);
bool unit_action_close_submit(long object_index, const action_request *request);
void unit_action_deploy_turret_finished(long object_index, e_action action);
bool unit_action_deploy_turret_submit(long object_index, const action_request *request);
bool unit_action_deploy_turret_update(long object_index, e_action action);
void unit_action_emit_ai_finished(long object_index, e_action action);
extern "C" bool unit_action_emit_ai_submit(long object_index, const action_request *request);
bool unit_action_emit_ai_update(long object_index, e_action action);
bool unit_action_equipment_drop_submit(long object_index, const action_request *request);
extern "C" int unit_action_equipment_pickup_submit(long unit_index, const struct s_actions_equipment_pickup_request *request);
extern "C" void unit_action_finish_infection_spew(long unit_index, long action, long flags);
bool unit_action_flurry_submit(long object_index, const action_request *request);
extern "C" void unit_action_infection_spew_finished(unsigned int object_index);
void unit_action_infection_spew_interrupt(long object_index, e_action action);
bool unit_action_infection_spew_submit(long object_index, const action_request *request);
bool unit_action_jump_submit(long object_index, const action_request *request);
void unit_action_kamikaze_event(long object_index, e_action action, long event);
bool unit_action_kamikaze_submit(long object_index, const action_request *request);
bool unit_action_land_submit(long object_index, const action_request *request);
bool unit_action_leap_recovery_submit(long object_index, const action_request *request);
bool unit_action_leap_submit(long object_index, const action_request *request);
bool unit_action_melee_ai_submit(long object_index, const action_request *request);
void unit_action_melee_player_interrupt(long object_index, e_action action);
bool unit_action_melee_player_submit(long object_index, const action_request *request);
bool unit_action_melee_player_update(long object_index, e_action action);
bool unit_action_morph_arrival_submit(long object_index, const action_request *request);
void unit_action_morph_finished(long object_index, e_action action);
bool unit_action_morph_submit(long object_index, const action_request *request);
bool unit_action_open_submit(long object_index, const action_request *request);
bool unit_action_perch_submit(long object_index, const action_request *request);
bool unit_action_ping_submit(long object_index, const action_request *request);
extern "C" void unit_action_reset_player_ticks(long handle);
extern "C" void unit_action_reset_target(long unit_index, long action);
bool unit_action_resurrect_submit(long object_index, const action_request *request);
bool unit_action_smash_submit(long object_index, const action_request *request);
bool unit_action_smash_update(long object_index, e_action action);
bool unit_action_takeoff_submit(long object_index, const action_request *request);
void unit_action_throw_grenade_interrupt(long object_index, e_action action);
bool unit_action_throw_grenade_submit(long object_index, const action_request *request);
bool unit_action_throw_grenade_update(long object_index, e_action action);
bool unit_action_vehicle_board_submit(long object_index, const action_request *request);
bool unit_action_vehicle_board_update(long object_index, e_action action);
void unit_action_vehicle_ejection_finished(long object_index, e_action action);
bool unit_action_vehicle_ejection_submit(long object_index, const action_request *request);
bool unit_action_vehicle_ejection_update(long object_index, e_action action);
bool unit_action_vehicle_entry_submit(long object_index, const action_request *request);
bool unit_action_vehicle_entry_update(long object_index, e_action action);
bool unit_action_vehicle_exit_and_detach_submit(long object_index, const action_request *request);
bool unit_action_vehicle_exit_submit(long object_index, const action_request *request);
bool unit_action_vehicle_exit_update(long object_index, e_action action);
bool unit_action_vehicle_flip_submit(long object_index, const action_request *request);
bool unit_action_wall_lean_open_submit(long object_index, const action_request *request);
bool unit_action_wall_lean_submit(long object_index, const action_request *request);
extern "C" bool unit_action_weapon_animation_submit(long object_index, long *source);
bool unit_action_weapon_drop_submit(long object_index, const action_request *request);
bool unit_action_weapon_pickup_submit(long object_index, const action_request *request);
extern "C" void unit_action_weapon_reaction_submit_helper(long index, long action);
void unit_action_weapon_reload_interrupt_helper(long object_index, e_action action);
bool unit_action_weapon_reload_submit_helper(long object_index, const action_request *request);
bool unit_action_weapon_reload_update_helper(long object_index, e_action action);
void unit_action_weapon_switch_finished(long object_index, e_action action);
void unit_action_weapon_switch_interrupt(long object_index, e_action action);
bool unit_action_weapon_switch_submit(long object_index, const action_request *request);
bool unit_action_weapon_trade_submit(long object_index, const action_request *request);
bool unit_custom_animation_activate(long object_index);
void unit_custom_animation_deactivate(long object_index);
e_motor_result unit_custom_animation_death_ping_submit(long object_index, const c_motor_request *request);
e_motor_program unit_custom_animation_move(long object_index, c_motor_request *request);
extern "C" bool unit_custom_animation_play_animation_finished(long object_index, c_motor_task *task);
bool unit_custom_animation_play_animation_interrupted(long object_index, c_motor_task *task);
e_motor_result unit_custom_animation_play_animation_submit(long object_index, const c_motor_request *request);
e_motor_result unit_custom_animation_stop_animation_submit(long object_index, const c_motor_request *request);
bool unit_custom_animation_update(long object_index, s_animation_control_data *animation_control);
e_motor_result unit_die_submit(long object_index, const c_motor_request *request);
bool unit_enter_finished(long object_index, c_motor_task *task);
e_motor_result unit_enter_submit(long object_index, const c_motor_request *request);
bool unit_exit_finished(long object_index, c_motor_task *task);
e_motor_result unit_exit_submit(long object_index, const c_motor_request *request);
bool unit_phase_activate(long object_index);
void unit_phase_deactivate(long object_index);
e_motor_program unit_phase_move(long object_index);
e_motor_result unit_phase_submit(long object_index, const c_motor_request *request);
bool unit_phase_update(long object_index, c_motor_task *task);
bool unit_phase_update(long object_index, s_animation_control_data *animation_control);
bool vehicle_animation_finished(long object_index, c_motor_task *task);
e_motor_result vehicle_animation_task_submit(long object_index, const c_motor_request *request);
bool vehicle_close_finished(long object_index, c_motor_task *task);
e_motor_result vehicle_close_submit(long object_index, const c_motor_request *request);
e_motor_result vehicle_flip_submit(long object_index, const c_motor_request *request);
bool vehicle_open_finished(long object_index, c_motor_task *task);
e_motor_result vehicle_open_submit(long object_index, const c_motor_request *request);
bool vehicle_program_activate(long object_index);
bool vehicle_program_default_finished(long object_index, c_motor_task *task);
bool vehicle_program_update(long object_index, s_animation_control_data *animation_control);
bool vehicle_surge_finished(long object_index, c_motor_task *task);
e_motor_result vehicle_surge_submit(long object_index, const c_motor_request *request);
bool vehicle_surge_update(long object_index, c_motor_task *task);
e_motor_result weapon_animation_submit(long object_index, const c_motor_request *request);
bool weapon_draw_event(long object_index, c_motor_task *task, enum e_motor_event motor_event);
e_motor_result weapon_draw_submit(long object_index, const c_motor_request *request);
e_motor_result weapon_stow_submit(long object_index, const c_motor_request *request);

namespace {
void motor_program_noop_object(long) {}
void motor_program_noop_handle_deleted(long, long) {}
bool motor_program_return_true(long) { return true; }
bool motor_program_state_change_true(long, s_animation_state_change_settings *) { return true; }
e_motor_program motor_program_move_none(long, c_motor_request *) { return _motor_program_none; }

e_motor_result motor_task_submit_pending(long, const c_motor_request *) { return _motor_result_pending; }
bool motor_task_return_true(long, c_motor_task *) { return true; }
bool motor_task_return_false(long, c_motor_task *) { return false; }
void motor_task_noop_interrupted(long, c_motor_task *) {}

bool action_submit_false(long, const action_request *) { return false; }
void action_noop(long, e_action) {}

void biped_ground_reset_motor_program_adapter(long object_index)
{
    biped_ground_reset_motor_program(static_cast<int>(object_index));
}

bool biped_dead_initialize_motor_adapter(long object_index)
{
    return biped_dead_initialize_motor(object_index) != 0;
}

void biped_dead_clear_dead_flag_adapter(long object_index)
{
    biped_dead_clear_dead_flag(object_index);
}

e_motor_program biped_perch_try_exit_adapter(long object_index, c_motor_request *)
{
    return static_cast<e_motor_program>(biped_perch_try_exit(object_index));
}

bool biped_climb_update_adapter(long object_index, s_animation_control_data *)
{
    return biped_climb_update(object_index);
}

template<void (*Fn)(long, real_matrix4x3 *)>
void preprocess_from_physics_adapter(long object_index, const c_static_flags<255> *node_flags, long, real_orientation *)
{
    Fn(object_index, reinterpret_cast<real_matrix4x3 *>(const_cast<c_static_flags<255> *>(node_flags)));
}

e_motor_program unit_phase_move_adapter(long object_index, c_motor_request *)
{
    return unit_phase_move(object_index);
}

e_motor_result stand_submit_adapter(long object_index, const c_motor_request *request)
{
    return static_cast<e_motor_result>(stand_submit(object_index, request));
}

e_motor_result external_biped_posture_submit_adapter(long object_index, const c_motor_request *request)
{
    return static_cast<e_motor_result>(external_biped_posture_submit(object_index, request));
}

e_motor_result biped_perch_attach_submit_adapter(long object_index, const c_motor_request *request)
{
    return static_cast<e_motor_result>(
        biped_perch_attach_submit(object_index, reinterpret_cast<const s_biped_attach_request *>(request)));
}

bool scenery_animation_has_active_overlay_adapter(long object_index, c_motor_task *)
{
    return scenery_animation_has_active_overlay(object_index);
}

bool biped_ground_takeoff_update_adapter(long object_index, c_motor_task *)
{
    return biped_ground_takeoff_update(object_index);
}

template<bool (*Fn)(long, c_motor_task *, e_motor_event)>
void task_event_adapter(long object_index, c_motor_task *task, long event)
{
    Fn(object_index, task, static_cast<e_motor_event>(event));
}

template<bool (*Fn)(long, c_motor_task *)>
void task_interrupted_adapter(long object_index, c_motor_task *task)
{
    Fn(object_index, task);
}

void biped_ground_reset_jump_adapter(long object_index, c_motor_task *)
{
    biped_ground_reset_jump(static_cast<int>(object_index));
}

bool unit_action_weapon_animation_submit_adapter(long object_index, const action_request *request)
{
    return unit_action_weapon_animation_submit(
        object_index, reinterpret_cast<long *>(const_cast<action_request *>(request)));
}

bool unit_action_equipment_pickup_submit_adapter(long object_index, const action_request *request)
{
    return unit_action_equipment_pickup_submit(
        object_index, reinterpret_cast<const s_actions_equipment_pickup_request *>(request)) != 0;
}

bool player_teleport_update_adapter(long object_index, e_action action)
{
    return player_teleport(object_index, action, 0);
}

void unit_action_finish_infection_spew_adapter(long object_index, e_action action, long event)
{
    unit_action_finish_infection_spew(object_index, static_cast<long>(action), event);
}

void unit_action_infection_spew_finished_adapter(long object_index, e_action)
{
    unit_action_infection_spew_finished(static_cast<unsigned int>(object_index));
}

void player_reset_equipment_throw_adapter(long object_index, e_action)
{
    player_reset_equipment_throw(object_index);
}

void unit_action_reset_player_ticks_adapter(long object_index, e_action)
{
    unit_action_reset_player_ticks(object_index);
}

template<void (*Fn)(long, long)>
void action_void_long_adapter(long object_index, e_action action)
{
    Fn(object_index, static_cast<long>(action));
}
} // namespace

// Task definitions:
static s_motor_task_definition g_motor_task_unit_die = { (e_motor_task)34, "unit_die", unit_die_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_weapon_animation = { (e_motor_task)27, "weapon_animation", weapon_animation_submit, 0, 0, 0, motor_task_return_true };
static s_motor_task_definition g_motor_task_grenade = { (e_motor_task)30, "grenade", throw_grenade_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_equipment = { (e_motor_task)31, "equipment", stand_submit_adapter, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_melee = { (e_motor_task)19, "melee", melee_task_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_stun = { (e_motor_task)2, "biped_stun", biped_stun_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_accelerate = { (e_motor_task)3, "biped_accelerate", biped_accelerate_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_unit_enter = { (e_motor_task)26, "unit_enter", unit_enter_submit, 0, 0, 0, unit_enter_finished };
static s_motor_task_definition g_motor_task_biped_force_airborne = { (e_motor_task)7, "biped_force_airborne", biped_force_airborne_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_force_heavy = { (e_motor_task)9, "biped_force_heavy", biped_force_heavy_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_weapon_draw = { (e_motor_task)29, "weapon_draw", weapon_draw_submit, 0, task_event_adapter<weapon_draw_event>, 0, 0 };
static s_motor_task_definition g_motor_task_weapon_stow = { (e_motor_task)28, "weapon_stow", weapon_stow_submit, 0, 0, 0, motor_task_return_true };
static s_motor_task_definition g_motor_task_biped_leap_anticipation = { (e_motor_task)41, "biped_leap_anticipation", leap_anticipation_task_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_leap_landing = { (e_motor_task)43, "biped_leap_landing", leap_recovery_task_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_vehicle_exit = { (e_motor_task)32, "biped_vehicle_exit", unit_exit_submit, 0, 0, 0, unit_exit_finished };
static s_motor_task_definition g_motor_task_posture_exit = { (e_motor_task)32, "posture_exit", posture_exit_submit, 0, 0, task_interrupted_adapter<posture_exit_interrupted>, posture_exit_finished };
static s_motor_task_definition g_motor_task_biped_posture_ping = { (e_motor_task)33, "biped_posture_ping", posture_ping_task_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_posture_animation = { (e_motor_task)35, "biped_posture_animation", posture_animation_task_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_animation = { (e_motor_task)35, "biped_animation", probe_common_animation_task_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_creature_default = { (e_motor_task)0, "creature_default", 0, 0, 0, 0, creature_ground_default_finished };
static s_motor_task_definition g_motor_task_unnamed = { (e_motor_task)0, 0, 0, 0, 0, motor_task_noop_interrupted, 0 };
static s_motor_task_definition g_motor_task_giant_fake_ping = { (e_motor_task)33, "giant_fake_ping", motor_task_submit_pending, motor_task_return_false, 0, 0, motor_task_return_true };
static s_motor_task_definition g_motor_task_creature_ground_infect = { (e_motor_task)22, "creature_ground_infect", infect_task_submit, infect_task_update, 0, task_interrupted_adapter<infect_task_interrupted>, motor_task_return_false };
static s_motor_task_definition g_motor_task_unit_custom_animation_default = { (e_motor_task)0, "unit_custom_animation_default", 0, 0, 0, 0, motor_task_return_true };
static s_motor_task_definition g_motor_task_unit_custom_animation_play_animation = { (e_motor_task)39, "unit_custom_animation_play_animation", unit_custom_animation_play_animation_submit, 0, 0, task_interrupted_adapter<unit_custom_animation_play_animation_interrupted>, unit_custom_animation_play_animation_finished };
static s_motor_task_definition g_motor_task_unit_custom_animation_stop_animation = { (e_motor_task)40, "unit_custom_animation_stop_animation", unit_custom_animation_stop_animation_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_unit_custom_animation_death_ping = { (e_motor_task)33, "unit_custom_animation_death_ping", unit_custom_animation_death_ping_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_vehicle_default = { (e_motor_task)0, "vehicle_default", 0, 0, 0, 0, vehicle_program_default_finished };
static s_motor_task_definition g_motor_task_vehicle_surge = { (e_motor_task)44, "vehicle_surge", vehicle_surge_submit, vehicle_surge_update, 0, 0, vehicle_surge_finished };
static s_motor_task_definition g_motor_task_unit_phase = { (e_motor_task)45, "unit_phase", unit_phase_submit, unit_phase_update, 0, 0, 0 };
static s_motor_task_definition g_motor_task_vehicle_open = { (e_motor_task)23, "vehicle_open", vehicle_open_submit, 0, 0, 0, vehicle_open_finished };
static s_motor_task_definition g_motor_task_vehicle_close = { (e_motor_task)24, "vehicle_close", vehicle_close_submit, 0, 0, 0, vehicle_close_finished };
static s_motor_task_definition g_motor_task_vehicle_flip = { (e_motor_task)25, "vehicle_flip", vehicle_flip_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_vehicle_animation = { (e_motor_task)35, "vehicle_animation", vehicle_animation_task_submit, 0, 0, 0, vehicle_animation_finished };
static s_motor_task_definition g_motor_task_external_biped_posture = { (e_motor_task)36, "external_biped_posture", external_biped_posture_submit_adapter, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_leap = { (e_motor_task)42, "biped_leap", biped_leap_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_climb_default = { (e_motor_task)0, "biped_climb_default", 0, 0, task_event_adapter<biped_climb_default_event>, 0, 0 };
static s_motor_task_definition g_motor_task_biped_climbing_ping = { (e_motor_task)33, "biped_climbing_ping", biped_climb_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_bunker_close = { (e_motor_task)18, "biped_bunker_close", probe_perch_bunker_close_submit, scenery_animation_has_active_overlay_adapter, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_bunker_open = { (e_motor_task)17, "biped_bunker_open", probe_perch_bunker_open_submit, scenery_animation_has_active_overlay_adapter, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_perch_attach = { (e_motor_task)15, "biped_perch_attach", biped_perch_attach_submit_adapter, 0, 0, 0, biped_perch_attach_finished };
static s_motor_task_definition g_motor_task_biped_perch = { (e_motor_task)13, "biped_perch", biped_perch_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_perch_default = { (e_motor_task)0, "biped_perch_default", 0, 0, 0, 0, biped_perch_default_finished };
static s_motor_task_definition g_motor_task_biped_perch_detach = { (e_motor_task)16, "biped_perch_detach", biped_perch_detach_submit, 0, 0, 0, biped_perch_detach_finished };
static s_motor_task_definition g_motor_task_biped_perch_takeoff = { (e_motor_task)12, "biped_perch_takeoff", biped_perch_takeoff_submit, 0, 0, 0, biped_perch_takeoff_finished };
static s_motor_task_definition g_motor_task_biped_flying_land = { (e_motor_task)14, "biped_flying_land", biped_flying_land_submit, 0, 0, 0, biped_flying_land_finished };
static s_motor_task_definition g_motor_task_biped_vehicle_board = { (e_motor_task)10, "biped_vehicle_board", biped_vehicle_board_submit, 0, 0, task_interrupted_adapter<biped_vehicle_board_interrupted>, biped_vehicle_board_interrupted };
static s_motor_task_definition g_motor_task_biped_vehicle_ejection = { (e_motor_task)11, "biped_vehicle_ejection", biped_vehicle_ejection_submit, 0, 0, 0, biped_vehicle_ejection_end };
static s_motor_task_definition g_motor_task_vehicle_grenade = { (e_motor_task)30, "vehicle_grenade", throw_grenade_submit, 0, 0, 0, biped_vehicle_ejection_finished };
static s_motor_task_definition g_motor_task_biped_relaxation_pose_rebuild = { (e_motor_task)5, "biped_relaxation_pose_rebuild", biped_relaxation_pose_rebuild, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_handle_simulation_warp = { (e_motor_task)6, "biped_handle_simulation_warp", biped_dead_handle_simulation_warp, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_dead_force_airborne = { (e_motor_task)7, "biped_dead_force_airborne", biped_dead_force_airborne_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_dead_force_relaxation_state = { (e_motor_task)8, "biped_dead_force_relaxation_state", biped_dead_force_relaxation_state_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_dead_resurrect = { (e_motor_task)20, "biped_dead_resurrect", biped_dead_resurrect_submit, 0, 0, 0, biped_dead_resurrect_update };
static s_motor_task_definition g_motor_task_biped_airborne_default = { (e_motor_task)0, "biped_airborne_default", 0, 0, 0, 0, motor_task_return_false };
static s_motor_task_definition g_motor_task_biped_airborne_dash = { (e_motor_task)4, "biped_airborne_dash", biped_ground_dash_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_ground_default = { (e_motor_task)0, "biped_ground_default", 0, 0, task_event_adapter<biped_ground_default_event>, 0, biped_ground_default_finished };
static s_motor_task_definition g_motor_task_biped_ground_jump = { (e_motor_task)1, "biped_ground_jump", biped_ground_jump_submit, 0, 0, biped_ground_reset_jump_adapter, biped_ground_jump_finished };
static s_motor_task_definition g_motor_task_biped_ground_dash = { (e_motor_task)4, "biped_ground_dash", biped_ground_dash_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_ground_land = { (e_motor_task)14, "biped_ground_land", biped_ground_land_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_ground_takeoff_submit = { (e_motor_task)12, "biped_ground_takeoff_submit", biped_ground_takeoff_submit, biped_ground_takeoff_update_adapter, 0, task_interrupted_adapter<biped_ground_takeoff_interrupted>, biped_perch_takeoff_finished };
static s_motor_task_definition g_motor_task_biped_bunker_close_submit = { (e_motor_task)18, "biped_bunker_close_submit", probe_ground_bunker_close_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_bunker_open_73c540 = { (e_motor_task)17, "biped_bunker_open", probe_ground_bunker_open_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_ground_animation = { (e_motor_task)35, "biped_ground_animation", probe_ground_animation_task_submit, 0, 0, 0, 0 };
static s_motor_task_definition g_motor_task_biped_ground_transient_posture = { (e_motor_task)37, "biped_ground_transient_posture", transient_posture_task_submit, transient_posture_task_update, 0, task_interrupted_adapter<transient_posture_task_interrupted>, transient_posture_task_interrupted };
static s_motor_task_definition g_motor_task_biped_ground_hoist = { (e_motor_task)38, "biped_ground_hoist", hoist_task_submit, hoist_task_update, 0, task_interrupted_adapter<transient_posture_task_interrupted>, transient_posture_task_interrupted };
static s_motor_task_definition g_motor_task_biped_ground_get_infected = { (e_motor_task)21, "biped_ground_get_infected", get_infected_task_submit, 0, 0, task_interrupted_adapter<transient_posture_task_interrupted>, motor_task_return_false };

// Task pointer arrays:
static s_motor_task_definition *g_motor_program_ground_tasks[29] = {
    &g_motor_task_unit_die, &g_motor_task_biped_ground_default, &g_motor_task_biped_ground_jump, &g_motor_task_weapon_animation, &g_motor_task_grenade, &g_motor_task_equipment, &g_motor_task_melee, &g_ping_task, &g_motor_task_biped_leap, &g_motor_task_external_biped_posture, &g_motor_task_biped_ground_animation, &g_motor_task_biped_stun, &g_motor_task_biped_accelerate, &g_motor_task_biped_ground_dash, &g_motor_task_biped_ground_land, &g_motor_task_unit_enter, &g_motor_task_biped_ground_takeoff_submit, &g_motor_task_biped_perch_attach, &g_motor_task_biped_bunker_open_73c540, &g_motor_task_biped_bunker_close_submit, &g_motor_task_biped_ground_transient_posture, &g_motor_task_biped_ground_hoist, &g_motor_task_biped_force_airborne, &g_motor_task_biped_force_heavy, &g_motor_task_weapon_draw, &g_motor_task_weapon_stow, &g_motor_task_biped_ground_get_infected, &g_motor_task_biped_leap_anticipation, &g_motor_task_biped_leap_landing
};
static s_motor_task_definition *g_motor_program_airborne_tasks[12] = {
    &g_motor_task_biped_airborne_default, &g_motor_task_weapon_animation, &g_motor_task_melee, &g_motor_task_grenade, &g_motor_task_equipment, &g_motor_task_unit_enter, &g_ping_task, &g_motor_task_biped_stun, &g_motor_task_biped_accelerate, &g_motor_task_biped_airborne_dash, &g_motor_task_biped_perch, &g_motor_task_unit_die
};
static s_motor_task_definition *g_motor_program_dead_tasks[6] = {
    &g_motor_task_biped_accelerate, &g_motor_task_biped_relaxation_pose_rebuild, &g_motor_task_biped_dead_force_airborne, &g_motor_task_biped_dead_force_relaxation_state, &g_motor_task_biped_dead_resurrect, &g_motor_task_biped_handle_simulation_warp
};
static s_motor_task_definition *g_motor_program_biped_vehicle_tasks[10] = {
    &g_motor_task_weapon_animation, &g_motor_task_vehicle_grenade, &g_motor_task_equipment, &g_motor_task_melee, &g_motor_task_biped_vehicle_exit, &g_ping_task, &g_motor_task_biped_stun, &g_motor_task_unit_die, &g_motor_task_biped_vehicle_board, &g_motor_task_biped_vehicle_ejection
};
static s_motor_task_definition *g_motor_program_flying_tasks[12] = {
    &g_motor_task_weapon_animation, &g_motor_task_melee, &g_ping_task, &g_motor_task_biped_stun, &g_motor_task_biped_accelerate, &g_motor_task_unit_die, &g_motor_task_biped_perch, &g_motor_task_biped_flying_land, &g_motor_task_external_biped_posture, &g_motor_task_unit_enter, &g_motor_task_grenade, &g_motor_task_equipment
};
static s_motor_task_definition *g_motor_program_perch_tasks[10] = {
    &g_motor_task_biped_perch_default, &g_ping_task, &g_motor_task_biped_perch_detach, &g_motor_task_biped_stun, &g_motor_task_biped_perch_takeoff, &g_motor_task_posture_exit, &g_motor_task_grenade, &g_motor_task_equipment, &g_motor_task_unit_die, &g_motor_task_biped_force_airborne
};
static s_motor_task_definition *g_motor_program_bunker_tasks[9] = {
    &g_motor_task_biped_posture_ping, &g_motor_task_posture_exit, &g_motor_task_biped_bunker_close, &g_motor_task_biped_bunker_open, &g_motor_task_biped_posture_animation, &g_motor_task_grenade, &g_motor_task_equipment, &g_motor_task_biped_force_airborne, &g_motor_task_unit_die
};
static s_motor_task_definition *g_motor_program_climb_tasks[12] = {
    &g_motor_task_biped_climb_default, &g_motor_task_biped_climbing_ping, &g_motor_task_biped_accelerate, &g_motor_task_biped_force_airborne, &g_motor_task_unit_die, &g_motor_task_biped_leap, &g_motor_task_biped_animation, &g_motor_task_grenade, &g_motor_task_equipment, &g_motor_task_external_biped_posture, &g_motor_task_biped_leap_anticipation, &g_motor_task_biped_leap_landing
};
static s_motor_task_definition *g_motor_program_leap_tasks[3] = {
    &g_ping_task, &g_motor_task_unit_die, &g_motor_task_biped_leap_landing
};
static s_motor_task_definition *g_motor_program_posture_tasks[8] = {
    &g_motor_task_posture_exit, &g_motor_task_biped_force_airborne, &g_motor_task_unit_die, &g_motor_task_biped_posture_ping, &g_motor_task_biped_posture_animation, &g_motor_task_external_biped_posture, &g_motor_task_weapon_draw, &g_motor_task_weapon_stow
};
static s_motor_task_definition *g_motor_program_vehicle_tasks[12] = {
    &g_motor_task_vehicle_default, &g_motor_task_weapon_animation, &g_motor_task_vehicle_open, &g_motor_task_vehicle_close, &g_motor_task_vehicle_flip, &g_ping_task, &g_motor_task_unit_enter, &g_motor_task_biped_vehicle_exit, &g_motor_task_melee, &g_motor_task_vehicle_surge, &g_motor_task_unit_phase, &g_motor_task_vehicle_animation
};
static s_motor_task_definition *g_motor_program_custom_animation_tasks[5] = {
    &g_motor_task_unit_die, &g_motor_task_unit_custom_animation_death_ping, &g_motor_task_unit_custom_animation_default, &g_motor_task_unit_custom_animation_play_animation, &g_motor_task_unit_custom_animation_stop_animation
};
static s_motor_task_definition *g_motor_program_creature_ground_tasks[2] = {
    &g_motor_task_creature_default, &g_motor_task_creature_ground_infect
};
static s_motor_task_definition *g_motor_program_creature_flying_tasks[1] = {
    &g_motor_task_creature_default
};
static s_motor_task_definition *g_motor_program_effect_scenery_tasks[2] = {
    &g_motor_task_unnamed, &g_motor_task_giant_fake_ping
};

// Program definitions:
static c_motor_program_definition g_motor_program_ground = {
    biped_ground_activate, biped_ground_reset_motor_program_adapter, 0, generic_motor_program_submit, biped_ground_update, biped_ground_move,
    0, 0, 0, 0, 0,
    0, 0, 0, motor_program_state_change_true, motor_program_noop_object,
    g_motor_program_ground_tasks, 29
};
static c_motor_program_definition g_motor_program_airborne = {
    biped_airborne_activate, biped_airborne_reset_falling_cooldown, 0, generic_motor_program_submit, biped_airborne_update, biped_airborne_move,
    0, motor_program_return_true, 0, 0, 0,
    0, 0, 0, 0, motor_program_noop_object,
    g_motor_program_airborne_tasks, 12
};
static c_motor_program_definition g_motor_program_dead = {
    biped_dead_initialize_motor_adapter, biped_dead_motor_program_early_mover_localize_callback, biped_dead_clear_dead_flag_adapter, generic_motor_program_submit, biped_dead_update, biped_dead_move,
    0, biped_dead_in_airborne_state, biped_dead_relaxation_state, reinterpret_cast<void (*)(long, real_matrix4x3 *)>(biped_dead_test_recent_death), 0,
    0, 0, 0, 0, 0,
    g_motor_program_dead_tasks, 6
};
static c_motor_program_definition g_motor_program_biped_vehicle = {
    biped_vehicle_activate, 0, 0, generic_motor_program_submit, biped_vehicle_update, biped_vehicle_move,
    0, 0, 0, 0, 0,
    0, 0, 0, 0, 0,
    g_motor_program_biped_vehicle_tasks, 10
};
static c_motor_program_definition g_motor_program_flying = {
    biped_flying_activate, 0, 0, generic_motor_program_submit, biped_flying_update, biped_flying_move,
    0, motor_program_return_true, 0, 0, 0,
    0, 0, 0, 0, 0,
    g_motor_program_flying_tasks, 12
};
static c_motor_program_definition g_motor_program_perch = {
    biped_perch_activate, 0, 0, generic_motor_program_submit, biped_perch_update, biped_perch_try_exit_adapter,
    0, 0, 0, 0, 0,
    0, 0, 0, 0, 0,
    g_motor_program_perch_tasks, 10
};
static c_motor_program_definition g_motor_program_bunker = {
    biped_bunker_activate, 0, 0, generic_motor_program_submit, biped_bunker_update, biped_perch_move,
    0, 0, 0, 0, 0,
    0, 0, 0, 0, 0,
    g_motor_program_bunker_tasks, 9
};
static c_motor_program_definition g_motor_program_climb = {
    biped_climb_activate, 0, 0, generic_motor_program_submit, biped_climb_update_adapter, biped_climb_move,
    0, 0, 0, 0, biped_ground_plane_fix_transform_to_physics,
    preprocess_from_physics_adapter<biped_ground_plane_fix_transform_from_physics>, 0, 0, 0, 0,
    g_motor_program_climb_tasks, 12
};
static c_motor_program_definition g_motor_program_leap = {
    biped_leap_activate, 0, 0, generic_motor_program_submit, biped_leap_update, biped_leap_move,
    0, motor_program_return_true, 0, 0, leaping_biped_ground_plane_fix_transform_to_physics,
    preprocess_from_physics_adapter<leaping_biped_ground_plane_fix_transform_from_physics>, reinterpret_cast<void (*)(long, real_matrix4x3 *)>(leaping_preprocess_node_orientations), 0, 0, motor_program_noop_object,
    g_motor_program_leap_tasks, 3
};
static c_motor_program_definition g_motor_program_posture = {
    biped_posture_activate, biped_posture_deactivate, 0, generic_motor_program_submit, biped_posture_update, biped_bunker_move,
    0, 0, 0, 0, 0,
    0, 0, 0, 0, 0,
    g_motor_program_posture_tasks, 8
};
static c_motor_program_definition g_motor_program_vehicle = {
    vehicle_program_activate, 0, 0, generic_motor_program_submit, vehicle_program_update, motor_program_move_none,
    motor_program_noop_handle_deleted, 0, 0, 0, 0,
    0, 0, 0, 0, 0,
    g_motor_program_vehicle_tasks, 12
};
static c_motor_program_definition g_motor_program_custom_animation = {
    unit_custom_animation_activate, unit_custom_animation_deactivate, 0, generic_motor_program_submit, unit_custom_animation_update, unit_custom_animation_move,
    0, 0, 0, 0, 0,
    0, 0, 0, 0, 0,
    g_motor_program_custom_animation_tasks, 5
};
static c_motor_program_definition g_motor_program_phase = {
    unit_phase_activate, unit_phase_deactivate, 0, generic_motor_program_submit, unit_phase_update, unit_phase_move_adapter,
    0, 0, 0, 0, 0,
    0, 0, 0, 0, 0,
    0, 0
};
static c_motor_program_definition g_motor_program_creature_ground = {
    creature_ground_activate, 0, motor_program_noop_object, generic_motor_program_submit, creature_ground_update, creature_ground_move,
    0, creature_ground_in_airborne_state, 0, 0, 0,
    0, 0, 0, 0, 0,
    g_motor_program_creature_ground_tasks, 2
};
static c_motor_program_definition g_motor_program_creature_flying = {
    creature_flying_activate, 0, motor_program_noop_object, generic_motor_program_submit, creature_flying_update, creature_flying_move,
    0, motor_program_return_true, 0, 0, 0,
    0, 0, 0, 0, 0,
    g_motor_program_creature_flying_tasks, 1
};
static c_motor_program_definition g_motor_program_effect_scenery = {
    giant_scarab_activate, 0, 0, generic_motor_program_submit, giant_scarab_update, motor_program_move_none,
    0, 0, 0, 0, 0,
    0, 0, 0, 0, 0,
    g_motor_program_effect_scenery_tasks, 2
};

// g_program_definition:
c_motor_program_definition *g_program_definition[] = {
    &g_motor_program_ground,
    &g_motor_program_airborne,
    &g_motor_program_dead,
    &g_motor_program_biped_vehicle,
    &g_motor_program_flying,
    &g_motor_program_perch,
    &g_motor_program_bunker,
    &g_motor_program_climb,
    &g_motor_program_leap,
    &g_motor_program_posture,
    &g_motor_program_vehicle,
    &g_motor_program_custom_animation,
    &g_motor_program_phase,
    &g_motor_program_creature_ground,
    &g_motor_program_creature_flying,
    &g_motor_program_effect_scenery
};

// Action definitions:
static s_action_definition g_action_definition_00 = { unit_action_weapon_pickup_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_01 = { unit_action_weapon_trade_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_02 = { unit_action_weapon_drop_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_03 = { action_stow_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_04 = { action_draw_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_05 = { unit_action_kamikaze_submit, 0, unit_action_kamikaze_event, 0, 0 };
static s_action_definition g_action_definition_06 = { unit_action_weapon_switch_submit, 0, 0, unit_action_weapon_switch_finished, unit_action_weapon_switch_interrupt };
static s_action_definition g_action_definition_07 = { unit_action_throw_grenade_submit, unit_action_throw_grenade_update, 0, 0, unit_action_throw_grenade_interrupt };
static s_action_definition g_action_definition_08 = { player_try_to_use_equipment, player_teleport_update_adapter, 0, 0, player_reset_equipment_throw_adapter };
static s_action_definition g_action_definition_09 = { unit_action_weapon_reload_submit_helper, unit_action_weapon_reload_update_helper, 0, 0, unit_action_weapon_reload_interrupt_helper };
static s_action_definition g_action_definition_10 = { unit_action_weapon_animation_submit_adapter, 0, 0, action_void_long_adapter<unit_action_weapon_reaction_submit_helper>, 0 };
static s_action_definition g_action_definition_11 = { unit_action_ping_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_12 = { action_custom_animation_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_13 = { action_stop_custom_animation_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_14 = { action_get_infected_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_15 = { unit_action_morph_submit, 0, 0, unit_action_morph_finished, unit_action_reset_player_ticks_adapter };
static s_action_definition g_action_definition_16 = { unit_action_resurrect_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_17 = { unit_action_morph_arrival_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_18 = { action_infect_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_19 = { action_posture_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_20 = { action_posture_exit_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_21 = { unit_action_vehicle_exit_submit, unit_action_vehicle_exit_update, 0, 0, 0 };
static s_action_definition g_action_definition_22 = { unit_action_vehicle_exit_and_detach_submit, unit_action_vehicle_exit_update, 0, action_noop, 0 };
static s_action_definition g_action_definition_23 = { unit_action_vehicle_ejection_submit, unit_action_vehicle_ejection_update, 0, unit_action_vehicle_ejection_finished, action_noop };
static s_action_definition g_action_definition_24 = { unit_action_vehicle_board_submit, unit_action_vehicle_board_update, 0, action_noop, 0 };
static s_action_definition g_action_definition_25 = { unit_action_vehicle_entry_submit, unit_action_vehicle_entry_update, 0, 0, 0 };
static s_action_definition g_action_definition_26 = { unit_action_open_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_27 = { unit_action_close_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_28 = { unit_action_vehicle_exit_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_29 = { unit_action_vehicle_flip_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_30 = { unit_action_climb_attach_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_31 = { unit_action_climb_detach_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_32 = { unit_action_wall_lean_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_33 = { unit_action_wall_lean_open_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_34 = { unit_action_takeoff_submit, 0, 0, action_noop, 0 };
static s_action_definition g_action_definition_35 = { unit_action_perch_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_36 = { action_submit_false, 0, 0, 0, 0 };
static s_action_definition g_action_definition_37 = { unit_action_land_submit, 0, 0, action_noop, 0 };
static s_action_definition g_action_definition_38 = { unit_action_jump_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_39 = { leap_anticipation_submit, leap_anticipation_update, 0, leap_anticipation_finished, 0 };
static s_action_definition g_action_definition_40 = { unit_action_leap_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_41 = { unit_action_leap_recovery_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_42 = { unit_action_emit_ai_submit, unit_action_emit_ai_update, 0, unit_action_emit_ai_finished, 0 };
static s_action_definition g_action_definition_43 = { unit_action_berserk_submit, 0, unit_action_berserk_event, unit_action_berserk_finished, unit_action_berserk_interrupt };
static s_action_definition g_action_definition_44 = { unit_action_flurry_submit, 0, action_flurry_event, 0, 0 };
static s_action_definition g_action_definition_45 = { unit_action_deploy_turret_submit, unit_action_deploy_turret_update, 0, unit_action_deploy_turret_finished, 0 };
static s_action_definition g_action_definition_46 = { unit_action_smash_submit, unit_action_smash_update, 0, 0, 0 };
static s_action_definition g_action_definition_47 = { action_vault_submit, 0, 0, action_void_long_adapter<unit_action_clear_target>, action_void_long_adapter<unit_action_reset_target> };
static s_action_definition g_action_definition_48 = { action_hoist_submit, 0, 0, action_void_long_adapter<unit_action_clear_target>, action_void_long_adapter<unit_action_reset_target> };
static s_action_definition g_action_definition_49 = { unit_action_ai_impulse_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_50 = { unit_action_melee_ai_submit, 0, melee_ai_event, melee_ai_finished, 0 };
static s_action_definition g_action_definition_51 = { action_surge_submit, 0, 0, action_surge_finished, 0 };
static s_action_definition g_action_definition_52 = { action_phase_submit, 0, 0, action_noop, 0 };
static s_action_definition g_action_definition_53 = { unit_action_infection_spew_submit, 0, unit_action_finish_infection_spew_adapter, unit_action_infection_spew_finished_adapter, unit_action_infection_spew_interrupt };
static s_action_definition g_action_definition_54 = { unit_action_equipment_pickup_submit_adapter, 0, 0, 0, 0 };
static s_action_definition g_action_definition_55 = { unit_action_equipment_drop_submit, 0, 0, 0, 0 };
static s_action_definition g_action_definition_56 = { unit_action_melee_player_submit, unit_action_melee_player_update, 0, 0, unit_action_melee_player_interrupt };

extern "C" s_action_definition *g_action_definitions[k_action_count] = {
    &g_action_definition_11,
    &g_action_definition_12,
    &g_action_definition_13,
    &g_action_definition_14,
    &g_action_definition_15,
    &g_action_definition_16,
    &g_action_definition_11,
    &g_action_definition_11,
    &g_action_definition_15,
    &g_action_definition_17,
    &g_action_definition_18,
    &g_action_definition_19,
    &g_action_definition_20,
    &g_action_definition_21,
    &g_action_definition_22,
    &g_action_definition_23,
    &g_action_definition_24,
    &g_action_definition_25,
    &g_action_definition_26,
    &g_action_definition_27,
    &g_action_definition_28,
    &g_action_definition_29,
    &g_action_definition_30,
    &g_action_definition_31,
    &g_action_definition_32,
    &g_action_definition_33,
    0,
    &g_action_definition_34,
    &g_action_definition_35,
    &g_action_definition_36,
    &g_action_definition_37,
    &g_action_definition_38,
    &g_action_definition_39,
    &g_action_definition_40,
    &g_action_definition_41,
    &g_action_definition_42,
    &g_action_definition_43,
    &g_action_definition_44,
    &g_action_definition_45,
    &g_action_definition_46,
    &g_action_definition_47,
    &g_action_definition_48,
    &g_action_definition_49,
    &g_action_definition_50,
    &g_action_definition_00,
    &g_action_definition_01,
    &g_action_definition_02,
    &g_action_definition_02,
    &g_action_definition_51,
    &g_action_definition_52,
    &g_action_definition_03,
    &g_action_definition_04,
    &g_action_definition_53,
    &g_action_definition_05,
    &g_action_definition_06,
    &g_action_definition_06,
    &g_action_definition_07,
    &g_action_definition_08,
    &g_action_definition_54,
    &g_action_definition_55,
    &g_action_definition_56,
    &g_action_definition_09,
    &g_action_definition_09,
    &g_action_definition_09,
    &g_action_definition_09,
    &g_action_definition_11,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10,
    &g_action_definition_10
};
#else
// Program updates notify the object without a deleted-object argument.
// tmp/probe: the retail objects these tables point at, filled from the retail image (tmp/probe/fill/motor.spec; GAME-CHANGES F6).
extern "C" char retail_79dd18[], retail_79dd68[], retail_79ddc0[], retail_79de08[], retail_79de50[], retail_79dea8[], retail_79df00[], retail_79df48[], retail_79dfa0[], retail_79dff8[], retail_79e040[], retail_79e098[], retail_79e0e0[], retail_79e128[], retail_79e170[], retail_79e1b8[], retail_73bb68[];
c_motor_program_definition *g_program_definition[] = {
    (c_motor_program_definition *)retail_79dd18,
    (c_motor_program_definition *)retail_79dd68,
    (c_motor_program_definition *)retail_79ddc0,
    (c_motor_program_definition *)retail_79de08,
    (c_motor_program_definition *)retail_79de50,
    (c_motor_program_definition *)retail_79dea8,
    (c_motor_program_definition *)retail_79df00,
    (c_motor_program_definition *)retail_79df48,
    (c_motor_program_definition *)retail_79dfa0,
    (c_motor_program_definition *)retail_79dff8,
    (c_motor_program_definition *)retail_79e040,
    (c_motor_program_definition *)retail_79e098,
    (c_motor_program_definition *)retail_79e0e0,
    (c_motor_program_definition *)retail_79e128,
    (c_motor_program_definition *)retail_79e170,
    (c_motor_program_definition *)retail_79e1b8
};

// The per-action callback table indexed by the inlined action_get_definition
// (84 entries; index 26, _action_token, has no definition). Entries point at the
// s_action_definition structs packed at 0x8273c654..0x8273cac8.
// @address 0x73cc38 g_action_definitions
#ifdef HALO3_64BIT
extern "C" s_action_definition *g_action_definitions[k_action_count];
#else
extern "C" s_action_definition *g_action_definitions[k_action_count] = {
    (s_action_definition *)(retail_73bb68 + (0x73c730 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c744 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c758 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c76c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c780 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c794 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c730 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c730 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c780 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c7a8 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c7bc - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c7d0 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c7e4 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c7f8 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c80c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c820 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c834 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c848 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c85c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c870 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c884 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c898 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c8ac - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c8c0 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c8d4 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c8e8 - 0x73bb68)),
    0,
    (s_action_definition *)(retail_73bb68 + (0x73c8fc - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c910 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c924 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c938 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c94c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c960 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c974 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c988 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c99c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c9b0 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c9c4 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c9d8 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c9ec - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73ca00 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73ca14 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73ca28 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73ca3c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c654 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c668 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c67c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c67c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73ca50 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73ca64 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c690 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c6a4 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73ca78 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c6b8 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c6cc - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c6cc - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c6e0 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c6f4 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73ca8c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73caa0 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73cab4 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c708 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c708 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c708 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c708 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c730 - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
    (s_action_definition *)(retail_73bb68 + (0x73c71c - 0x73bb68)),
};
#endif
#endif

c_motor_program_definition *c_motor_program_state::definition_get()
{
    if (program != _motor_program_none)
        return g_program_definition[program];
    else
        return 0;
}

// @address 0xdc038 ?find_task_definition@c_motor_program_definition@@QAAPAUs_motor_task_definition@@W4e_motor_task@@@Z
s_motor_task_definition *c_motor_program_definition::find_task_definition(e_motor_task task)
{
    s_motor_task_definition *result = 0;
    for (short task_index = 0; task_index < task_count; task_index++) {
        s_motor_task_definition *definition = tasks[task_index];
        if (definition->task == task) {
            result = definition;
            break;
        }
    }
    return result;
}



// 0x110ca0
void motor_program_update(long object_index)
{
    mover_datum *object = (mover_datum *)object_get_and_verify_type(object_index, ~0UL);
    c_motor_program_state *state = (c_motor_program_state *)object_header_block_get(object, &object->motor_program);
    c_motor_program_definition *definition = state->definition_get();
    if (definition && definition->handle_deleted_object)
        reinterpret_cast<object_handler>(definition->handle_deleted_object)(object_index);
}

// 0x36d448
e_motor_result generic_motor_program_submit(long object_index, const c_motor_request *request)
{
    mover_datum *object = (mover_datum *)object_get_and_verify_type(object_index, 0x3003);
    e_motor_result result = _motor_result_none;
    c_motor_program_state *state = (c_motor_program_state *)object_header_block_get(object, &object->motor_program);
    c_motor_program_definition *definition = state->definition_get();
    s_motor_task_definition *task_definition = definition->find_task_definition(request->m_task);
    if (task_definition && task_definition->submit)
        result = task_definition->submit(object_index, request);
    return result;
}

bool c_motor_program_state::set_program(long object_index, e_motor_program new_program)
{
    bool result = true;
#ifdef HALO3_64BIT
    const unsigned long k_program_count = sizeof(g_program_definition) / sizeof(g_program_definition[0]);
    if (program != _motor_program_none && (unsigned long)program < k_program_count) {
        c_motor_program_definition *definition = g_program_definition[program];
        if (definition && definition->deactivate)
            definition->deactivate(object_index);
    }
    // deactivate() may relocate or delete the object in g_object_memory_pool; re-fetch state.
    mover_datum *object = (mover_datum *)object_try_and_get_and_verify_type(object_index, ~0UL);
    if (object == 0 || object->motor_program.size <= 0)
        return false;
    c_motor_program_state *target = (c_motor_program_state *)object_header_block_get(object, &object->motor_program);
    target->program = new_program;
    if (new_program != _motor_program_none && (unsigned long)new_program < k_program_count) {
        c_motor_program_definition *definition = g_program_definition[new_program];
        if (definition && definition->activate)
            result = definition->activate(object_index);
    }
#else
    if (program != _motor_program_none) {
        c_motor_program_definition *definition = g_program_definition[program];
        if (definition->deactivate)
            definition->deactivate(object_index);
    }
    program = new_program;
    if (new_program != _motor_program_none) {
        c_motor_program_definition *definition = g_program_definition[new_program];
        if (definition->activate)
            result = definition->activate(object_index);
    }
#endif
    return result;
}

// @address 0x36d598 ?mover_default_program@@YA?AW4e_motor_program@@J@Z
e_motor_program mover_default_program(long object_index)
{
    mover_datum *object = (mover_datum *)object_get_and_verify_type(object_index, 0x3003);
    e_motor_program program = _motor_program_none;
    switch (object->object.identifier.get_type()) {
    case 0: {
        biped_definition *definition = (biped_definition *)tag_get('bipd', object->object.definition_index);
        if ((definition->physics.flags & (1UL << 4)) != 0)
            program = _motor_program_flying;
        else
            program = _motor_program_ground;
        break;
    }
    case 1:
        program = _motor_program_vehicle;
        break;
    case _object_type_giant:
    case _object_type_effect_scenery:
        program = _motor_program_effect_scenery;
        break;
    default:
        // match: 0x36d598: unreachable hint omits dead branch check
        __assume(0);
    }
    return program;
}
