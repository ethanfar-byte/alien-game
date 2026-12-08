/// @desc Game End Event - cleanly close all network sockets before exit
if (variable_instance_exists(id, "game_state") && !is_undefined(game_state)) {
    network_shutdown(game_state);
}
