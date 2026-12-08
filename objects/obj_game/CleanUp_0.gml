/// @desc Clean Up Event - ensure all network sockets are destroyed
if (variable_instance_exists(id, "game_state") && !is_undefined(game_state)) {
    network_shutdown(game_state);
}
