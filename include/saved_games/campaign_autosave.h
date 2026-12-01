#ifndef PORT_PROBE_SAVED_GAMES_CAMPAIGN_AUTOSAVE_H
#define PORT_PROBE_SAVED_GAMES_CAMPAIGN_AUTOSAVE_H

#ifdef __cplusplus
extern "C" {
#endif

struct game_state_header;
struct game_options;
enum e_controller_index;

// SDK runtime hooks (PORT_MS_ABI on x86_64 host, MS C++ ABI in game TUs).
int port_coop_4p_enabled(void);
int port_profile_user_is_guest(unsigned int user_index);
unsigned int port_storage_write_file_durable(const char *xbox_path, const void *data, unsigned int size);
unsigned int port_storage_write_file_atomic(const char *xbox_path, const void *data, unsigned int size);
unsigned int port_storage_rename_replace(const char *xbox_from, const char *xbox_to);

// Cross-TU campaign autosave & local co-op save/resume helpers.
extern unsigned long g_saved_game_personal_storage_generation;

long saved_game_files_get_max_coop_players(void);
bool saved_game_files_controller_can_persist(long controller_index);
void saved_game_files_wait_for_async_autosave(long controller_index);
void saved_game_files_prepare_async_autosave(const game_state_header *header);
bool saved_game_files_has_prepared_async_autosave(void);
void saved_game_files_cancel_async_autosave(void);
bool saved_game_files_start_async_autosave_commit(const void *hashed_buffer);
bool saved_game_files_is_async_autosave_commit_done(void);
void saved_game_files_finish_async_autosave(void);
bool saved_game_files_read_game_options_for_player_count(
    e_controller_index controller_index, long player_count, game_options *options);
void saved_game_files_delete_personal_storage_for_player_count(long controller_index, long player_count);
void saved_game_files_delete_campaign_session_saved_game_state(const game_options *options);

void game_state_set_checkpoint_autosave_armed(bool armed);
void game_state_delete_campaign_session_autosave(const game_options *options);

bool user_interface_networking_has_matching_saved_game(e_controller_index fallback_controller);
void user_interface_networking_delete_squad_saved_games(e_controller_index fallback_controller);

#ifdef __cplusplus
}
#endif

#endif // PORT_PROBE_SAVED_GAMES_CAMPAIGN_AUTOSAVE_H
