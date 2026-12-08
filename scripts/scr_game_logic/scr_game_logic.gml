/// @desc Gameplay logic and state machines for Alien Attack

/// @desc Calculates player maximum energy scaled by team size and character class
function game_calculate_player_max_energy(p_class, num_players, energy_bonus = 0) {
    var base_e = 5 + ((variable_struct_exists(p_class, "bonus_energy") && !is_undefined(p_class.bonus_energy)) ? p_class.bonus_energy : 0);
    var scaled_e = base_e;
    
    if (num_players == 1) {
        // Single player: 3x the normal energy
        scaled_e = base_e * 3;
    } else if (num_players == 2) {
        // Two player: 1.5x normal energy (round down)
        scaled_e = floor(base_e * 1.5);
    } else if (num_players == 4) {
        // Four player: every player has 1 less energy
        scaled_e = max(1, base_e - 1);
    } else {
        // Three player: normal energy
        scaled_e = base_e;
    }
    
    return max(1, scaled_e + energy_bonus);
}

/// @desc Reconstructs or updates player operative instances from setup roster
function game_apply_setup_roster(state) {
    var char_classes = game_get_character_classes();
    var p_colors = [
        make_color_rgb(229, 57, 53),   // P1 Red
        make_color_rgb(30, 136, 229),  // P2 Blue
        make_color_rgb(253, 216, 53),  // P3 Yellow
        make_color_rgb(67, 160, 71)    // P4 Green
    ];
    
    var base_node_x = 740;
    var base_node_y = 340;
    if (variable_struct_exists(state, "nodes") && variable_struct_exists(state.nodes, "main_base")) {
        base_node_x = state.nodes.main_base.x;
        base_node_y = state.nodes.main_base.y;
    }
    
    state.num_players = clamp(state.setup_player_count, 1, 4);
    if (variable_struct_exists(state, "storage") && state.round_number == 1 && state.phase == "player_actions") {
        state.storage.gold = game_starting_gold(state.num_players);
    }
    state.players = [];
    for (var i = 0; i < state.num_players; i++) {
        var c_idx = state.setup_player_classes[i] % array_length(char_classes);
        var p_class = char_classes[c_idx];
        var max_e = game_calculate_player_max_energy(p_class, state.num_players, 0);
        
        var raw_name = (is_array(state.setup_player_names) && i < array_length(state.setup_player_names)) ? state.setup_player_names[i] : "";
        var clean_name = string_replace_all(raw_name, " ", "");
        var p_name = (clean_name != "") ? raw_name : ("Player " + string(i + 1));
        
        var ox = (i - 1.5) * 16;
        var oy = (i % 2 == 0 ? -12 : 12);
        var start_x = base_node_x + ox;
        var start_y = base_node_y + oy;
        
        array_push(state.players, {
            id: i,
            name: p_name,
            character: p_class,
            character_idx: c_idx,
            color: p_colors[i],
            energy: max_e,
            max_energy: max_e,
            energy_penalty: 0,
            node: "main_base",
            anim_x: start_x,
            anim_y: start_y,
            target_x: start_x,
            target_y: start_y,
            move_start_x: start_x,
            move_start_y: start_y,
            is_moving: false,
            move_progress: 1.0,
            hop_y: 0,
            action_anim: "",
            action_timer: 0,
            action_max: 0,
            ended_turn: false,
            backpack: {
                wood: 0,
                scrap: 0,
                stone: 0,
                metal: 0,
                crystals: 0,
                power_gem: 0
            }
        });
    }
    state.current_player_idx = 0;
}

/// @desc Checks if all players have completed their actions or depleted energy
function game_check_all_players_ready(state) {
    if (!variable_struct_exists(state, "players") || !is_array(state.players)) return true;
    for (var i = 0; i < state.num_players; i++) {
        var pl = state.players[i];
        var is_ended = variable_struct_exists(pl, "ended_turn") && pl.ended_turn;
        if (pl.energy > 0 && !is_ended) {
            return false;
        }
    }
    return true;
}

/// @desc Cycles to the next available character class, ensuring no duplicate non-default classes
function game_cycle_class_exclusive(cur_c_idx, dir, p_idx, roster_classes) {
    var char_classes = game_get_character_classes();
    var num_classes = array_length(char_classes);
    var candidate = (cur_c_idx + dir + num_classes) % num_classes;
    
    // Search up to num_classes times to find an unselected class or "default"
    for (var step = 0; step < num_classes; step++) {
        var c_id = char_classes[candidate].id;
        
        // "default" (Survivor) is always available to anyone
        if (c_id == "default") {
            return candidate;
        }
        
        // Non-default class: check if already claimed by another operative
        var taken = false;
        for (var op = 0; op < array_length(roster_classes); op++) {
            if (op != p_idx) {
                var other_cid = "";
                if (is_string(roster_classes[op])) {
                    other_cid = roster_classes[op];
                } else if (is_struct(roster_classes[op]) && variable_struct_exists(roster_classes[op], "character_id")) {
                    other_cid = roster_classes[op].character_id;
                } else if (is_real(roster_classes[op])) {
                    other_cid = char_classes[roster_classes[op] % num_classes].id;
                }
                
                if (other_cid == c_id) {
                    taken = true;
                    break;
                }
            }
        }
        
        if (!taken) {
            return candidate;
        }
        
        // Try next candidate in direction
        candidate = (candidate + dir + num_classes) % num_classes;
    }
    
    return 0; // Fallback to default
}

function game_init_state(num_players = 4, chosen_class_indices = undefined, chosen_player_names = undefined) {
    var state = {};
    
    state.num_players = clamp(num_players, 1, 4);
    state.current_player_idx = 0;
    state.round_number = 1;
    state.phase = "player_actions"; // "player_actions", "combat_weapons", "combat_aliens", "game_over", "victory"
    state.endless_mode = false;
    
    // Players setup data
    state.setup_player_count = state.num_players;
    state.setup_player_classes = [0, 0, 0, 0];
    state.setup_player_names = ["Player 1", "Player 2", "Player 3", "Player 4"];
    state.editing_player_name_idx = -1;
    state.name_cursor_timer = 0;
    
    if (is_array(chosen_class_indices)) {
        for (var c = 0; c < min(4, array_length(chosen_class_indices)); c++) {
            state.setup_player_classes[c] = chosen_class_indices[c];
        }
    }
    if (is_array(chosen_player_names)) {
        for (var n = 0; n < min(4, array_length(chosen_player_names)); n++) {
            state.setup_player_names[n] = chosen_player_names[n];
        }
    }
    
    state.setup_count_hover = [false, false, false, false];
    state.setup_prev_hover = [false, false, false, false];
    state.setup_next_hover = [false, false, false, false];
    state.setup_name_hover = [false, false, false, false];
    state.setup_start_hover = false;
    
    // Popup state for automatic player switch when energy is depleted
    state.turn_popup_title = "";
    state.turn_popup_message = "";
    state.turn_popup_color = c_yellow;
    state.turn_popup_timer = 0;
    state.turn_popup_max = 1;
    state.popup_seq = 0;
    state.log_counter = 0;
    state.action_log_cache_dirty = true;
    state.action_log_cached_w = 0;
    state.combat_texts = [];
    state.tower_hit_flash = [0, 0, 0, 0];
    state.pause_hover = -1;
    state.help_page = 0;
    state.dying_aliens = [];
    state.combat_arcs = [];
    state.ability_fx = [];   // alien ability indicators on screen
    state.overcharge_left = 0;   // Overcharge Pylon picks still to make this combat
state.combat_scroll_x = 0; state.combat_row = undefined; state.combat_card_pos = {};
state.abil_pos = {};     // last drawn centre of each alien card on the board lanes
state.lane_pos = {};
    state.pylon_rotation = 0;
    state.ui_click_action = undefined;

    // Map data
    state.nodes = game_get_map_nodes();
    state.edges = game_get_map_edges();
    state.waves = game_get_waves();
    
    // Visual FX & Animations
    state.floating_texts = [];
    state.board_action_effects = [];
    state.screen_shake = 0;
    state.drawn_card_popup = undefined;
    state.hover_tooltip = "";
    
    state.players = [];
    game_apply_setup_roster(state);
    
    // Base & Towers (each can have a stationed defense weapon and its own manual powering cooldown)
    state.towers = [
        { id: 0, name: "Tower 1", node_id: "tower_1", hp: 10, max_hp: 10, alive: true, rebuilt: false, weapon: undefined, manual_cooldown: 0, manual_powers_this_turn: 0 },
        { id: 1, name: "Tower 2", node_id: "tower_2", hp: 10, max_hp: 10, alive: true, rebuilt: false, weapon: undefined, manual_cooldown: 0, manual_powers_this_turn: 0 },
        { id: 2, name: "Tower 3", node_id: "tower_3", hp: 10, max_hp: 10, alive: true, rebuilt: false, weapon: undefined, manual_cooldown: 0, manual_powers_this_turn: 0 },
        { id: 3, name: "Tower 4", node_id: "tower_4", hp: 10, max_hp: 10, alive: true, rebuilt: false, weapon: undefined, manual_cooldown: 0, manual_powers_this_turn: 0 }
    ];
    
    // Shared Base Storage (Starting gold is 0)
    state.storage = {
        wood: 0,
        scrap: 0,
        stone: 0,
        metal: 0,
        crystals: 0,
        power_gem: 0,
        gold: game_starting_gold(state.num_players)
    };
    
    // Weapons built & Owned Blueprints
    state.weapons = [];
    state.blueprints = [game_get_starter_blueprint()]; // the starter blueprint is permanent
    
    // Weapon blueprint shop deck & display (Deck of cards system)
    state.shop_catalog = game_get_weapon_catalog();
    state.shop_deck = game_create_shop_deck();
    state.shop_discard = [];
    state.shop_available_items = [];
    for (var i = 0; i < 3; i++) {
        if (array_length(state.shop_deck) > 0) {
            array_push(state.shop_available_items, array_pop(state.shop_deck));
        }
    }
    state.shop_reroll_cost = 5; // flat price per reroll
    state.days_without_reroll = 0;
    state.rerolled_this_day = false;
    state.shop_reroll_hover = false;
    
    // Resource decks
    state.decks = {
        forest: game_create_deck("forest"),
        cave_1: game_create_deck("cave_1"),
        cave_2: game_create_deck("cave_2"),
        cave_3: game_create_deck("cave_3")
    };
    
    // Town favors
    state.town_favors = game_get_town_favors();
    state.active_town_favor = 0; // Starts with Wood Favor
    
    // Alien zones
    state.alien_catalog = game_get_alien_catalog();
    state.spawn_zone = [];
    state.active_zone = [];
    state.alien_uid = 1;
    
    // Log ticker
    state.action_logs = ["Game started! Defend the 4 Base Towers for 20 days."];
    
    // Settings & Display state
    state.settings = {
        display_mode: "borderless", // "borderless" | "fullscreen" | "windowed"
        resolution_idx: 3,          // index into state.resolutions (3 = 1920x1080)
        sfx_volume: 0.8,
        music_volume: 0.5,
        slider_dragging: false,
        music_dragging: false,
        screen_shake: true
    };
    state.resolutions = [
        [1280, 720,  "1280 x 720"],
        [1366, 768,  "1366 x 768"],
        [1600, 900,  "1600 x 900"],
        [1920, 1080, "1920 x 1080"],
        [2560, 1440, "2560 x 1440"],
        [3200, 1800, "3200 x 1800"],
        [3840, 2160, "3840 x 2160 (4K)"]
    ];
    state.btn_settings_hover = false;
    state.settings_mode_borderless_hover = false;
    state.settings_mode_fullscreen_hover = false;
    state.settings_mode_windowed_hover = false;
    state.settings_res_hover = -1;
    state.settings_test_sfx_hover = false;
    state.settings_close_hover = false;
    state.settings_restart_hover = false;

    // UI Modal state
    state.modal = undefined; // undefined or struct: { type: "shop"|"craft"|"repair"|"town"|"pylon_buff"|"tanking"|"alert"|"settings", ... }
    state.toast_message = "";
    state.toast_timer = 0;
    
    // Hover flags initialized
    state.btn_gather_hover = false;
    state.btn_craft_hover = false;
    state.btn_shop_hover = false;
    state.btn_repair_hover = false;
    state.btn_town_hover = false;
    state.btn_fire_hover = false;
    state.btn_endturn_hover = false;
    state.btn_combat_hover = false;
    state.active_alien_hover = -1;
    state.alien_inspect_hover = undefined;
    state.alien_inspect_close_hover = false;

    state.modal_close_hover = false;
    state.shop_buy_hover = -1;
    state.shop_target_tower = 0;
    state.workstation_craft_bp_idx = -1;
    state.workstation_craft_target_tower = -1;
    state.btn_dismantle_hover = false;
    state.town_sell_hover = -1;
    state.town_sell_count = 1;
    state.repair_tower_1_hover = -1;

    // Active aliens horizontal scroll system
    state.active_aliens_scroll_x = 0;
    state.active_aliens_dragging = false;
    state.btn_active_scroll_left = false;
    state.btn_active_scroll_right = false;
    state.active_aliens_surf = undefined;

    // Role selection horizontal scroll & clipping system
    state.setup_scroll_x = [0, 0, 0, 0];
    state.setup_scroll_left_hover = [false, false, false, false];
    state.setup_scroll_right_hover = [false, false, false, false];
    state.setup_surf = [undefined, undefined, undefined, undefined];

    // Dynamic player tab layout bounds
    state.player_tab_bounds = [];
    
    // Screen navigation state ("title" | "local_setup" | "online_username" | "online_browser" | "online_lobby" | "game")
    state.screen = "title";
    
    // Animated title starfield
    state.title_stars = [];
    for (var s = 0; s < 120; s++) {
        array_push(state.title_stars, {
            x: random(1920),
            y: random(1080),
            spd: random_range(0.25, 0.95),
            size: random_range(1.0, 2.5),
            alpha: random_range(0.3, 0.95),
            twinkle: random(360)
        });
    }
    
    // Title menu hovers
    state.title_btn_local_hover = false;
    state.title_btn_online_hover = false;
    state.title_btn_settings_hover = false;
    state.title_btn_quit_hover = false;
    
    // Local setup screen hovers
    state.local_setup_count_hover = [false, false, false, false];
    state.local_setup_name_hover = [false, false, false, false];
    state.local_setup_prev_hover = [false, false, false, false];
    state.local_setup_next_hover = [false, false, false, false];
    state.local_setup_start_hover = false;
    state.local_setup_back_hover = false;
    
    // Online multiplayer screens hovers
    state.online_user_confirm_hover = false;
    state.online_user_back_hover = false;
    state.online_browser_create_hover = false;
    state.online_browser_refresh_hover = false;
    state.online_browser_direct_hover = false;
    state.online_browser_back_hover = false;
    state.online_browser_edit_user_hover = false;
    state.online_browser_room_hover = -1;
    state.online_lobby_leave_hover = false;
    state.online_lobby_copy_hover = false;
    state.online_lobby_start_hover = false;
    state.online_lobby_prev_hover = false;
    state.online_lobby_next_hover = false;
    
    // Network Manager
    network_init_manager(state);

    // Window focus & Fullscreen toggle state
    state.prev_window_focus = true;
    state.has_had_focus = false;

    // Action & Combat log scroll, expand and drag state
    state.action_log_x = 1520; // Default right panel left edge
    state.action_log_scroll_y = 0; // Vertical scroll
    state.action_log_scroll_x = 0; // Horizontal scroll
    state.action_log_max_scroll_y = 0;
    state.action_log_max_scroll_x = 0;
    state.action_log_dragging = false; // Dragging left border to resize panel
    state.action_log_drag_start_mx = 0;
    state.action_log_drag_start_x = 1520;
    state.action_log_v_drag = false; // Dragging vertical scrollbar
    state.action_log_v_drag_start_my = 0;
    state.action_log_v_drag_start_val = 0;
    state.action_log_h_drag = false; // Dragging horizontal scrollbar
    state.action_log_h_drag_start_mx = 0;
    state.action_log_h_drag_start_val = 0;
    state.action_log_surf = undefined;
    state.action_log_resizer_hover = false;
    state.action_log_v_thumb_hover = false;
    state.action_log_h_thumb_hover = false;
    state.action_log_btn_toggle_hover = false;
    state.action_log_btn_top_hover = false;
    state.action_log_btn_up_hover = false;
    state.action_log_btn_down_hover = false;
    state.action_log_btn_left_hover = false;
    state.action_log_btn_right_hover = false;

    // In-game log chat system
    state.chat_input_text = "";
    state.chat_input_active = false;
    state.chat_input_hover = false;
    state.chat_send_hover = false;
    state.chat_cursor_timer = 0;

    // Game over loss dialog button hovers
    state.gameover_restart_hover = false;
    state.gameover_quit_hover = false;
    state.repair_tower_3_hover = -1;
    state.repair_weapon_hover = -1;

    state.setup_p1_hover = false;
    state.setup_p2_hover = false;
    state.setup_p3_hover = false;
    state.setup_p4_hover = false;

    state.victory_endless_hover = false;
    state.victory_restart_hover = false;
    state.victory_exit_hover = false;
    state.gameover_restart_hover = false;
    
    // Dedicated Tactical Combat Screen State
    state.tower_weapon_shots = [0, 0, 0, 0];
    state.tower_weapon_max_shots = [0, 0, 0, 0];
    state.tower_weapon_used = [true, true, true, true];
    state.combat_selected_tower = -1;
    state.combat_selected_weapon_idx = -1;
    state.combat_weapons_queue = [];
    state.combat_subphase = "player_weapons"; // "player_weapons" | "alien_attacks" | "combat_concluded"
    state.combat_concluded_reason = "";
    state.combat_conclude_btn_hover = false;
    state.combat_speed_2x = false;
    state.combat_speed_btn_hover = false;
    state.combat_projectiles = [];
    state.combat_player_projectiles = [];
    state.combat_impact_effects = [];
    state.alien_attack_idx = 0;
    state.alien_attack_delay = 0;
    state.combat_alien_hover = -1;
    state.combat_tower_hover = [false, false, false, false];
    state.combat_tesla_btn_hover = false;
    state.combat_advance_hover = false;
    state.combat_alien_coords = [];
    state.combat_tower_coords = [];
    
    // Workstation blueprint scrollbar state
    state.workstation_bp_scroll_y = 0;
    state.workstation_bp_drag = false;
    state.workstation_bp_drag_start_my = 0;
    state.workstation_bp_drag_start_val = 0;
    state.workstation_bp_thumb_hover = false;
    state.workstation_bp_usable_track = 1;
    state.workstation_bp_max_scroll = 0;
    
    // Spawn Wave 1 (Grace period: no aliens)
    game_spawn_wave_for_round(state, 1);
    
    // Initial 3 items in shop
    game_reroll_shop(state, state.players[0], true);
    
    return state;
}

/// @desc Applies display mode and resolution
/// @param {string} mode "borderless" | "fullscreen" | "windowed"
/// @param {real} res_w Window width (for windowed mode)
/// @param {real} res_h Window height (for windowed mode)
function game_apply_display_settings(mode, res_w, res_h) {
    if (mode == "borderless") {
        window_enable_borderless_fullscreen(true);
        window_set_fullscreen(true);
    } else if (mode == "fullscreen") {
        window_enable_borderless_fullscreen(false);
        window_set_fullscreen(true);
    } else if (mode == "windowed") {
        window_enable_borderless_fullscreen(false);
        window_set_fullscreen(false);
        window_set_showborder(true);
        // Keep the requested 16:9 size, but shrink it to fit the monitor (leaving room for the taskbar)
        var disp_w = display_get_width();
        var disp_h = display_get_height();
        var fit = min(1, (disp_w * 0.96) / res_w, (disp_h * 0.9) / res_h);
        var target_w = floor(res_w * fit);
        var target_h = floor(res_h * fit);
        window_set_size(target_w, target_h);
        window_center();
        surface_resize(application_surface, target_w, target_h);
    }
    display_set_gui_size(1920, 1080);
}

function game_log(state, msg) {
    array_insert(state.action_logs, 0, msg);
    if (array_length(state.action_logs) > 200) {
        array_delete(state.action_logs, 200, array_length(state.action_logs) - 200);
    }
    state.log_counter = (state[$ "log_counter"] ?? 0) + 1;
    state.action_log_cache_dirty = true;
    state.toast_message = msg;
    state.toast_timer = 180;
    state.toast_is_error = false;
}

/// @desc Called after any energy spend.
/// Local play: hands control to the next operative that still has energy.
/// Online play: marks this operative as finished; once every operative is finished the defense phase begins.
function game_check_player_energy_depleted(state, player) {
    if (player.energy > 0) return false;
    player.energy = 0;

    if (state.is_online) {
        if (!player.ended_turn) {
            player.ended_turn = true;
            game_log(state, player.name + " is out of energy and standing by.");
        }
        if (game_check_all_players_ready(state)) game_online_all_ready(state);
        return true;
    }

    var next_p_idx = -1;
    for (var step = 1; step <= state.num_players; step++) {
        var check_idx = (state.current_player_idx + step) % state.num_players;
        if (state.players[check_idx].energy > 0) { next_p_idx = check_idx; break; }
    }
    if (next_p_idx >= 0 && next_p_idx != state.current_player_idx) {
        state.current_player_idx = next_p_idx;
        var next_p = state.players[next_p_idx];
        game_popup(state, string_upper(next_p.name) + "'S TURN", player.name + " is out of energy  -  " + next_p.name + " has " + string(next_p.energy) + " energy", next_p.color, 150);
        game_log(state, player.name + " ran out of Energy! Switched to " + next_p.name + ".");
        game_sfx(state, "turn");
        return true;
    }
    game_begin_defense(state);
    return true;
}

/// @desc Online: every operative has finished acting for the day
function game_online_all_ready(state) {
    if (state.phase != "player_actions") return;
    game_log(state, "All squad operatives are ready! Beginning Defense Phase.");
    game_begin_defense(state);
}

/// @desc Ends the action phase: tactical combat if hostiles are present, otherwise straight to the next day
function game_begin_defense(state) {
    if (state.phase != "player_actions") return;
    for (var i = array_length(state.active_zone) - 1; i >= 0; i--) {
        if (!state.active_zone[i].alive) array_delete(state.active_zone, i, 1);
    }
    var n = array_length(state.active_zone);
    if (n > 0) {
        game_popup(state, "DEFENSE PHASE", string(n) + " hostile" + (n == 1 ? " is" : "s are") + " attacking the base. Man the weapons!", make_color_rgb(255, 84, 84), 150);
        game_sfx(state, "alarm");
    }
    game_start_weapons_attack_phase(state);
}

function game_is_adjacent(state, node_a, node_b) {
    if (node_a == node_b) return false;
    for (var i = 0; i < array_length(state.edges); i++) {
        var edge = state.edges[i];
        if ((edge[0] == node_a && edge[1] == node_b) || (edge[0] == node_b && edge[1] == node_a)) {
            return true;
        }
    }
    return false;
}

function game_player_get_move_cost(player) {
    var cost = 2; // Moving costs 2 Energy by default
    if (variable_struct_exists(player, "character") && !is_undefined(player.character)) {
        if (player.character.id == "pathfinder" || player.character.id == "scout") {
            cost = 1; // Roles that have move cost 1 less
        }
    }
    return cost;
}

function game_player_can_move(state, player, target_node) {
    var move_cost = game_player_get_move_cost(player);
    if (player.energy < move_cost) return false;
    return game_is_adjacent(state, player.node, target_node);
}

function game_player_move(state, player, target_node) {
    if (!game_player_can_move(state, player, target_node)) return false;
    
    var move_cost = game_player_get_move_cost(player);
    player.energy -= move_cost;
    
    var old_node_key = player.node;
    var new_node = state.nodes[$ target_node];
    game_player_anim_move(state, player, old_node_key, target_node);

    player.node = target_node;
    var node_name = new_node.name;
    game_log(state, player.name + " moved to " + node_name + " (" + string(move_cost) + " Energy spent).");
    game_sfx(state, "move");
    
    // Auto-deposit upon reaching main_base
    if (target_node == "main_base") {
        game_player_deposit(state, player);
    }
    
    game_check_player_energy_depleted(state, player);
    return true;
}

/// @desc Starts the pawn glide animation between two nodes (used locally and when a snapshot reports a move)
function game_player_anim_move(state, player, from_key, to_key) {
    if (sim_active()) return;
    var old_node = state.nodes[$ from_key];
    var new_node = state.nodes[$ to_key];
    if (is_undefined(new_node)) return;
    var p_idx = player.id;
    var ox = (p_idx - 1.5) * 16;
    var oy = (p_idx % 2 == 0 ? -12 : 12);
    if (!variable_struct_exists(player, "anim_x") && !is_undefined(old_node)) {
        player.anim_x = old_node.x + ox;
        player.anim_y = old_node.y + oy;
    }
    player.move_start_x = player.anim_x;
    player.move_start_y = player.anim_y;
    player.target_x = new_node.x + ox;
    player.target_y = new_node.y + oy;
    player.is_moving = true;
    player.move_progress = 0.0;
    player.hop_y = 0;
    if (!is_undefined(old_node)) {
        game_spawn_board_action_effect(state, old_node.x + ox, old_node.y + oy, "move_dust", player.color);
    }
}

function game_player_deposit(state, player) {
    var total_deposited = 0;
    var keys = variable_struct_get_names(player.backpack);
    for (var i = 0; i < array_length(keys); i++) {
        var k = keys[i];
        var amt = player.backpack[$ k];
        if (amt > 0) {
            // Gathered loot is credited to team storage the moment it's drawn; the pack is just a tally
            player.backpack[$ k] = 0;
            total_deposited += amt;
        }
    }
    if (total_deposited > 0) {
        game_log(state, player.name + " unpacked " + string(total_deposited) + " items at the Main Base.");
        game_sfx(state, "deposit", 0.8);
        game_trigger_player_action(state, player, "deposit", "+STORED (" + string(total_deposited) + ")", make_color_rgb(100, 220, 255));
    }
}

/// @desc Spawns dynamic particle burst or ripple on the board
function game_spawn_board_action_effect(state, ex, ey, type, color = c_white) {
    if (sim_active()) return;
    if (!variable_struct_exists(state, "board_action_effects") || !is_array(state.board_action_effects)) {
        state.board_action_effects = [];
    }
    
    var count = 12;
    var rad = 32;
    var max_l = 28;
    
    if (type == "gather_forest") {
        count = 14;
        rad = 36;
    } else if (type == "gather_cave") {
        count = 16;
        rad = 36;
    } else if (type == "craft") {
        count = 20;
        rad = 42;
    } else if (type == "deposit") {
        count = 14;
        rad = 34;
    } else if (type == "dismantle") {
        count = 16;
        rad = 38;
    } else if (type == "trade") {
        count = 16;
        rad = 38;
    } else if (type == "repair" || type == "forge") {
        count = 18;
        rad = 40;
    } else if (type == "fire") {
        count = 16;
        rad = 45;
    } else if (type == "move_dust" || type == "arrival_puff") {
        count = 8;
        rad = 20;
        max_l = 16;
    } else if (type == "motion_spark") {
        count = 2;
        rad = 10;
        max_l = 12;
    }
    
    var particles = [];
    for (var s = 0; s < count; s++) {
        var ang = random(360);
        var spd = random_range(1.5, 5.5);
        var p_col = color;
        var p_shape = "circle";
        
        if (type == "gather_forest") {
            p_col = (irandom(1) == 0) ? make_color_rgb(76, 175, 80) : make_color_rgb(141, 110, 99);
        } else if (type == "trade") {
            p_col = (irandom(1) == 0) ? make_color_rgb(255, 215, 0) : make_color_rgb(255, 245, 150);
        } else if (type == "craft") {
            p_col = (irandom(1) == 0) ? make_color_rgb(255, 140, 20) : make_color_rgb(255, 220, 80);
        } else if (type == "dismantle") {
            p_col = (irandom(1) == 0) ? make_color_rgb(180, 180, 190) : make_color_rgb(220, 80, 60);
        } else if (type == "repair" || type == "forge") {
            p_col = (irandom(1) == 0) ? make_color_rgb(0, 229, 255) : make_color_rgb(105, 240, 174);
            if (irandom(2) == 0) p_shape = "cross";
        }
        
        array_push(particles, {
            x: ex,
            y: ey,
            vx: lengthdir_x(spd, ang),
            vy: lengthdir_y(spd, ang) - (type == "trade" || type == "craft" ? random_range(1.0, 2.5) : 0),
            gravity: 0.1,
            size: random_range(2.5, 5.0),
            color: p_col,
            shape: p_shape,
            life: irandom_range(max_l - 8, max_l),
            max_life: max_l
        });
    }
    
    array_push(state.board_action_effects, {
        x: ex,
        y: ey,
        type: type,
        life: 0,
        max_life: max_l,
        max_radius: rad,
        color: color,
        particles: particles
    });
}

/// @desc Triggers an action animation on the player pawn and creates floating text feedback
function game_trigger_player_action(state, player, action_type, text_label = "", text_color = c_white, custom_x = undefined, custom_y = undefined) {
    var fx = { k: "act", p: player.id, a: action_type, t: text_label, c: text_color };
    if (!is_undefined(custom_x)) { fx.x = custom_x; fx.y = custom_y; }
    game_fx(state, fx);
}

/// @desc Local-only rendering half of game_trigger_player_action (pawn bounce, floating text, particles)
function game_trigger_player_action_local(state, player, action_type, text_label = "", text_color = c_white, custom_x = undefined, custom_y = undefined) {
    player.action_anim = action_type;
    player.action_timer = 24;
    player.action_max = 24;
    
    var pnode = state.nodes[$ player.node];
    var fx = is_undefined(custom_x) ? (variable_struct_exists(player, "anim_x") ? player.anim_x : (!is_undefined(pnode) ? pnode.x : 740)) : custom_x;
    var fy = is_undefined(custom_y) ? (variable_struct_exists(player, "anim_y") ? player.anim_y : (!is_undefined(pnode) ? pnode.y : 340)) : custom_y;
    
    if (text_label != "") {
        if (!variable_struct_exists(state, "floating_texts") || !is_array(state.floating_texts)) {
            state.floating_texts = [];
        }
        array_push(state.floating_texts, {
            x: fx,
            y: fy - 26,
            text: text_label,
            color: text_color,
            alpha: 1.0,
            vy: -1.6,
            life: 52,
            max_life: 52
        });
    }
    
    game_spawn_board_action_effect(state, fx, fy, action_type, text_color);
}

function game_player_gather(state, player) {
    var cost = (variable_struct_exists(player, "character") && player.character.id == "scout") ? 2 : 1;
    if (player.energy < cost) {
        game_log(state, "Not enough Energy to gather! (Requires " + string(cost) + " Energy)");
        return false;
    }
    
    var cur_node = state.nodes[$ player.node];
    var deck_key = "";
    if (cur_node.type == "gather_forest") deck_key = "forest";
    else if (cur_node.type == "gather_cave1") deck_key = "cave_1";
    else if (cur_node.type == "gather_cave2") deck_key = "cave_2";
    else if (cur_node.type == "gather_cave3") deck_key = "cave_3";
    
    if (deck_key == "") {
        game_log(state, "Cannot gather resources here!");
        return false;
    }
    
    player.energy -= cost;
    
    // Draw card
    var deck = state.decks[$ deck_key];
    if (array_length(deck) == 0) {
        // Reshuffle deck
        state.decks[$ deck_key] = game_create_deck(deck_key);
        deck = state.decks[$ deck_key];
    }
    
    var card = array_pop(deck);
    if (card.type == "resource") {
        var amt = card.amount;
        if (variable_struct_exists(player, "character") && player.character.id == "miner") {
            if (irandom(99) < 25) {
                amt += 1;
                game_log(state, player.name + " (Cavern Miner Perk): Extracted +1 bonus " + card.resource + "!");
            }
        }
        state.storage[$ card.resource] += amt;
        player.backpack[$ card.resource] += amt;
        var rname = state.nodes[$ player.node].name;
        game_sfx(state, (deck_key == "forest") ? "gather_wood" : ((deck_key == "cave_3") ? "gather_crystal" : "gather_stone"), 0.9);
        game_log(state, player.name + " drew " + card.name + " at " + rname + " (Added to Team Pool)!");
        game_sfx(state, "gather");
        
        var res_defs = game_get_resource_definitions();
        var rdef = res_defs[$ card.resource];
        var is_forest = (cur_node.type == "gather_forest");
        game_trigger_player_action(state, player, is_forest ? "gather_forest" : "gather_cave", "+" + string(amt) + " " + string_upper(rdef.name), rdef.color);
    }
    else if (card.type == "event") {
        if (variable_struct_exists(player, "character") && player.character.id == "miner" && string_pos("Bat", card.name) > 0) {
            game_log(state, player.name + " (Cavern Miner Perk): Immune to cave bats! No energy lost.");
            game_trigger_player_action(state, player, "gather_cave", "IMMUNE TO BATS!", make_color_rgb(105, 240, 174));
        } else {
            player.energy = max(0, player.energy + card.energy_delta);
            game_log(state, player.name + ": " + card.name + " (" + card.desc + ")");
            game_sfx(state, "hit");
            game_trigger_player_action(state, player, "event", card.name + " (" + string(card.energy_delta) + "E)", make_color_rgb(255, 100, 100));
        }
    }
    
    game_check_player_energy_depleted(state, player);
    return true;
}

function game_player_craft_metal(state, player) {
    var cost = (variable_struct_exists(player, "character") && player.character.id == "scout") ? 2 : 1;
    if (player.energy < cost) {
        game_log(state, "Need " + string(cost) + " Energy to craft Metal!");
        return false;
    }
    if (player.node != "workstation") {
        game_log(state, "Forge Metal at the Workstation.");
        return false;
    }
    if (state.storage.stone < 1 || state.storage.scrap < 1) {
        game_log(state, "Need 1 Stone and 1 Scrap in Storage to craft 1 Metal!");
        return false;
    }
    
    player.energy -= cost;
    state.storage.stone -= 1;
    state.storage.scrap -= 1;
    state.storage.metal += 1;
    game_log(state, player.name + " forged 1 Metal from 1 Stone and 1 Scrap (" + string(cost) + " Energy spent)!");
    game_sfx(state, "forge");
    game_trigger_player_action(state, player, "craft", "+1 METAL FORGED", make_color_rgb(207, 216, 220));
    game_check_player_energy_depleted(state, player);
    return true;
}

/// @desc Rerolls what 3 weapon blueprints are displayed in the shop
function game_reroll_shop(state, player, is_free = false) {
    if (!is_free) {
        if (player.node != "shop") {
            game_log(state, "Must be at the Shop to reroll available weapons!");
            return false;
        }
        if (state.storage.gold < state.shop_reroll_cost) {
            game_log(state, "Need " + string(state.shop_reroll_cost) + " Gold to reroll shop! (You have " + string(state.storage.gold) + "g)");
            return false;
        }
        state.storage.gold -= state.shop_reroll_cost;
        state.rerolled_this_day = true;
        game_sfx(state, "reroll");
        game_log(state, player.name + " paid " + string(state.shop_reroll_cost) + " Gold to reroll the shop.");
    }
    
    // Cycle currently displayed cards into discard pile
    for (var i = 0; i < array_length(state.shop_available_items); i++) {
        var it = state.shop_available_items[i];
        if (!is_undefined(it)) {
            array_push(state.shop_discard, it);
        }
    }
    state.shop_available_items = [];
    
    // Deal 3 new cards from the shop deck
    for (var i = 0; i < 3; i++) {
        if (array_length(state.shop_deck) == 0) {
            if (array_length(state.shop_discard) > 0) {
                state.shop_deck = state.shop_discard;
                state.shop_discard = [];
                for (var d = array_length(state.shop_deck) - 1; d > 0; d--) {
                    var j = irandom(d);
                    var tmp = state.shop_deck[d];
                    state.shop_deck[d] = state.shop_deck[j];
                    state.shop_deck[j] = tmp;
                }
            } else {
                state.shop_deck = game_create_shop_deck();
            }
        }
        if (array_length(state.shop_deck) > 0) {
            array_push(state.shop_available_items, array_pop(state.shop_deck));
        }
    }
    return true;
}

function game_player_buy_blueprint(state, player, slot_or_item) {
    var cost = (variable_struct_exists(player, "character") && player.character.id == "scout") ? 2 : 1;
    if (player.energy < cost) {
        game_log(state, "Need " + string(cost) + " Energy to buy blueprint!");
        return false;
    }
    if (player.node != "shop") {
        game_log(state, "Must be at the Shop to purchase blueprints!");
        return false;
    }
    
    var slot = -1;
    var item = undefined;
    if (is_real(slot_or_item)) {
        if (slot_or_item >= 0 && slot_or_item < array_length(state.shop_available_items)) {
            slot = slot_or_item;
            item = state.shop_available_items[slot];
        } else if (slot_or_item >= 0 && slot_or_item < array_length(state.shop_catalog)) {
            var cat_item = state.shop_catalog[slot_or_item];
            for (var s = 0; s < array_length(state.shop_available_items); s++) {
                if (!is_undefined(state.shop_available_items[s]) && state.shop_available_items[s].id == cat_item.id) {
                    slot = s;
                    item = state.shop_available_items[s];
                    break;
                }
            }
        }
    } else if (is_struct(slot_or_item)) {
        item = slot_or_item;
        for (var s = 0; s < array_length(state.shop_available_items); s++) {
            if (state.shop_available_items[s] == item) {
                slot = s;
                break;
            }
        }
    }
    
    if (is_undefined(item)) {
        game_log(state, "Blueprint is no longer available in the shop!");
        return false;
    }
    if (state.storage.gold < item.cost_gold) {
        game_log(state, "Not enough Gold! (Requires " + string(item.cost_gold) + " Gold)");
        return false;
    }
    
    // Deduct cost
    player.energy -= cost;
    state.storage.gold -= item.cost_gold;
    
    // Add blueprint to inventory
    array_push(state.blueprints, {
        catalog_id: item.id,
        name: item.name,
        hp: item.hp,
        damage: item.damage,
        cost_res: item.cost_res,
        ability: item.ability,
        target_count: item.target_count,
        splash_count: item[$ "splash_count"] ?? 0,
        splash_dmg: item[$ "splash_dmg"] ?? 0
    });
    
    game_log(state, player.name + " bought the " + item.name + " Blueprint (" + string(item.cost_gold) + "g)! Bring it to the Workstation to forge and mount it.");
    game_sfx(state, "buy");
    game_trigger_player_action(state, player, "trade", "BOUGHT " + string_upper(item.name), make_color_rgb(255, 215, 0));
    
    // If deck is empty, reshuffle discard pile or create fresh deck
    if (slot >= 0) {
        if (array_length(state.shop_deck) == 0) {
            if (array_length(state.shop_discard) > 0) {
                state.shop_deck = state.shop_discard;
                state.shop_discard = [];
                for (var d = array_length(state.shop_deck) - 1; d > 0; d--) {
                    var j = irandom(d);
                    var tmp = state.shop_deck[d];
                    state.shop_deck[d] = state.shop_deck[j];
                    state.shop_deck[j] = tmp;
                }
                game_log(state, "Shop blueprint deck reshuffled!");
            } else {
                state.shop_deck = game_create_shop_deck();
            }
        }
        
        // Immediately draw a new card from top of shop_deck to take its place
        if (array_length(state.shop_deck) > 0) {
            var new_card = array_pop(state.shop_deck);
            state.shop_available_items[slot] = new_card;
            game_log(state, "A new blueprint appeared in the shop: " + new_card.name + " (" + string(new_card.cost_gold) + "g)!");
        } else {
            state.shop_available_items[slot] = undefined;
        }
    }
    
    game_check_player_energy_depleted(state, player);
    return true;
}

function game_player_craft_blueprint(state, player, bp_idx, target_tower_idx) {
    var cost = (variable_struct_exists(player, "character") && player.character.id == "scout") ? 2 : 1;
    if (player.energy < cost) {
        game_log(state, "Need " + string(cost) + " Energy to forge defense!");
        return false;
    }
    if (player.node != "workstation") {
        game_log(state, "Must be at the Workstation area to forge defenses!");
        return false;
    }
    if (bp_idx < 0 || bp_idx >= array_length(state.blueprints)) {
        game_log(state, "Invalid blueprint selection!");
        return false;
    }
    
    target_tower_idx = clamp(target_tower_idx, 0, 3);
    var tower = state.towers[target_tower_idx];
    if (!tower.alive) {
        game_log(state, tower.name + " is destroyed and cannot mount weapons!");
        return false;
    }
    
    var bp = state.blueprints[bp_idx];
    var occupied = !is_undefined(tower.weapon) && tower.weapon.alive && tower.weapon.hp > 0;
    // The same blueprint on the same weapon upgrades it; anything else has to be demolished first
    var upgrading = occupied && game_weapon_can_upgrade(tower.weapon, bp);
    if (occupied && !upgrading) {
        if (tower.weapon.catalog_id == bp.catalog_id && (bp[$ "starter"] ?? false)) game_log(state, "The " + bp.name + " can't be upgraded.");
        else if (tower.weapon.catalog_id == bp.catalog_id) game_log(state, tower.weapon.name + " on " + tower.name + " is already upgraded.");
        else game_log(state, tower.name + " already has an active " + tower.weapon.name + "! Travel to " + tower.name + " to demolish it first.");
        return false;
    }

    // Check required resources in storage
    var reqs = variable_struct_get_names(bp.cost_res);
    for (var i = 0; i < array_length(reqs); i++) {
        var r = reqs[i];
        if (state.storage[$ r] < bp.cost_res[$ r]) {
            game_log(state, "Missing resources to forge " + bp.name + "! Needs " + string(bp.cost_res[$ r]) + " " + r + " in storage.");
            return false;
        }
    }
    
    // Deduct resources & energy
    player.energy -= cost;
    for (var i = 0; i < array_length(reqs); i++) {
        var r = reqs[i];
        state.storage[$ r] -= bp.cost_res[$ r];
    }
    
    if (upgrading) {
        game_weapon_upgrade(tower.weapon);
        array_delete(state.blueprints, bp_idx, 1);
        game_log(state, player.name + " upgraded the weapon on " + tower.name + " to " + tower.weapon.name + " (" + string(tower.weapon.max_hp) + " HP" + ((tower.weapon.damage > 0) ? (", " + string(tower.weapon.damage) + " damage") : "") + ")!");
        game_sfx(state, "forge");
        game_trigger_player_action(state, player, "forge", "UPGRADED " + string_upper(tower.weapon.name), make_color_rgb(255, 214, 90));
        game_check_player_energy_depleted(state, player);
        return true;
    }

    // Build and mount weapon
    var new_w = {
        catalog_id: bp.catalog_id,
        name: bp.name,
        hp: bp.hp,
        max_hp: bp.hp,
        damage: bp.damage,
        bonus_damage: 0,
        ability: bp.ability,
        target_count: bp.target_count,
        splash_count: bp.splash_count,
        splash_dmg: bp.splash_dmg,
        cooldown: 0,
        cost_res: bp.cost_res,
        power_gem_used: false,
        disabled: false,
        stationed_tower: target_tower_idx,
        alive: true
    };
    
    tower.weapon = new_w;
    tower.manual_cooldown = 0;
    tower.manual_powers_this_turn = 0;
    array_push(state.weapons, new_w);
    
    // Remove the forged blueprint
    if (!(bp[$ "starter"] ?? false)) array_delete(state.blueprints, bp_idx, 1); // the starter blueprint is never used up
    
    game_log(state, player.name + " forged " + bp.name + " at the Workstation and mounted it to " + tower.name + "!");
    game_sfx(state, "forge");
    game_trigger_player_action(state, player, "forge", "MOUNTED " + string_upper(bp.name), make_color_rgb(100, 230, 255));
    game_check_player_energy_depleted(state, player);
    return true;
}

/// @desc A mounted weapon can be upgraded once, with a second copy of its own blueprint.
/// The starter weapon can't be: its blueprint is never used up, so upgrades would be almost free.
function game_weapon_can_upgrade(w, bp) {
    if (bp[$ "starter"] ?? false) return false;
return !is_undefined(w) && w.alive && w.hp > 0 && w.catalog_id == bp.catalog_id && !(w[$ "upgraded"] ?? false);
}

/// @desc Upgrade: +50% max health (fully repaired) and double damage. Its refund covers both sets of materials.
function game_weapon_upgrade(w) {
    w.upgraded = true;
    w.name += " II";
    w.max_hp = ceil(w.max_hp * 1.5);
    w.hp = w.max_hp;
    w.damage *= 2;
    w.splash_dmg = (w[$ "splash_dmg"] ?? 0) * 2;
    var paid = {};
    var keys = variable_struct_get_names(w.cost_res);
    for (var k = 0; k < array_length(keys); k++) paid[$ keys[k]] = w.cost_res[$ keys[k]] * 2;
    w.cost_res = paid;
    if (w.catalog_id == "plasma_mortar") w.ability = "Deals " + string(w.damage) + " damage to its target and lobs 6 damage onto the aliens on either side.";
    if (w.catalog_id == "gatling_gun") w.ability = string_replace(w.ability, "5 shots of 1 damage", "5 shots of 2 damage");
}

/// @desc What repairing a mounted weapon will use: { res, heal } (res is "" when storage has none of its materials).
/// Common materials go first so Crystals and Power Gems aren't wasted on a patch-up.
function game_weapon_repair_plan(state, player, w) {
    var order = ["wood", "scrap", "stone", "metal", "crystals", "power_gem"];
    var pick = "";
    for (var i = 0; i < array_length(order); i++) {
        if (variable_struct_exists(w.cost_res, order[i]) && state.storage[$ order[i]] >= 1) { pick = order[i]; break; }
    }
    var eng = (variable_struct_exists(player, "character") && player.character.id == "engineer") ? 1 : 0;
    return { res: pick, heal: min(2 + eng, w.max_hp - w.hp) };
}

/// @desc Materials returned when a mounted weapon is demolished: 75% of its forge cost at full health, scaled by its health
function game_demolish_refund(w) {
    var res = {};
    if (is_undefined(w) || is_undefined(w[$ "cost_res"])) return res;
    var pct = 0.75 * clamp(w.hp / max(1, w.max_hp), 0, 1);
    var keys = variable_struct_get_names(w.cost_res);
    for (var k = 0; k < array_length(keys); k++) {
        var amt = floor(w.cost_res[$ keys[k]] * pct + 0.5);
        if (amt > 0) res[$ keys[k]] = amt;
    }
    return res;
}

function game_res_name(key) {
    var names = { wood: "Wood", scrap: "Scrap", stone: "Stone", metal: "Metal", crystals: "Crystal", power_gem: "Power Gem", gold: "Gold" };
    return names[$ key] ?? key;
}

/// @desc "2 Metal, 1 Scrap" style list of a resource struct
function game_res_list_string(res) {
    var names = { wood: "Wood", scrap: "Scrap", stone: "Stone", metal: "Metal", crystals: "Crystals", power_gem: "Power Gem" };
    var keys = variable_struct_get_names(res);
    array_sort(keys, true);
    var out = "";
    for (var k = 0; k < array_length(keys); k++) {
        out += ((out == "") ? "" : ", ") + string(res[$ keys[k]]) + " " + (names[$ keys[k]] ?? keys[k]);
    }
    return (out == "") ? "nothing" : out;
}

/// @desc Demolishes the weapon on the operative's tower and returns part of its materials (see game_demolish_refund)
function game_player_dismantle_weapon(state, player, tower_idx) {
    var cost = (variable_struct_exists(player, "character") && player.character.id == "scout") ? 2 : 1;
    if (player.energy < cost) {
        game_log(state, "Need " + string(cost) + " Energy to demolish a weapon!");
        return false;
    }
    if (player.node != ("tower_" + string(tower_idx + 1))) {
        game_log(state, "Must be stationed at Tower " + string(tower_idx + 1) + " to demolish its weapon!");
        return false;
    }

    var tower = state.towers[tower_idx];
    if (is_undefined(tower.weapon) || !tower.weapon.alive || tower.weapon.hp <= 0) {
        game_log(state, "No active weapon to demolish at " + tower.name + "!");
        return false;
    }

    var old_w = tower.weapon;
    var refund = game_demolish_refund(old_w);
    var pct = round(75 * clamp(old_w.hp / max(1, old_w.max_hp), 0, 1));
    old_w.alive = false;
    tower.weapon = undefined;
    tower.manual_cooldown = 0;
    tower.manual_powers_this_turn = 0;

    for (var wi = array_length(state.weapons) - 1; wi >= 0; wi--) {
        if (state.weapons[wi] == old_w) {
            array_delete(state.weapons, wi, 1);
            break;
        }
    }

    var rk = variable_struct_get_names(refund);
    var total = 0;
    for (var k = 0; k < array_length(rk); k++) {
        state.storage[$ rk[k]] = (state.storage[$ rk[k]] ?? 0) + refund[$ rk[k]];
        total += refund[$ rk[k]];
    }
    player.energy -= cost;

    game_log(state, player.name + " demolished the " + old_w.name + " at " + tower.name + " and salvaged " + game_res_list_string(refund) + " (" + string(pct) + "% of its materials). The hardpoint is free!");
    game_sfx(state, "demolish");
    game_trigger_player_action(state, player, "dismantle", "+" + string(total) + " SALVAGED", make_color_rgb(255, 170, 120));
    game_check_player_energy_depleted(state, player);
    return true;
}

function game_player_buy_weapon(state, player, catalog_idx, target_tower_idx) {
    return game_player_buy_blueprint(state, player, catalog_idx);
}

function game_player_repair_tower(state, player, tower_idx, type) {
    var cost = (variable_struct_exists(player, "character") && player.character.id == "scout") ? 2 : 1;
    if (player.energy < cost) {
        game_log(state, "Need " + string(cost) + " Energy to repair!");
        return false;
    }
    if (player.node != "workstation") {
        game_log(state, "Base repairs can only be conducted at the Workstation area!");
        return false;
    }
    
    var tower = state.towers[tower_idx];
    if (!tower.alive || tower.hp <= 0) {
        game_log(state, tower.name + " is destroyed and cannot be repaired!");
        return false;
    }
    if (tower.hp >= tower.max_hp) {
        game_log(state, tower.name + " is already at full health!");
        return false;
    }
    
    var rep_bonus = (variable_struct_exists(player, "character") && player.character.id == "engineer") ? 1 : 0;
    
    if (type == "stone_wood") {
        if (state.storage.stone < 1 || state.storage.wood < 1) {
            game_log(state, "Requires 1 Stone and 1 Wood in Storage!");
            return false;
        }
        state.storage.stone -= 1;
        state.storage.wood -= 1;
        tower.hp = min(tower.max_hp, tower.hp + 1 + rep_bonus);
        player.energy -= cost;
        game_log(state, player.name + " repaired " + tower.name + " (+" + string(1 + rep_bonus) + " HP).");
        game_sfx(state, "repair");
        game_trigger_player_action(state, player, "repair", "+" + string(1 + rep_bonus) + " HP (" + tower.name + ")", make_color_rgb(76, 175, 80));
        game_check_player_energy_depleted(state, player);
        return true;
    }
    else if (type == "metal_or_scrap_stone") {
        if (state.storage.metal >= 1) {
            state.storage.metal -= 1;
        } else if (state.storage.scrap >= 1 && state.storage.stone >= 1) {
            state.storage.scrap -= 1;
            state.storage.stone -= 1;
        } else {
            game_log(state, "Requires 1 Metal OR (1 Scrap + 1 Stone) in Storage!");
            return false;
        }
        tower.hp = min(tower.max_hp, tower.hp + 3 + rep_bonus);
        player.energy -= cost;
        game_log(state, player.name + " fortified " + tower.name + " (+" + string(3 + rep_bonus) + " HP).");
        game_sfx(state, "repair");
        game_trigger_player_action(state, player, "repair", "+" + string(3 + rep_bonus) + " HP (" + tower.name + ")", make_color_rgb(0, 229, 255));
        game_check_player_energy_depleted(state, player);
        return true;
    }
    
    return false;
}

function game_player_repair_weapon(state, player, weapon_idx, method, res_choice) {
    var cost = (variable_struct_exists(player, "character") && player.character.id == "scout") ? 2 : 1;
    if (player.energy < cost) {
        game_log(state, "Need " + string(cost) + " Energy to repair!");
        return false;
    }
    if (player.node != "workstation") {
        game_log(state, "Weapon repairs can only be conducted at the Workstation area!");
        return false;
    }
    if (weapon_idx < 0 || weapon_idx >= array_length(state.weapons)) return false;
    var w = state.weapons[weapon_idx];
    if (!w.alive || w.hp <= 0) {
        game_log(state, w.name + " is destroyed!");
        return false;
    }
    if (w.hp >= w.max_hp) {
        game_log(state, w.name + " is already at full health!");
        return false;
    }
    
    var rep_bonus = (variable_struct_exists(player, "character") && player.character.id == "engineer") ? 1 : 0;
    
    if (method == "recipe_resource") {
        if (!variable_struct_exists(w.cost_res, res_choice) || state.storage[$ res_choice] < 1) {
            game_log(state, "Requires 1 " + res_choice + " from its blueprint!");
            return false;
        }
        state.storage[$ res_choice] -= 1;
        w.hp = min(w.max_hp, w.hp + 2 + rep_bonus);
        player.energy -= cost;
        game_log(state, player.name + " repaired " + w.name + " with 1 " + game_res_name(res_choice) + " (+" + string(2 + rep_bonus) + " HP).");
        game_sfx(state, "repair");
        game_trigger_player_action(state, player, "repair", "+" + string(2 + rep_bonus) + " HP (" + w.name + ")", make_color_rgb(76, 175, 80));
        game_check_player_energy_depleted(state, player);
        return true;
    }
    else if (method == "crystal") {
        if (!variable_struct_exists(w.cost_res, "crystals")) {
            game_log(state, w.name + " does not use Crystals in its blueprint!");
            return false;
        }
        if (state.storage.crystals < 1) {
            game_log(state, "Requires 1 Crystal in Storage!");
            return false;
        }
        state.storage.crystals -= 1;
        w.hp = min(w.max_hp, w.hp + 4 + rep_bonus);
        player.energy -= cost;
        game_log(state, player.name + " infused " + w.name + " with Crystal (+" + string(4 + rep_bonus) + " HP).");
        game_sfx(state, "repair");
        game_trigger_player_action(state, player, "repair", "+" + string(4 + rep_bonus) + " HP (" + w.name + ")", make_color_rgb(224, 64, 251));
        game_check_player_energy_depleted(state, player);
        return true;
    }
    else if (method == "power_gem") {
        if (w.power_gem_used) {
            game_log(state, "A Power Gem has already been used on " + w.name + "!");
            return false;
        }
        if (state.storage.power_gem < 1) {
            game_log(state, "Requires 1 Power Gem in Storage!");
            return false;
        }
        state.storage.power_gem -= 1;
        w.hp = w.max_hp;
        w.power_gem_used = true;
        player.energy -= cost;
        game_log(state, player.name + " restored " + w.name + " to FULL HEALTH with a Power Gem!");
        game_sfx(state, "repair");
        game_trigger_player_action(state, player, "repair", "FULL REPAIR (" + w.name + ")", make_color_rgb(255, 215, 0));
        game_check_player_energy_depleted(state, player);
        return true;
    }
    
    return false;
}

function game_player_town_trade(state, player, res_type, amount) {
    var cost = (variable_struct_exists(player, "character") && player.character.id == "scout") ? 2 : 1;
    if (player.energy < cost) {
        game_log(state, "Need " + string(cost) + " Energy to trade in Town!");
        return false;
    }
    if (player.node != "town") {
        game_log(state, "Must be at Town to trade!");
        return false;
    }
    
    amount = clamp(amount, 1, 3);
    if (state.storage[$ res_type] < amount) {
        game_log(state, "Not enough " + res_type + " in storage to sell!");
        return false;
    }
    
    state.storage[$ res_type] -= amount;
    player.energy -= cost;
    
    var res_defs = game_get_resource_definitions();
    var base_val = res_defs[$ res_type].sell_value;
    var favor = state.town_favors[state.active_town_favor];
    var bonus = (favor.resource == res_type) ? favor.bonus_gold : 0;
    var total_gold = (base_val + bonus) * amount;
    
    state.storage.gold += total_gold;
    var bonus_str = (bonus > 0) ? (" (+" + string(bonus * amount) + " Favor Bonus!)") : "";
    game_log(state, player.name + " sold " + string(amount) + " " + res_type + " for " + string(total_gold) + " Gold" + bonus_str + " (" + string(cost) + " Energy spent).");
    game_sfx(state, "sell");
    game_trigger_player_action(state, player, "trade", "+" + string(total_gold) + " GOLD", make_color_rgb(255, 215, 0));
    game_check_player_energy_depleted(state, player);
    return true;
}

/// @desc Shots a weapon fires when powered (same as in the defense phase): Turret 2, Flamethrower 3, others 1
function game_weapon_shots(w) {
    switch (w.catalog_id) {
        case "turret": return 2;
        case "flamethrower": return 3;
        case "gatling_gun": return 5;
    }
    return 1;
}

/// @desc Fires the tower weapon the operative stands on.
/// targets: array of alien uids, one per shot (the last pick repeats if there are fewer picks than shots),
/// or a single active-zone index (legacy). The Tesla ignores picks and hits every alien.
function game_player_manual_fire(state, player, targets) {
    var cur_tower_idx = game_player_tower_idx(player);
    if (cur_tower_idx < 0) {
        game_log(state, "Move onto Tower 1, 2, 3, or 4 to fire its mounted weapon!");
        return false;
    }
    var tower = state.towers[cur_tower_idx];
    if (is_undefined(tower.weapon) || !tower.weapon.alive || tower.weapon.hp <= 0) {
        game_log(state, tower.name + " has no mounted defense weapon!");
        return false;
    }
    var w = tower.weapon;
    if (w.damage <= 0) {
        game_log(state, w.name + " is a support structure and cannot directly fire!");
        return false;
    }
    if (tower.manual_cooldown > 0) {
        game_log(state, tower.name + "'s " + w.name + " is cooling down (" + string(tower.manual_cooldown) + " day(s) remaining)!");
        return false;
    }
    var cost = game_fire_cost(state, player, w);
    if (player.energy < cost) {
        game_log(state, "Need " + string(cost) + " Energy to fire " + w.name + "!");
        return false;
    }
    if (array_length(state.active_zone) == 0) {
        game_log(state, "No active aliens to attack!");
        return false;
    }

    // Resolve the picks into alien uids
    var uids = [];
    if (is_array(targets)) {
        for (var i = 0; i < array_length(targets); i++) array_push(uids, real(targets[i]));
    } else if (is_real(targets) && targets >= 0 && targets < array_length(state.active_zone)) {
        array_push(uids, state.active_zone[targets].uid);
    }
    if (array_length(uids) == 0 && w.catalog_id != "tesla") {
        game_log(state, "Pick an alien to fire at.");
        return false;
    }

    player.energy -= cost;
    w.bonus_damage = game_overcharge_bonus(state);
    if (w.catalog_id == "tesla") {
        for (var a = 0; a < array_length(state.active_zone); a++) {
            var tgt = state.active_zone[a];
            if (!tgt.alive) continue;
            var d = w.damage + w.bonus_damage;
            if (tgt.vulnerable) d += 1;
            if (tgt.catalog_id == "armorback") d = max(1, d - 1);
            if (tgt.catalog_id == "apex_predator") d = min(10, d);
            tgt.hp -= d;
            tgt.tesla_weakened = true;
            game_fx(state, { k: "dmg", x: 960, y: 260, t: "-" + string(d), c: make_color_rgb(180, 255, 255), uid: tgt.uid, big: false });
            if (tgt.hp <= 0) game_alien_kill(state, a, w, "");
        }
        for (var a = array_length(state.active_zone) - 1; a >= 0; a--) if (!state.active_zone[a].alive) array_delete(state.active_zone, a, 1);
        game_log(state, "Tesla discharge hit every alien at the walls!");
    } else {
        var shots = game_weapon_shots(w);
        for (var s = 0; s < shots; s++) {
            if (array_length(state.active_zone) == 0) break;
            var want = uids[min(s, array_length(uids) - 1)];
            var idx = -1;
            for (var a = 0; a < array_length(state.active_zone); a++) if (state.active_zone[a].uid == want) { idx = a; break; }
            if (idx < 0) idx = 0; // picked alien already died: the shot goes to the next alien in line
            game_apply_weapon_damage(state, w, idx);
        }
    }
    tower.manual_powers_this_turn += 1;
    game_log(state, player.name + " powered " + w.name + " at " + tower.name + " (" + string(cost) + " Energy, powered " + string(tower.manual_powers_this_turn) + "x - " + string(tower.manual_powers_this_turn) + "-day cooldown next round).");
    game_sfx(state, (w.catalog_id == "tesla") ? "zap" : ("fire_" + w.catalog_id));
    game_trigger_player_action(state, player, "fire", "WEAPON FIRED!", make_color_rgb(255, 170, 0));
    game_check_player_energy_depleted(state, player);
    return true;
}

function game_spawn_alien(state, catalog_id, zone_name) {
    var cat = state.alien_catalog[$ catalog_id];
    if (is_undefined(cat)) cat = state.alien_catalog.drone;
    
    var inst = {
        uid: state.alien_uid++,
        catalog_id: catalog_id,
        name: cat.name,
        tier: cat.tier,
        hp: cat.hp,
        max_hp: cat.hp,
        damage: cat.damage,
        ability: cat.ability,
        frozen: false,
        vulnerable: false,
        tesla_weakened: false,
        alive: true
    };
    
    if (zone_name == "active") {
        array_push(state.active_zone, inst);
    } else {
        array_push(state.spawn_zone, inst);
    }
    
    // Broodlord effect: draws two Tier 1 aliens
    if (catalog_id == "broodlord") {
        var t1_pool = game_get_alien_tier_pool(1);
        var bl1 = game_spawn_alien(state, t1_pool[irandom(array_length(t1_pool) - 1)], zone_name);
        var bl2 = game_spawn_alien(state, t1_pool[irandom(array_length(t1_pool) - 1)], zone_name);
        game_log(state, "Broodlord summoned two Tier 1 Aliens!");
        game_ability_fx(state, inst, "summon", "CALLS THE BROOD", make_color_rgb(220, 90, 255), [bl1.uid, bl2.uid], [], "summon", 25);
    }
    
    return inst;
}

function game_spawn_wave_for_round(state, rnum) {
    var wave_list = [];
    if (rnum <= array_length(state.waves)) {
        wave_list = state.waves[rnum - 1];
    } else {
        // Endless mode: procedural escalation
        var extra = rnum - array_length(state.waves);
        wave_list = [3, 3, 3];
        for (var i = 0; i < extra; i++) {
            array_push(wave_list, (i % 2 == 0) ? 2 : 3);
        }
    }
    
    for (var i = 0; i < array_length(wave_list); i++) {
        var tier = wave_list[i];
        var pool = game_get_alien_tier_pool(tier);
        var chosen_id = pool[irandom(array_length(pool) - 1)];
        game_spawn_alien(state, chosen_id, "spawn");
    }
}

/// @desc Checks if any alive Scout alien is present in the active zone
function game_has_active_scout(state) {
    if (!variable_struct_exists(state, "active_zone") || !is_array(state.active_zone)) return false;
    for (var i = 0; i < array_length(state.active_zone); i++) {
        if (state.active_zone[i].alive && state.active_zone[i].catalog_id == "scout") {
            return true;
        }
    }
    return false;
}

function game_apply_weapon_damage(state, w, target_idx) {
    if (target_idx < 0 || target_idx >= array_length(state.active_zone)) return;

    // Scout Priority Rule: if any Scout is present it must be targeted first
    if (game_has_active_scout(state) && state.active_zone[target_idx].catalog_id != "scout") {
        for (var i = 0; i < array_length(state.active_zone); i++) {
            if (state.active_zone[i].alive && state.active_zone[i].catalog_id == "scout") { target_idx = i; break; }
        }
    }

    var target = state.active_zone[target_idx];
    var dmg = w.damage + w.bonus_damage;
    if (target.vulnerable && w.catalog_id != "flamethrower") dmg += 1; // Burning: +1 from every OTHER weapon
    game_ability_fx_defense(state, target, dmg);
    if (target.catalog_id == "armorback") dmg = max(1, dmg - 1);    // Armorback plating
    if (target.catalog_id == "apex_predator") dmg = min(10, dmg);   // Apex cap

    var overkill = max(0, dmg - target.hp);
    target.hp -= dmg;
    game_log(state, w.name + " dealt " + string(dmg) + " dmg to " + target.name + "!");
    var d_anc = game_combat_alien_anchor(state, target_idx);
    game_fx(state, { k: "dmg", x: d_anc[0], y: d_anc[1] - 30, t: "-" + string(dmg), c: (target.hp <= 0) ? make_color_rgb(255, 220, 80) : c_white, uid: target.uid, big: (dmg >= 8) });

    if (w.catalog_id == "cryo_emitter") {
        target.frozen = true;
        game_log(state, target.name + " is FROZEN (deals 0 dmg on next attack)!");
    }
    if (w.catalog_id == "lazer_gun") {
        w.damage += 1;
        game_log(state, "Lazer Gun calibrated! Damage increased to " + string(w.damage) + ".");
    }
    if (w.catalog_id == "flamethrower") target.vulnerable = true;

    if (target.hp <= 0) game_alien_kill(state, target_idx, w, "");

    // Railgun: overkill is split between the nearest living aliens to the left and right.
    // If only one side has an alien, it takes all of it.
    if (w.catalog_id == "railgun" && overkill > 0) {
        var li = game_alien_neighbor(state, target_idx, -1);
        var ri = game_alien_neighbor(state, target_idx, 1);
        if (li >= 0 && ri >= 0) {
            var half_l = ceil(overkill / 2);
            game_log(state, "Railgun overkill pierces both ways (" + string(half_l) + " / " + string(overkill - half_l) + ")!");
            game_damage_alien(state, li, half_l, w, target_idx, "beam", make_color_rgb(0, 229, 255));
            game_damage_alien(state, ri, overkill - half_l, w, target_idx, "beam", make_color_rgb(0, 229, 255));
        } else if (li >= 0 || ri >= 0) {
            var one = (li >= 0) ? li : ri;
            game_log(state, "Railgun overkill funnels " + string(overkill) + " dmg into the next alien!");
            game_damage_alien(state, one, overkill, w, target_idx, "beam", make_color_rgb(0, 229, 255));
        }
    }

    // Plasma Mortar: 3 splash damage to two more aliens, nearest neighbours first
    if (w.catalog_id == "plasma_mortar") {
        var picks = [];
        var l1 = game_alien_neighbor(state, target_idx, -1);
        var r1 = game_alien_neighbor(state, target_idx, 1);
        if (l1 >= 0) array_push(picks, l1);
        if (r1 >= 0) array_push(picks, r1);
        if (array_length(picks) < 2 && l1 >= 0) { var l2 = game_alien_neighbor(state, l1, -1); if (l2 >= 0) array_push(picks, l2); }
        if (array_length(picks) < 2 && r1 >= 0) { var r2 = game_alien_neighbor(state, r1, 1); if (r2 >= 0) array_push(picks, r2); }
        for (var s = 0; s < array_length(picks); s++) {
            game_damage_alien(state, picks[s], 3 * ((w[$ "upgraded"] ?? false) ? 2 : 1), w, target_idx, "lob", make_color_rgb(210, 60, 255));
        }
    }

    // Clean dead aliens from the active zone
    for (var i = array_length(state.active_zone) - 1; i >= 0; i--) {
        if (!state.active_zone[i].alive) array_delete(state.active_zone, i, 1);
    }
}

/// @desc Nearest living alien to the left (dir -1) or right (dir 1) of an index, or -1
function game_alien_neighbor(state, idx, dir) {
    var i = idx + dir;
    while (i >= 0 && i < array_length(state.active_zone)) {
        if (state.active_zone[i].alive && state.active_zone[i].hp > 0) return i;
        i += dir;
    }
    return -1;
}

/// @desc Secondary damage (splash / pierce) with a visible arc from the source alien
function game_damage_alien(state, idx, dmg, w, from_idx, arc_style, arc_col) {
    if (idx < 0 || idx >= array_length(state.active_zone) || dmg <= 0) return;
    var al = state.active_zone[idx];
    if (!al.alive) return;
    if (al.vulnerable && w.catalog_id != "flamethrower") dmg += 1; // Burning: +1 from other weapons, spread damage included
    game_ability_fx_defense(state, al, dmg);
    if (al.catalog_id == "armorback") dmg = max(1, dmg - 1);
    if (al.catalog_id == "apex_predator") dmg = min(10, dmg);
    var a0 = game_combat_alien_anchor(state, from_idx);
    var a1 = game_combat_alien_anchor(state, idx);
    game_fx(state, { k: "arc", x1: a0[0], y1: a0[1], x2: a1[0], y2: a1[1], c: arc_col, s: arc_style, u1: (from_idx < array_length(state.active_zone)) ? state.active_zone[from_idx].uid : -1, u2: al.uid });
    al.hp -= dmg;
    game_fx(state, { k: "dmg", x: a1[0], y: a1[1] - 30, t: "-" + string(dmg), c: arc_col, uid: al.uid, big: false });
    game_fx(state, { k: "impact", x: a1[0], y: a1[1], o: "player", s: w.catalog_id, uid: al.uid });
    game_log(state, w.name + " " + ((arc_style == "beam") ? "pierce" : "splash") + " dealt " + string(dmg) + " dmg to " + al.name + "! (HP: " + string(max(0, al.hp)) + "/" + string(al.max_hp) + ")");
    if (al.hp <= 0) game_alien_kill(state, idx, w, "");
}

/// @desc Marks an alien dead, plays its death animation everywhere, applies on-death abilities
function game_alien_kill(state, idx, killer_weapon, cause) {
    var al = state.active_zone[idx];
    if (!al.alive) return;
    al.alive = false;
    al.hp = min(al.hp, 0);
    var anc = game_combat_alien_anchor(state, idx);
    game_fx(state, { k: "death", uid: al.uid, cat: al.catalog_id, tier: al.tier, x: anc[0], y: anc[1], name: al.name, mh: al.max_hp });
    game_log(state, al.name + " destroyed" + cause + "!");
    game_sfx(state, "kill");
    game_fx(state, { k: "shake", v: 6 });
    if (al.catalog_id == "saboteur" && !is_undefined(killer_weapon) && killer_weapon.alive) {
        killer_weapon.hp -= 2;
        game_log(state, "Saboteur death explosion dealt 2 dmg to " + killer_weapon.name + "!");
        for (var sb = 0; sb < 4; sb++) {
            if (state.towers[sb].weapon == killer_weapon) game_ability_fx(state, al, "sabotage", "SABOTAGE!", make_color_rgb(255, 150, 40), [], [sb], "tower_hit", 0, 2);
        }
        if (killer_weapon.hp <= 0) {
            killer_weapon.alive = false;
            game_log(state, killer_weapon.name + " was destroyed by Saboteur!");
        }
    }
}

/// @desc Spawns dynamic particle explosion and shockwave impact effect
function game_spawn_combat_impact_effect(state, ix, iy, origin, sub_id = "") {
    if (!variable_struct_exists(state, "combat_impact_effects") || !is_array(state.combat_impact_effects)) {
        state.combat_impact_effects = [];
    }
    
    var col = make_color_rgb(255, 170, 0);
    var rad = 38;
    var count = 14;
    
    if (origin == "player") {
        if (sub_id == "flamethrower") {
            col = make_color_rgb(255, 75, 20);
            rad = 42;
            count = 18;
        } else if (sub_id == "plasma_mortar") {
            col = make_color_rgb(210, 50, 255);
            rad = 48;
            count = 20;
        } else if (sub_id == "railgun") {
            col = make_color_rgb(0, 229, 255);
            rad = 44;
            count = 18;
        } else if (sub_id == "tesla") {
            col = make_color_rgb(180, 255, 255);
            rad = 40;
            count = 16;
        } else {
            // Turret / Default
            col = make_color_rgb(255, 215, 0);
            rad = 36;
            count = 14;
        }
    } else {
        // Alien impact
        if (sub_id == "acid_spitter") {
            col = make_color_rgb(57, 255, 20); // Neon green acid
            rad = 44;
            count = 18;
        } else if (sub_id == "goliath") {
            col = make_color_rgb(255, 50, 50); // Heavy crimson blast
            rad = 54;
            count = 22;
        } else if (sub_id == "drooper") {
            col = make_color_rgb(180, 50, 255); // Purple blast
            rad = 46;
            count = 18;
        } else {
            col = make_color_rgb(255, 150, 20); // Bio orange
            rad = 36;
            count = 14;
        }
    }
    
    var sparks = [];
    var spark_count = count + 6;
    for (var s = 0; s < spark_count; s++) {
        var ang = random(360);
        var spd = random_range(2.5, 9.0);
        array_push(sparks, {
            x: ix,
            y: iy,
            vx: lengthdir_x(spd, ang),
            vy: lengthdir_y(spd, ang),
            life: irandom_range(16, 28),
            max_life: 28,
            size: random_range(2.5, 5.5),
            color: col
        });
    }
    
    // Fireball blast core puffs
    var fireballs = [];
    var fb_count = 8;
    for (var f = 0; f < fb_count; f++) {
        var fb_ang = random(360);
        var fb_spd = random_range(0.8, 3.6);
        array_push(fireballs, {
            x: ix + lengthdir_x(random_range(0, 10), fb_ang),
            y: iy + lengthdir_y(random_range(0, 10), fb_ang),
            vx: lengthdir_x(fb_spd, fb_ang),
            vy: lengthdir_y(fb_spd, fb_ang),
            radius: random_range(10, 18),
            grow_rate: random_range(0.7, 1.3),
            life: irandom_range(16, 26),
            max_life: 26,
            color: col
        });
    }
    
    // Upward-drifting smoke puffs
    var smoke = [];
    var sm_count = 10;
    for (var sm_i = 0; sm_i < sm_count; sm_i++) {
        array_push(smoke, {
            x: ix + random_range(-14, 14),
            y: iy + random_range(-10, 10),
            vx: random_range(-0.9, 0.9),
            vy: random_range(-0.8, -2.4),
            radius: random_range(10, 16),
            grow_rate: random_range(0.5, 0.9),
            life: irandom_range(26, 42),
            max_life: 42,
            color: make_color_rgb(45, 48, 55)
        });
    }
    
    array_push(state.combat_impact_effects, {
        x: ix,
        y: iy,
        life: 0,
        max_life: 36,
        max_radius: rad * 1.5,
        color: col,
        sparks: sparks,
        fireballs: fireballs,
        smoke: smoke
    });
}

/// @desc Opens dedicated tactical combat modal with active aliens at top and 4 tower weapons at bottom
function game_start_weapons_attack_phase(state) {
    // Clean dead aliens first
    for (var i = array_length(state.active_zone) - 1; i >= 0; i--) {
        if (!state.active_zone[i].alive) {
            array_delete(state.active_zone, i, 1);
        }
    }
    
    // Skip the tactical combat UI menu if there are no aliens or towers attacking
    if (array_length(state.active_zone) == 0) {
        state.modal = undefined;
        if (state.phase != "game_over" && state.phase != "victory") {
            game_log(state, "No hostiles at the walls tonight - the squad rests.");
            game_advance_wave_phase(state);
        }
        return;
    }
    
    state.phase = "combat_weapons";
    state.combat_subphase = "player_weapons";
    state.modal = { type: "tactical_combat" };
    state.combat_projectiles = [];
    state.combat_player_projectiles = [];
    state.combat_concluded_reason = "";
    state.combat_conclude_btn_hover = false;
    state.alien_attack_idx = 0;
    state.alien_attack_delay = 0;
    
    game_log(state, "--- TACTICAL COMBAT DEFENSE PHASE ---");
    
    // Check EMP Weaver: disables highest damage weapon mounted on towers
    var has_emp = false;
    for (var i = 0; i < array_length(state.active_zone); i++) {
        if (state.active_zone[i].alive && state.active_zone[i].catalog_id == "emp_weaver") {
            has_emp = true;
            break;
        }
    }
    
    var highest_dmg = -1;
    var emp_tower_idx = -1;
    for (var t = 0; t < 4; t++) {
        var tw = state.towers[t];
        if (tw.alive && !is_undefined(tw.weapon)) {
            var w = tw.weapon;
            w.disabled = false;
            if (w.alive && w.damage > highest_dmg) {
                highest_dmg = w.damage;
                emp_tower_idx = t;
            }
        }
    }
    if (has_emp && emp_tower_idx >= 0) {
        state.towers[emp_tower_idx].weapon.disabled = true;
        game_log(state, "EMP Weaver disabled " + state.towers[emp_tower_idx].weapon.name + " on " + state.towers[emp_tower_idx].name + "!");
        for (var ew = 0; ew < array_length(state.active_zone); ew++) {
            if (state.active_zone[ew].alive && state.active_zone[ew].catalog_id == "emp_weaver") {
                game_ability_fx(state, state.active_zone[ew], "emp", "EMP PULSE", make_color_rgb(80, 220, 255), [], [emp_tower_idx], "emp", 30);
                break;
            }
        }
    }
    
    for (var t = 0; t < 4; t++) if (!is_undefined(state.towers[t].weapon)) state.towers[t].weapon.bonus_damage = 0;

    // Initialize 4 tower weapon slots
    state.tower_weapon_shots = [0, 0, 0, 0];
    state.tower_weapon_max_shots = [0, 0, 0, 0];
    state.tower_weapon_used = [true, true, true, true];
    state.combat_selected_tower = -1;
    state.combat_selected_weapon_idx = -1;
    state.combat_weapons_queue = [];
    
    var ready_wep_count = 0;
    for (var t = 0; t < 4; t++) {
        var tw = state.towers[t];
        if (tw.alive && !is_undefined(tw.weapon) && tw.weapon.alive && !tw.weapon.disabled && tw.weapon.damage > 0) {
            var w = tw.weapon;
            // Railgun cooldown check
            if (w.catalog_id == "railgun") {
                if (w.cooldown > 0) {
                    w.cooldown--;
                    game_log(state, "Railgun charging capacitor (ready next wave)...");
                    continue;
                } else {
                    w.cooldown = 1;
                }
            }
            
            var shots = game_weapon_shots(w);
            
            state.tower_weapon_shots[t] = shots;
            state.tower_weapon_max_shots[t] = shots;
            state.tower_weapon_used[t] = false;
            ready_wep_count++;
            
            if (state.combat_selected_tower == -1) {
                state.combat_selected_tower = t;
            }
        }
    }
    
    if (ready_wep_count == 0) {
        game_log(state, "No offensive mounted weapons ready to fire! Proceeding to Alien Attack Phase.");
        game_start_alien_attack_phase(state);
        return;
    }
    
    game_ability_fx_kind(state, "scout", "taunt", "SHOOT ME FIRST", make_color_rgb(255, 190, 60), 20);
    // Overcharge Pylons: nothing fires until the squad has picked which weapon each one boosts
    state.overcharge_left = min(game_overcharge_pylons(state), ready_wep_count);
    if (state.overcharge_left > 0) {
        state.combat_subphase = "overcharge_pick";
        state.combat_selected_tower = -1;
        game_log(state, "Overcharge Pylon ready: pick the weapon that gets +3 damage this combat!");
        return;
    }
    game_log(state, "Tactical Combat Active: Click a mounted weapon below, then target an alien above to attack!");
}

/// @desc Selects a ready tower weapon card
function game_combat_select_tower(state, tower_idx) {
    if (tower_idx < 0 || tower_idx >= 4) return;
    var tw = state.towers[tower_idx];
    if (tw.alive && !is_undefined(tw.weapon) && tw.weapon.alive && !state.tower_weapon_used[tower_idx]) {
        state.combat_selected_tower = tower_idx;
        game_sfx(state, "click");
    }
}

/// @desc Launches active selected tower weapon projectile at targeted alien in active zone
function game_combat_fire_tower_at_alien(state, target_idx) {
    if (state.phase != "combat_weapons" || state.combat_subphase != "player_weapons") return false;
    var t = state.combat_selected_tower;
    if (t < 0 || t >= 4) return false;
    if (state.tower_weapon_used[t] || state.tower_weapon_shots[t] <= 0) return false;
    if (target_idx < 0 || target_idx >= array_length(state.active_zone)) return false;
    
    // Scout Priority: if any scout is alive in active zone, players MUST target scout first!
    if (game_has_active_scout(state) && state.active_zone[target_idx].catalog_id != "scout") {
        game_log(state, "A Scout alien is alive - it must be destroyed before any other target!");
        game_ability_fx_kind(state, "scout", "taunt", "SHOOT ME FIRST", make_color_rgb(255, 190, 60));
        return false;
    }

    var w = state.towers[t].weapon;
    if (w.catalog_id == "tesla") return game_combat_discharge_tesla(state); // a Tesla always hits everything
    if (!game_volley_pay(state, t)) return false;
    var dmg = w.damage + w.bonus_damage;

    // Launch player projectile
    array_push(state.combat_player_projectiles, {
        tower_idx: t,
        target_idx: target_idx,
        target_uid: state.active_zone[target_idx].uid,
        weapon: w,
        damage: dmg,
        progress: 0.0,
        speed: (w.catalog_id == "gatling_gun") ? 0.085 : 0.045,
        catalog_id: w.catalog_id
    });
    
    state.tower_weapon_shots[t] -= 1;
    game_sfx(state, "fire_" + w.catalog_id);
    
    // Check if this weapon has depleted its shots this wave
    if (state.tower_weapon_shots[t] <= 0 && !is_undefined(state[$ "volley"])) {
        game_volley_salvo_done(state, t);
    } else if (state.tower_weapon_shots[t] <= 0) {
        state.tower_weapon_used[t] = true;

        // Auto-select next unused weapon tower
        var next_t = -1;
        for (var i = 0; i < 4; i++) {
            if (!state.tower_weapon_used[i]) {
                next_t = i;
                break;
            }
        }
        state.combat_selected_tower = next_t;
    }
    
    return true;
}

/// @desc Fires Tesla shockwave hitting all active aliens
function game_combat_discharge_tesla(state) {
    if (state.phase != "combat_weapons" || state.combat_subphase != "player_weapons") return false;
    var t = state.combat_selected_tower;
    if (t < 0 || t >= 4) return false;
    if (state.tower_weapon_used[t] || state.tower_weapon_shots[t] <= 0) return false;
    
    var tw = state.towers[t];
    if (is_undefined(tw.weapon) || tw.weapon.catalog_id != "tesla") return false;
    
    var w = tw.weapon;
    if (!game_volley_pay(state, t)) return false;
    game_log(state, "Tesla discharges electric shockwave hitting ALL aliens!");
    game_sfx(state, "zap");
    game_fx(state, { k: "shake", v: 9 });
    
    for (var a = 0; a < array_length(state.active_zone); a++) {
        var tgt = state.active_zone[a];
        var t_dmg = w.damage + w.bonus_damage;
        if (tgt.vulnerable) t_dmg += 1;
        game_ability_fx_defense(state, tgt, t_dmg);
        if (tgt.catalog_id == "armorback") t_dmg = max(1, t_dmg - 1);
        if (tgt.catalog_id == "apex_predator") t_dmg = min(10, t_dmg);
        tgt.hp -= t_dmg;
        tgt.tesla_weakened = true;
        if (tgt.hp <= 0) game_alien_kill(state, a, w, "");

        // Electric impact + damage number on each alien
        var anc = game_combat_alien_anchor(state, a);
        game_fx(state, { k: "impact", x: anc[0], y: anc[1], o: "player", s: "tesla" });
        game_fx(state, { k: "dmg", x: anc[0], y: anc[1] - 30, t: "-" + string(t_dmg), c: make_color_rgb(180, 255, 255), uid: tgt.uid, big: false });
    }
    for (var a = array_length(state.active_zone) - 1; a >= 0; a--) {
        if (!state.active_zone[a].alive) array_delete(state.active_zone, a, 1);
    }
    
    if (!is_undefined(state[$ "volley"])) {
        // Day-time volley: the shock stays on every alien until it attacks tonight
        game_volley_salvo_done(state, t);
        if (array_length(state.active_zone) == 0) {
            game_log(state, "Every alien at the walls is down!");
            state.tower_weapon_used[t] = true;
            state.combat_selected_tower = -1;
            state.volley_end_timer = 70;
        } else if (state.tower_weapon_used[t]) state.volley_end_timer = 90;
        return true;
    }
    state.tower_weapon_shots[t] = 0;
    state.tower_weapon_used[t] = true;

    // Auto-select next unused weapon tower
    var next_t = -1;
    for (var i = 0; i < 4; i++) {
        if (!state.tower_weapon_used[i]) {
            next_t = i;
            break;
        }
    }
    state.combat_selected_tower = next_t;
    
    // Check if all aliens eliminated
    if (array_length(state.active_zone) == 0) {
        game_log(state, "All active aliens eliminated! Base is secured.");
        state.combat_subphase = "combat_concluded";
        state.combat_concluded_reason = "aliens_eradicated";
        return true;
    }
    
    // Check if all weapons greyed out
    var all_greyed = true;
    for (var i = 0; i < 4; i++) {
        if (!state.tower_weapon_used[i]) all_greyed = false;
    }
    if (all_greyed) {
        game_log(state, "All mounted weapons have completed their attacks! Alien retaliation incoming!");
        game_start_alien_attack_phase(state);
        return true;
    }
    
    return true;
}

/// @desc Initiates alien retaliation phase with animated projectiles targeting base towers & weapons
function game_start_alien_attack_phase(state) {
    state.phase = "combat_aliens";
    state.combat_subphase = "alien_attacks";
    state.combat_selected_tower = -1;
    state.combat_projectiles = [];
    state.alien_attack_idx = 0;
    state.alien_attack_delay = 15;
    state.alien_intro_done = false;

    game_log(state, "--- ALIEN RETALIATION PHASE ---");
    game_popup(state, "INCOMING FIRE", "The swarm is attacking the walls - weapons on a tower absorb hits first.", make_color_rgb(255, 84, 84), 80);
    
    // Clean dead aliens
    for (var i = array_length(state.active_zone) - 1; i >= 0; i--) {
        if (!state.active_zone[i].alive) {
            array_delete(state.active_zone, i, 1);
        }
    }
    
    if (array_length(state.active_zone) == 0) {
        game_log(state, "All alien threats neutralized! Base is secure.");
        state.combat_subphase = "combat_concluded";
        state.combat_concluded_reason = "aliens_eradicated";
        return;
    }
}

/// @desc Spawns the projectile for the next attacking alien in queue
function game_spawn_next_alien_projectile(state) {
    // If all towers already destroyed, trigger game over immediately
    var any_alive_t = false;
    for (var t = 0; t < 4; t++) {
        if (state.towers[t].alive && state.towers[t].hp > 0) any_alive_t = true;
    }
    if (!any_alive_t) {
        state.phase = "game_over";
        state.modal = { type: "game_over" };
        game_log(state, "CRITICAL ALERT: All Base Towers have been destroyed! Humanity has fallen.");
        game_sfx(state, "defeat");
        return false;
    }
    
    // Check Screamer buff
    var screamer_count = 0;
    for (var i = 0; i < array_length(state.active_zone); i++) {
        if (state.active_zone[i].alive && state.active_zone[i].catalog_id == "screamer") {
            screamer_count++;
        }
    }
    
    while (state.alien_attack_idx < array_length(state.active_zone)) {
        var alien = state.active_zone[state.alien_attack_idx];
        if (!alien.alive) {
            state.alien_attack_idx++;
            continue;
        }
        
        // Frozen alien skips attack
        if (alien.frozen) {
            alien.frozen = false;
            game_log(state, alien.name + " was FROZEN and thawed out (0 damage dealt)!");
            game_ability_fx(state, alien, "thaw", "FROZEN - CAN'T ATTACK", make_color_rgb(150, 232, 255), [], [], "gather_crystal");
            state.alien_attack_idx++;
            continue;
        }
        
        // Alien Queen does not attack directly
        if (alien.catalog_id == "alien_queen") {
            state.alien_attack_idx++;
            continue;
        }
        
        // Calculate attack damage
        var atk_dmg = alien.damage;
        if (screamer_count > 0 && alien.catalog_id != "screamer") atk_dmg += screamer_count;
        if (alien.tesla_weakened) {
            atk_dmg = max(0, atk_dmg - 1);
            alien.tesla_weakened = false;
            game_ability_fx(state, alien, "weak", "SHOCKED  -1 ATK", make_color_rgb(180, 255, 255));
        }
        
        if (atk_dmg <= 0) {
            state.alien_attack_idx++;
            continue;
        }
        
        // Leech ability: heals 2 HP when attacking
        if (alien.catalog_id == "leech") {
            alien.hp += 2;
            game_log(state, "Leech drained life force! Healed to " + string(alien.hp) + " HP.");
            game_ability_fx(state, alien, "heal", "DRAIN  +2 HP", make_color_rgb(110, 240, 130), [], [], "drain", 0, 2);
        }
        
        // The Syphon: random player loses 1 energy on next turn
        if (alien.catalog_id == "the_syphon") {
            var rand_p = irandom(state.num_players - 1);
            state.players[rand_p].energy_penalty += 1;
            game_log(state, "The Syphon drained energy! " + state.players[rand_p].name + " has -1 Energy next turn.");
            game_ability_fx(state, alien, "syphon", state.players[rand_p].name + "  -1 ENERGY", make_color_rgb(255, 214, 60), [], [], "drain");
        }
        
        // Alive towers candidates
        var alive_towers = [];
        for (var t = 0; t < 4; t++) {
            if (state.towers[t].alive && state.towers[t].hp > 0) array_push(alive_towers, t);
        }
        if (array_length(alive_towers) == 0) {
            state.phase = "game_over";
            state.modal = { type: "game_over" };
            game_log(state, "CRITICAL ALERT: All Base Towers have been destroyed! Humanity has fallen.");
            game_sfx(state, "defeat");
            return false;
        }
        
        var cur_a_idx = state.alien_attack_idx;
        state.alien_attack_idx++;
        
        // Drooper hits all alive towers simultaneously!
        if (alien.catalog_id == "drooper") {
            game_log(state, "Drooper carpet bombs all Defense Sectors!");
            game_ability_fx(state, alien, "barrage", "CARPET BOMB", make_color_rgb(255, 150, 60), [], alive_towers);
            game_sfx(state, "alien");
            for (var d = 0; d < array_length(alive_towers); d++) {
                array_push(state.combat_projectiles, {
                    alien: alien,
                    alien_idx: cur_a_idx,
                    target_tower_idx: alive_towers[d],
                    damage: atk_dmg,
                    progress: 0.0,
                    speed: 0.0225,
                    is_acid_spitter: false,
                    skips_weapon: false
                });
            }
            return true;
        }
        
        // Standard single target selection
        var target_tower_idx = alive_towers[irandom(array_length(alive_towers) - 1)];
        game_sfx(state, "alien");
        
        array_push(state.combat_projectiles, {
            alien: alien,
            alien_idx: cur_a_idx,
            target_tower_idx: target_tower_idx,
            damage: atk_dmg,
            progress: 0.0,
            speed: 0.0225,
            is_acid_spitter: (alien.catalog_id == "acid_spitter"),
            skips_weapon: (alien.catalog_id == "goliath")
        });
        return true;
    }
    
    // No more aliens to attack
    return false;
}

/// @desc Applies projectile impact to target tower or mounted weapon (automated interception)
function game_apply_projectile_impact(state, p) {
    var target_tower = state.towers[p.target_tower_idx];
    if (!target_tower.alive || target_tower.hp <= 0) return;
    
    // Spawn impact burst effect on target tower/weapon
    var imp_x = (p.target_tower_idx < array_length(state.combat_tower_coords)) ? state.combat_tower_coords[p.target_tower_idx][0] : 960;
    var imp_y = (p.target_tower_idx < array_length(state.combat_tower_coords)) ? (state.combat_tower_coords[p.target_tower_idx][1] + 160) : 750;
    game_fx(state, { k: "impact", x: imp_x, y: imp_y, o: "alien", s: p.alien.catalog_id });
    game_fx(state, { k: "shake", v: 7 });
    game_fx(state, { k: "thit", t: p.target_tower_idx });
    game_fx(state, { k: "dmg", x: imp_x, y: imp_y - 70, t: "-" + string(p.damage), c: make_color_rgb(255, 110, 90), uid: -1, big: (p.damage >= 5) });
    
    var atk_dmg = p.damage;
    var alien = p.alien;
    
    // Shield Generator: absorbs damage meant for weapons or base
    var shield_idx = -1;
    for (var s = 0; s < array_length(state.weapons); s++) {
        if (state.weapons[s].alive && state.weapons[s].catalog_id == "shield_generator") {
            shield_idx = s;
            break;
        }
    }
    if (shield_idx >= 0) {
        var shield = state.weapons[shield_idx];
        shield.hp -= atk_dmg;
        game_log(state, "Shield Generator absorbed " + string(atk_dmg) + " dmg from " + alien.name + "!");
        game_sfx(state, "shield");
        if (shield.hp <= 0) {
            shield.alive = false;
            game_log(state, "Shield Generator OVERLOAD! Discharge deals 4 dmg to all aliens!");
            for (var a = 0; a < array_length(state.active_zone); a++) {
                if (!state.active_zone[a].alive) continue;
                state.active_zone[a].hp -= 4;
                if (state.active_zone[a].hp <= 0) game_alien_kill(state, a, undefined, " by the Shield discharge");
            }
        }
        return;
    }
    
    var twep = target_tower.weapon;
    var has_active_wep = (!is_undefined(twep) && twep.alive && twep.hp > 0);
    
    // Goliath Colossal ability: skips weapon, strikes tower directly
    if (p.skips_weapon && has_active_wep) {
        target_tower.hp = max(0, target_tower.hp - atk_dmg);
        game_ability_fx(state, alien, "smash", "COLOSSAL: WEAPON BYPASSED", make_color_rgb(255, 80, 70), [], [p.target_tower_idx]);
        game_log(state, alien.name + " bypassed the mounted " + twep.name + " (Colossal ability) and struck " + target_tower.name + " directly for " + string(atk_dmg) + " dmg! (HP: " + string(target_tower.hp) + "/" + string(target_tower.max_hp) + ")");
        game_sfx(state, "tower_hit");
        if (target_tower.hp <= 0) {
            target_tower.alive = false;
            game_log(state, target_tower.name + " DESTROYED!");
            game_sfx(state, "tower_down");
            game_fx(state, { k: "shake", v: 16 });
            if (!is_undefined(target_tower.weapon)) {
                target_tower.weapon.alive = false;
                target_tower.weapon = undefined;
            }
        }
        return;
    }
    
    // Mounted Weapon Interception: Weapon automatically tanks the blow to protect the tower!
    if (has_active_wep) {
        var wep_dmg = atk_dmg;
        if (p.is_acid_spitter) {
            wep_dmg *= 2; // Acid Spitter deals 2x damage against weapons!
            game_ability_fx(state, alien, "acid", "ACID  x2", make_color_rgb(150, 255, 60), [], [p.target_tower_idx], "drain");
            game_log(state, "! Acid Spitter projectile dealt double damage (" + string(wep_dmg) + " Dmg) to " + twep.name + " !");
        }
        
        twep.hp -= wep_dmg;
        game_log(state, twep.name + " on " + target_tower.name + " intercepted projectile for " + string(wep_dmg) + " dmg! (Weapon HP: " + string(max(0, twep.hp)) + "/" + string(twep.max_hp) + ")");
        game_sfx(state, "hit");
        
        if (twep.hp <= 0) {
            twep.alive = false;
            target_tower.weapon = undefined;
            game_log(state, twep.name + " on " + target_tower.name + " was destroyed in defense!");
        }
        return;
    }
    
    // Tower takes damage directly (no mounted weapon)
    target_tower.hp = max(0, target_tower.hp - atk_dmg);
    game_log(state, alien.name + " projectile struck " + target_tower.name + " for " + string(atk_dmg) + " dmg! (HP: " + string(target_tower.hp) + "/" + string(target_tower.max_hp) + ")");
    game_sfx(state, "tower_hit");
    if (target_tower.hp <= 0) {
        target_tower.alive = false;
        game_log(state, target_tower.name + " DESTROYED!");
            game_sfx(state, "tower_down");
            game_fx(state, { k: "shake", v: 16 });
        if (!is_undefined(target_tower.weapon)) {
            target_tower.weapon.alive = false;
            target_tower.weapon = undefined;
        }
    }
}

function game_advance_wave_phase(state) {
    game_log(state, "--- REGROUP & WAVE ADVANCE ---");
    var final_day = game_final_day(state);
    // Flamethrower vulnerability only lasts for the turn it was applied
    for (var v = 0; v < array_length(state.active_zone); v++) state.active_zone[v].vulnerable = false;

    // The Overcharge pick lasts one combat
for (var ov = 0; ov < array_length(state.weapons); ov++) state.weapons[ov].bonus_damage = 0;

    // Everything that reaches the walls today, for the morning warning
    var arrivals = [];
    var walls_before = array_length(state.active_zone);

    // 1. Hatchers spawn Hatchlings
    var n_before = array_length(state.active_zone);
    for (var i = 0; i < n_before; i++) {
        var hat = state.active_zone[i];
        if (hat.alive && hat.catalog_id == "hatcher") {
            var broods = hat[$ "broods"] ?? 0;
            var n_hatch = (broods == 0) ? 1 : 2; // its first day at the walls makes 1, every day after makes 2
            hat.broods = broods + 1;
            var hatched = [];
            for (var h = 0; h < n_hatch; h++) array_push(hatched, game_spawn_alien(state, "hatchling", "active").uid);
            game_ability_fx(state, hat, "hatch", (n_hatch == 1) ? "HATCHES 1" : "HATCHES 2", make_color_rgb(170, 230, 150), hatched, [], "hatch", 25);
            array_push(arrivals, (n_hatch == 1) ? "a Hatchling" : "2 Hatchlings");
            game_log(state, "Hatcher spawned " + ((n_hatch == 1) ? "a Hatchling" : "two Hatchlings") + " (2 HP, 1 Dmg)!");
        }
    }
    // 2. Alien Queen summons a T1 and a T2 alien with +3 HP
    n_before = array_length(state.active_zone);
    for (var i = 0; i < n_before; i++) {
        if (state.active_zone[i].alive && state.active_zone[i].catalog_id == "alien_queen") {
            var t1 = game_get_alien_tier_pool(1);
            var t2 = game_get_alien_tier_pool(2);
            var a1 = game_spawn_alien(state, t1[irandom(array_length(t1) - 1)], "active");
            var a2 = game_spawn_alien(state, t2[irandom(array_length(t2) - 1)], "active");
            a1.hp += 3; a1.max_hp += 3;
            a2.hp += 3; a2.max_hp += 3;
            array_push(arrivals, a1.name);
            array_push(arrivals, a2.name);
            game_log(state, "Alien Queen summoned elite reinforcements (+3 HP)!");
            game_ability_fx(state, state.active_zone[i], "summon", "SUMMONS", make_color_rgb(220, 90, 255), [a1.uid, a2.uid], [], "summon", 25, 3);
        }
    }
    // 3. Incoming wave reaches the walls (keep arrival order)
    for (var i = 0; i < array_length(state.spawn_zone); i++) {
        var al = state.spawn_zone[i];
        array_push(state.active_zone, al);
        array_push(arrivals, al.name);
        game_log(state, "INCOMING WAVE: " + al.name + " reached the walls!");
    }
    state.spawn_zone = [];

    // 4. Resource Drone: one resource card each from the Forest, Cave 1 and Cave 2 every morning
    for (var i = 0; i < array_length(state.weapons); i++) {
        if (state.weapons[i].alive && state.weapons[i].catalog_id == "resource_drone") {
            var d_keys = ["forest", "cave_1", "cave_2"];
            var d_got = [];
            for (var dk = 0; dk < 3; dk++) {
                var d_key = d_keys[dk];
                for (var tries = 0; tries < 6; tries++) {
                    if (array_length(state.decks[$ d_key]) == 0) state.decks[$ d_key] = game_create_deck(d_key);
                    var d_card = array_pop(state.decks[$ d_key]);
                    if (d_card.type == "resource") {
                        state.storage[$ d_card.resource] += d_card.amount;
                        array_push(d_got, d_card.name);
                        break;
                    }
                }
            }
            if (array_length(d_got) > 0) {
                var d_txt = d_got[0];
                for (var dg = 1; dg < array_length(d_got); dg++) d_txt += ", " + d_got[dg];
                game_log(state, "Resource Drone brought back: " + d_txt + "!");
            }
        }
    }

    // 5. Advance the day
    state.round_number++;
    state.pylon_rotation = (state[$ "pylon_rotation"] ?? 0) + 1;

    // Weapon manual powering cooldowns
    for (var t = 0; t < 4; t++) {
        var tow = state.towers[t];
        if (tow.manual_powers_this_turn > 0) {
            tow.manual_cooldown = tow.manual_powers_this_turn;
            tow.manual_powers_this_turn = 0;
            game_log(state, tow.name + "'s mounted weapon entered cooldown for " + string(tow.manual_cooldown) + " day(s).");
        } else if (tow.manual_cooldown > 0) {
            tow.manual_cooldown -= 1;
            if (tow.manual_cooldown == 0) game_log(state, tow.name + "'s mounted weapon cooled down and is ready to be powered!");
        }
    }

    state.shop_reroll_cost = 5;
    state.rerolled_this_day = false;

    // Victory: the campaign does not end until every alien from the final wave is dead
    var final_stand = false;
    if (state.round_number > final_day && !state.endless_mode) {
        if (array_length(state.active_zone) == 0 && array_length(state.spawn_zone) == 0) {
            state.phase = "victory";
            state.modal = { type: "victory" };
            game_log(state, "VICTORY ACHIEVED! All aliens eliminated on the Final Wave!");
            game_sfx(state, "victory");
            return;
        }
        state.round_number = final_day;
        final_stand = true;
        game_log(state, "FINAL STAND: Alien threats still remain! Eliminate all aliens to claim victory!");
    } else {
        game_spawn_wave_for_round(state, state.round_number);
    }

    // Refill energy (team size scaling + Energy Pylons)
    var pylons = game_count_alive_weapons(state, "energy_pylon");
    for (var i = 0; i < state.num_players; i++) {
        var p = state.players[i];
        p.max_energy = game_calculate_player_max_energy(p.character, state.num_players, game_pylon_bonus(state, i, pylons));
        p.energy = max(1, p.max_energy - p.energy_penalty);
        p.energy_penalty = 0;
        p.ended_turn = (p[$ "disconnected"] ?? false);
        if (p.ended_turn) p.energy = 0;
    }
    if (pylons > 0) game_log(state, "Energy Pylon" + (pylons > 1 ? "s" : "") + " charged the squad: " + game_pylon_summary(state, pylons) + ".");

    state.active_town_favor = irandom(array_length(state.town_favors) - 1);
    var new_fav = state.town_favors[state.active_town_favor];
    game_log(state, "A new day begins! Town Favor is now " + new_fav.name + " (" + new_fav.desc + ")!");
    state.current_player_idx = 0;
    state.phase = "player_actions";
    game_log(state, "Round " + string(state.round_number) + " begun! Team ready.");

    // Morning briefing banner: warn loudly about anything that just reached the walls
    var act = array_length(state.active_zone);
    var inc = array_length(state.spawn_zone);
    var title = final_stand ? "FINAL STAND" : ("DAY " + string(state.round_number) + " / " + string(final_day));
    var msg, col;
    var n_arr = max(0, array_length(state.active_zone) - walls_before);
    if (array_length(arrivals) > 0 && n_arr == 0) n_arr = array_length(arrivals);
    if (n_arr > 0) {
        msg = "WARNING: " + string(n_arr) + " new hostile" + ((n_arr == 1) ? " has" : "s have") + " reached the walls" + ((act > n_arr) ? (" (" + string(act) + " in total)") : "") + ". They attack at the end of the day!";
        col = make_color_rgb(255, 120, 64);
        title += "  //  HOSTILES AT THE WALLS";
        game_sfx(state, "alien_arrive", 0.9);
        game_sfx(state, "wave", 0.8);
    } else if (act > 0) {
        msg = string(act) + " hostile" + (act == 1 ? " is" : "s are") + " still at the walls - they attack at the end of the day.";
        col = make_color_rgb(255, 160, 64);
    } else {
        msg = "The perimeter is quiet.";
        col = make_color_rgb(0, 210, 255);
    }
    if (n_arr == 0) game_sfx(state, "day", 0.8);
    if (inc > 0) msg += "  Radar: " + string(inc) + " more inbound.";
    game_popup(state, title, msg, col, (n_arr > 0) ? 260 : 200);
}

/// @desc Last day of the campaign (number of scripted waves)
function game_final_day(state) {
    return array_length(state.waves);
}

function game_count_alive_weapons(state, cid) {
    var n = 0;
    for (var i = 0; i < array_length(state.weapons); i++) if (state.weapons[i].alive && state.weapons[i].catalog_id == cid) n++;
    return n;
}

/// @desc Energy Pylon bonus for one operative.
/// Solo: +5. Duo: +2 each. Trio: +1 each, and one operative (rotating daily) gets +2. Squad of 4: +1 each.
/// Multiple pylons stack.
function game_pylon_bonus(state, p_idx, pylons) {
    if (pylons <= 0) return 0;
    switch (state.num_players) {
        case 1: return 5 * pylons;
        case 2: return 2 * pylons;
        case 3: return pylons * ((p_idx == ((state[$ "pylon_rotation"] ?? 0) mod 3)) ? 2 : 1);
        default: return pylons;
    }
}

function game_pylon_summary(state, pylons) {
    var parts = [];
    for (var i = 0; i < state.num_players; i++) array_push(parts, state.players[i].name + " +" + string(game_pylon_bonus(state, i, pylons)));
    var s = "";
    for (var i = 0; i < array_length(parts); i++) s += (i > 0 ? ", " : "") + parts[i];
    return s;
}

// =============================================================================
// TOWER REBUILD / REINFORCE (Workshop)
// =============================================================================
function game_tower_rebuild_cost() { return { gold: 35, power_gem: 4, metal: 10 }; }
function game_tower_reinforce_cost() { return { gold: 25, power_gem: 2, metal: 8 }; }

function game_storage_has(state, cost) {
    var keys = variable_struct_get_names(cost);
    for (var i = 0; i < array_length(keys); i++) if (state.storage[$ keys[i]] < cost[$ keys[i]]) return false;
    return true;
}

function game_storage_pay(state, cost) {
    var keys = variable_struct_get_names(cost);
    for (var i = 0; i < array_length(keys); i++) state.storage[$ keys[i]] -= cost[$ keys[i]];
}

function game_cost_string(cost) {
    var order = ["gold", "metal", "power_gem", "stone", "scrap", "wood", "crystals"];
    var names = { gold: "Gold", metal: "Metal", power_gem: "Power Gems", stone: "Stone", scrap: "Scrap", wood: "Wood", crystals: "Crystals" };
    var s = "";
    for (var i = 0; i < array_length(order); i++) {
        if (variable_struct_exists(cost, order[i])) s += (s == "" ? "" : ", ") + string(cost[$ order[i]]) + " " + names[$ order[i]];
    }
    return s;
}

function game_player_rebuild_tower(state, player, t) {
    var cost_e = game_task_cost(player);
    if (t < 0 || t > 3) return false;
    var tow = state.towers[t];
    if (player.node != "workstation") { game_log(state, "Towers can only be rebuilt from the Workstation."); return false; }
    if (tow.alive) { game_log(state, tow.name + " is still standing."); return false; }
    if (tow[$ "rebuilt"] ?? false) { game_log(state, tow.name + " has already been rebuilt once - it can't be rebuilt again."); return false; }
    if (player.energy < cost_e) { game_log(state, "Need " + string(cost_e) + " Energy to rebuild a tower!"); return false; }
    var cost = game_tower_rebuild_cost();
    if (!game_storage_has(state, cost)) { game_log(state, "Rebuilding needs " + game_cost_string(cost) + " in storage."); return false; }
    game_storage_pay(state, cost);
    player.energy -= cost_e;
    tow.alive = true;
    tow.hp = tow.max_hp;
    tow.rebuilt = true;
    tow.weapon = undefined;
    tow.manual_cooldown = 0;
    tow.manual_powers_this_turn = 0;
    game_log(state, player.name + " rebuilt " + tow.name + " from the ruins! (" + string(tow.max_hp) + " HP)");
    game_sfx(state, "forge");
    var tn = state.nodes[$ tow.node_id];
    game_trigger_player_action(state, player, "forge", "REBUILT " + string_upper(tow.name), make_color_rgb(100, 230, 255));
    game_spawn_board_action_effect(state, tn.x, tn.y, "repair", make_color_rgb(100, 230, 255));
    game_check_player_energy_depleted(state, player);
    return true;
}

function game_player_reinforce_tower(state, player, t) {
    var cost_e = game_task_cost(player);
    if (t < 0 || t > 3) return false;
    var tow = state.towers[t];
    if (player.node != "workstation") { game_log(state, "Towers can only be reinforced from the Workstation."); return false; }
    if (!tow.alive) { game_log(state, tow.name + " is destroyed - rebuild it first."); return false; }
    if (player.energy < cost_e) { game_log(state, "Need " + string(cost_e) + " Energy to reinforce a tower!"); return false; }
    var cost = game_tower_reinforce_cost();
    if (!game_storage_has(state, cost)) { game_log(state, "Reinforcing needs " + game_cost_string(cost) + " in storage."); return false; }
    game_storage_pay(state, cost);
    player.energy -= cost_e;
    tow.max_hp += 5;
    tow.hp += 5;
    game_log(state, player.name + " reinforced " + tow.name + ": max integrity is now " + string(tow.max_hp) + "!");
    game_sfx(state, "forge");
    game_trigger_player_action(state, player, "repair", "+5 MAX HP (" + tow.name + ")", make_color_rgb(64, 160, 255));
    game_check_player_energy_depleted(state, player);
    return true;
}

function game_end_current_player_turn(state) {
    // Find next player with energy remaining
    for (var step = 1; step <= state.num_players; step++) {
        var next_p = (state.current_player_idx + step) % state.num_players;
        if (state.players[next_p].energy > 0) {
            state.current_player_idx = next_p;
            game_log(state, "Switched to " + state.players[next_p].name + " (" + string(state.players[next_p].energy) + " Energy).");
            return;
        }
    }
    
    // If no players have energy left, proceed to combat or advance to next day if clear
    game_begin_defense(state);
}

function game_force_start_combat(state) {
    game_begin_defense(state);
}

// =============================================================================
// PLAYER HELPERS
// =============================================================================
/// @desc Index of the operative controlled by THIS machine (online: my pawn, local: active pass-and-play operative)
function game_local_player_idx(state) {
    var idx = state.is_online ? state.net_my_player_idx : state.current_player_idx;
    return clamp(idx, 0, max(0, array_length(state.players) - 1));
}

function game_local_player(state) {
    return state.players[game_local_player_idx(state)];
}

/// @desc Tower index (0-3) the player is standing on, or -1
function game_player_tower_idx(player) {
    switch (player.node) {
        case "tower_1": return 0;
        case "tower_2": return 1;
        case "tower_3": return 2;
        case "tower_4": return 3;
    }
    return -1;
}

function game_task_cost(player) {
    return (variable_struct_exists(player, "character") && player.character.id == "scout") ? 2 : 1;
}

/// @desc Energy to fire a weapon by hand. The Railgun costs twice as much as any other weapon
function game_fire_cost(state, player, w = undefined) {
    var cost = 2;
    for (var i = 0; i < array_length(state.weapons); i++) {
        if (state.weapons[i].alive && state.weapons[i].catalog_id == "overcharge_pylon") { cost = 1; break; }
    }
    if (variable_struct_exists(player, "character")) {
        if (player.character.id == "gunner") cost = 1;
        else if (player.character.id == "scout") cost = 2;
    }
    if (!is_undefined(w) && w.catalog_id == "railgun") cost *= 2;
    return cost;
}

/// @desc Repairs the weapon mounted on a tower using the first of its recipe materials that's in storage
function game_player_repair_weapon_at_tower(state, player, tower_idx) {
    if (tower_idx < 0 || tower_idx > 3) return false;
    var w = state.towers[tower_idx].weapon;
    if (is_undefined(w) || !w.alive) {
        game_log(state, "Tower " + string(tower_idx + 1) + " has no weapon to repair.");
        return false;
    }
    var wi = -1;
    for (var i = 0; i < array_length(state.weapons); i++) if (state.weapons[i] == w) { wi = i; break; }
    if (wi < 0) return false;
    var pick = game_weapon_repair_plan(state, player, w).res;
    if (pick == "") {
        game_log(state, "Need 1 of " + w.name + "'s blueprint materials in storage to repair it.");
        return false;
    }
    return game_player_repair_weapon(state, player, wi, "recipe_resource", pick);
}

// =============================================================================
// POPUPS & SYNCED EFFECTS
// =============================================================================
/// @desc Big centered banner (synced to every player online)
function game_popup(state, title, msg, color, timer = 180) {
    state.turn_popup_title = title;
    state.turn_popup_message = msg;
    state.turn_popup_color = color;
    state.turn_popup_timer = timer;
    state.turn_popup_max = timer;
    state.popup_seq = (state[$ "popup_seq"] ?? 0) + 1;
}

/// @desc Applies a visual/audio effect locally and, when hosting, queues it for every client
function game_fx(state, fx) {
    if (sim_active()) return;
    game_fx_apply(state, fx);
    if (state.is_online && state.is_host && state.screen == "game") {
        array_push(state.net_fx_queue, fx);
    }
}

function game_sfx(state, name, vol = 1.0) {
    game_fx(state, { k: "sfx", n: name, v: vol });
}

/// @desc Where an alien's card is on THIS screen (every player can scroll the row differently), else the sent position
function game_fx_pos(state, uid, x0, y0) {
    if (is_undefined(uid) || uid < 0 || !state.is_online || state.is_host) return [x0, y0];
    return state.combat_card_pos[$ string(uid)] ?? [x0, y0];
}

function game_fx_apply(state, fx) {
    switch (fx.k) {
        case "sfx":
            game_play_sfx(fx.n, fx[$ "v"] ?? 1.0);
            break;
        case "act":
            if (fx.p >= 0 && fx.p < array_length(state.players)) {
                game_trigger_player_action_local(state, state.players[fx.p], fx.a, fx.t, fx.c, fx[$ "x"], fx[$ "y"]);
            }
            break;
        case "impact":
            var ip = game_fx_pos(state, fx[$ "uid"], fx.x, fx.y);
            game_spawn_combat_impact_effect(state, ip[0], ip[1], fx.o, fx.s);
            break;
        case "shake":
            state.screen_shake = max(state.screen_shake, fx.v);
            break;
        case "dmg":
            var uid = fx[$ "uid"] ?? -1;
            var dp = game_fx_pos(state, uid, fx.x, fx.y + 30);
            game_spawn_combat_text(state, dp[0], dp[1] - 30, fx.t, fx.c, fx[$ "big"] ?? false);
            for (var a = 0; a < array_length(state.active_zone); a++) {
                if (state.active_zone[a].uid == uid) state.active_zone[a].flash = 1.0;
            }
            break;
        case "thit":
            if (fx.t >= 0 && fx.t < 4) state.tower_hit_flash[fx.t] = 1.0;
            break;
        case "death":
            var lp = state.lane_pos[$ string(fx.uid)];
            array_push(state.dying_aliens, { uid: fx.uid, cat: fx.cat, tier: fx.tier, x: fx.x, y: fx.y, name: fx[$ "name"] ?? "", mh: fx[$ "mh"] ?? 0,
                lx: is_undefined(lp) ? -1000 : lp[0], ly: is_undefined(lp) ? -1000 : lp[1], life: DEATH_HOLD_FRAMES + DEATH_OUT_FRAMES, max_life: DEATH_HOLD_FRAMES + DEATH_OUT_FRAMES });
            game_spawn_combat_impact_effect(state, fx.x, fx.y, "alien", "death");
            break;
        case "abil":
            // One of each kind per alien: a repeat restarts it
            for (var ab = array_length(state.ability_fx) - 1; ab >= 0; ab--) {
                if (state.ability_fx[ab].uid == fx.u && state.ability_fx[ab].kind == fx.a) array_delete(state.ability_fx, ab, 1);
            }
            var ab_life = (fx.a == "scream") ? 105 : ((fx.a == "armor") ? 45 : 80);
            array_push(state.ability_fx, { kind: fx.a, uid: fx.u, label: fx.t, col: fx.c, targets: fx.ts, towers: fx.tw, sound: fx.s, wait: fx.d, amount: fx.n, x: fx.x, y: fx.y, life: ab_life, max_life: ab_life, seed: irandom(9999) });
            break;
        case "arc":
            var ar1 = game_fx_pos(state, fx[$ "u1"], fx.x1, fx.y1), ar2 = game_fx_pos(state, fx[$ "u2"], fx.x2, fx.y2);
            array_push(state.combat_arcs, { x1: ar1[0], y1: ar1[1], x2: ar2[0], y2: ar2[1], c: fx.c, s: fx.s, life: 34, max_life: 34, seed: irandom(9999) });
            break;
    }
}

/// @desc Floating combat number
function game_spawn_combat_text(state, tx, ty, text, col, big = false) {
    if (!variable_struct_exists(state, "combat_texts")) state.combat_texts = [];
    array_push(state.combat_texts, { x: tx + random_range(-10, 10), y: ty, text: text, color: col, life: 55, max_life: 55, vy: -2.2, big: big });
}

/// @desc Screen-space anchor (center of the card) of an alien in the tactical combat view
function game_combat_alien_anchor(state, idx) {
    if (idx >= 0 && idx < array_length(state.combat_alien_coords)) {
        var c = state.combat_alien_coords[idx];
        return [c[0], c[1] - 110];
    }
    return [960, 260];
}

// =============================================================================
// COMBAT SIMULATION (host / local only)
// =============================================================================
function game_combat_update(state) {
    var spd_mult = state.combat_speed_2x ? 2.0 : 1.0;
    var vol = state[$ "volley"];
    if (!is_undefined(vol) && (state[$ "volley_end_timer"] ?? 0) > 0) {
        state.volley_end_timer -= state.combat_speed_2x ? 2 : 1;
        if (state.volley_end_timer <= 0) { game_volley_end(state); return; }
    }

    // 1. Player projectiles in flight
    for (var p = array_length(state.combat_player_projectiles) - 1; p >= 0; p--) {
        var pp = state.combat_player_projectiles[p];
        pp.progress += pp.speed * spd_mult;
        if (pp.progress < 1.0) continue;

        var tgt_idx = -1;
        for (var a = 0; a < array_length(state.active_zone); a++) {
            if (state.active_zone[a].uid == pp.target_uid) { tgt_idx = a; break; }
        }
        if (tgt_idx < 0 && pp.target_idx < array_length(state.active_zone)) tgt_idx = pp.target_idx;

        var anc = game_combat_alien_anchor(state, tgt_idx);
        game_fx(state, { k: "impact", x: anc[0], y: anc[1], o: "player", s: pp.catalog_id, uid: pp.target_uid });
        game_fx(state, { k: "shake", v: 5 });
        game_sfx(state, "hit", 0.8);
        if (tgt_idx >= 0) game_apply_weapon_damage(state, pp.weapon, tgt_idx);
        array_delete(state.combat_player_projectiles, p, 1);

        if (!is_undefined(vol)) {
            // Day-time volley: no retaliation. It stays open until the operative leaves, runs out of Energy or clears the walls
            var v_wep = state.towers[vol.tower].weapon;
            var v_dead = is_undefined(v_wep) || !v_wep.alive || v_wep.hp <= 0; // e.g. blown up by a Saboteur
            var v_clear = (array_length(state.active_zone) == 0);
            if (v_dead || v_clear) {
                state.tower_weapon_used[vol.tower] = true;
                state.tower_weapon_shots[vol.tower] = 0;
                state.combat_selected_tower = -1;
            }
            if (state.volley_end_timer <= 0 && state.tower_weapon_used[vol.tower] && (v_clear || array_length(state.combat_player_projectiles) == 0)) {
                if (v_clear) game_log(state, "Every alien at the walls is down!");
                state.volley_end_timer = v_clear ? 60 : 90;
            }
            if (state.is_online) state.net_dirty = true;
            continue;
        }

        if (array_length(state.active_zone) == 0) {
            game_log(state, "All active aliens eliminated! Base is secured.");
            state.combat_subphase = "combat_concluded";
            state.combat_concluded_reason = "aliens_eradicated";
            state.combat_player_projectiles = [];
            game_sfx(state, "victory", 0.6);
            if (state.is_online) state.net_dirty = true;
            return;
        }
        var all_used = true;
        for (var i = 0; i < 4; i++) if (!state.tower_weapon_used[i]) all_used = false;
        if (all_used && array_length(state.combat_player_projectiles) == 0) {
            game_log(state, "All mounted weapons have completed their attacks! Alien retaliation incoming!");
            game_start_alien_attack_phase(state);
        }
        if (state.is_online) state.net_dirty = true;
    }

    // Leaving was requested while shots were still in the air
    if (!is_undefined(vol) && vol.closing && array_length(state.combat_player_projectiles) == 0) {
        game_volley_end(state);
        return;
    }

    // 2. Alien retaliation
    if (state.combat_subphase == "alien_attacks") {
        for (var p = array_length(state.combat_projectiles) - 1; p >= 0; p--) {
            var proj = state.combat_projectiles[p];
            proj.progress += proj.speed * spd_mult;
            if (proj.progress >= 1.0) {
                game_apply_projectile_impact(state, proj);
                array_delete(state.combat_projectiles, p, 1);
            }
        }
        if (array_length(state.combat_projectiles) == 0) {
            if (state.turn_popup_timer > 0) {
                // Hold fire until the phase banner has cleared the screen
            } else if (!(state[$ "alien_intro_done"] ?? true)) {
                // Screamers shriek first and everyone watches the swarm get boosted, then the attacks begin
                state.alien_intro_done = true;
                if (game_ability_fx_screams(state)) state.alien_attack_delay = 100;
            } else if (state.alien_attack_delay > 0) {
                state.alien_attack_delay = max(0, state.alien_attack_delay - (state.combat_speed_2x ? 2 : 1));
            } else if (state.phase != "game_over") {
                var launched = game_spawn_next_alien_projectile(state);
                if (launched) {
                    state.alien_attack_delay = state.combat_speed_2x ? 9 : 18;
                } else if (state.phase != "game_over") {
                    // Aliens killed during the retaliation (Shield Generator overload) leave the walls now
                    game_purge_dead_aliens(state);
                    state.combat_subphase = "combat_concluded";
                    state.combat_concluded_reason = (array_length(state.active_zone) == 0) ? "aliens_eradicated" : "retaliation_ended";
                }
                if (state.is_online) state.net_dirty = true;
            }
        }
    }
}

/// @desc Client-side smoothing of projectiles between host snapshots (purely visual)
function game_combat_visual_update(state) {
    var spd_mult = state.combat_speed_2x ? 2.0 : 1.0;
    for (var p = 0; p < array_length(state.combat_player_projectiles); p++) {
        var pp = state.combat_player_projectiles[p];
        pp.progress = min(0.99, pp.progress + pp.speed * spd_mult);
    }
    for (var p = 0; p < array_length(state.combat_projectiles); p++) {
        var pr = state.combat_projectiles[p];
        pr.progress = min(0.99, pr.progress + pr.speed * spd_mult);
    }
}

/// @desc Closes a concluded combat: victory check, otherwise the next day begins
/// @desc Removes dead aliens from the walls
function game_purge_dead_aliens(state) {
    for (var i = array_length(state.active_zone) - 1; i >= 0; i--) if (!state.active_zone[i].alive) array_delete(state.active_zone, i, 1);
}

function game_combat_conclude(state) {
    game_purge_dead_aliens(state);
    if (state.round_number >= game_final_day(state) && !state.endless_mode && array_length(state.active_zone) == 0 && array_length(state.spawn_zone) == 0) {
        state.phase = "victory";
        state.modal = { type: "victory" };
        game_sfx(state, "victory");
        return;
    }
    state.modal = undefined;
    if (state.phase != "game_over") game_advance_wave_phase(state);
}

// =============================================================================
// ACTION DISPATCH
// Every gameplay input funnels through game_do(). Locally (and on the host) it executes
// immediately; on an online client it becomes a request to the host.
// =============================================================================
function game_do(state, action, args = {}) {
    if (state.is_online && !state.is_host) {
        network_send_request(state, action, args);
        game_play_sfx("click", 0.6);
        return true;
    }
    return game_execute_action(state, game_local_player_idx(state), action, args);
}

/// @desc Authoritative execution of an action for operative p_idx. Returns true on success.
/// Failure messages are kept out of the shared squad log and shown only to the acting player.
function game_execute_action(state, p_idx, action, args) {
    if (p_idx < 0 || p_idx >= state.num_players) return false;
    var pl = state.players[p_idx];
    var board_phase = (state.phase == "player_actions");
    var combat_phase = (state.phase == "combat_weapons" || state.phase == "combat_aliens");
    var log_before = state.log_counter;
    var ok = false;

    var board_actions = ["move", "gather", "craft_metal", "deposit", "dismantle", "buy", "reroll", "craft_bp", "repair_tower", "repair_weapon", "trade", "sell_cart", "manual_fire", "volley_start", "end_turn", "begin_defense", "rebuild_tower", "reinforce_tower"];
    if (array_contains(board_actions, action)) {
        if (!board_phase) return false;
        if (state.is_online && (pl.ended_turn || (pl[$ "disconnected"] ?? false))) {
            game_log(state, "You have finished for today - waiting for the rest of the squad.");
            game_action_failed(state, p_idx, log_before);
            return false;
        }
    }

    switch (action) {
        case "move":
            var node = string(args[$ "node"] ?? "");
            if (!variable_struct_exists(state.nodes, node)) break;
            if (game_player_can_move(state, pl, node)) {
                ok = game_player_move(state, pl, node);
            } else {
                var mc = game_player_get_move_cost(pl);
                if (!game_is_adjacent(state, pl.node, node)) game_log(state, state.nodes[$ node].name + " is not connected to your position.");
                else game_log(state, "Moving costs " + string(mc) + " Energy - you have " + string(pl.energy) + ".");
            }
            break;
        case "gather":        ok = game_player_gather(state, pl); break;
        case "craft_metal":   ok = game_player_craft_metal(state, pl); break;
        case "deposit":
            if (pl.node == "main_base") { game_player_deposit(state, pl); ok = true; }
            break;
        case "dismantle":
            var dti = game_player_tower_idx(pl);
            if (dti >= 0) ok = game_player_dismantle_weapon(state, pl, dti);
            else game_log(state, "Stand on a tower to dismantle its weapon.");
            break;
        case "buy":           ok = game_player_buy_blueprint(state, pl, real(args[$ "slot"] ?? -1)); break;
        case "reroll":        ok = game_reroll_shop(state, pl, false); break;
        case "craft_bp":      ok = game_player_craft_blueprint(state, pl, real(args[$ "bp"] ?? -1), real(args[$ "tower"] ?? 0)); break;
        case "repair_tower":  ok = game_player_repair_tower(state, pl, clamp(real(args[$ "tower"] ?? 0), 0, 3), string(args[$ "method"] ?? "")); break;
        case "repair_weapon": ok = game_player_repair_weapon_at_tower(state, pl, real(args[$ "tower"] ?? -1)); break;
        case "trade":         ok = game_player_town_trade(state, pl, string(args[$ "res"] ?? ""), real(args[$ "count"] ?? 1)); break;
        case "rebuild_tower": ok = game_player_rebuild_tower(state, pl, real(args[$ "tower"] ?? -1)); break;
        case "sell_cart":     ok = game_player_sell_cart(state, pl, args[$ "cart"]); break;
        case "reinforce_tower": ok = game_player_reinforce_tower(state, pl, real(args[$ "tower"] ?? -1)); break;
        case "volley_start":
            ok = game_player_start_volley(state, pl);
            break;
        case "manual_fire":
            var picks = args[$ "targets"];
            if (!is_array(picks)) picks = real(args[$ "target"] ?? -1);
            ok = game_player_manual_fire(state, pl, picks);
            break;
        case "end_turn":
        case "begin_defense":
            if (state.is_online) {
                pl.ended_turn = true;
                pl.energy = 0;
                game_log(state, pl.name + " is standing by for the defense phase.");
                game_sfx(state, "turn");
                if (game_check_all_players_ready(state)) game_online_all_ready(state);
            } else if (action == "end_turn") {
                game_end_current_player_turn(state);
            } else {
                game_begin_defense(state);
            }
            ok = true;
            break;

        // ---- Tactical combat (any operative may run the guns) ----
        case "overcharge_pick":
            if (combat_phase) ok = game_overcharge_pick(state, real(args[$ "tower"] ?? -1));
            break;
        case "combat_select":
            if (combat_phase && state.combat_subphase == "player_weapons") { game_combat_select_tower(state, real(args[$ "tower"] ?? -1)); ok = true; }
            break;
        case "combat_fire":
            if (state.phase == "combat_weapons" && state.combat_subphase == "player_weapons") {
                var ft = real(args[$ "tower"] ?? -1);
                if (!game_volley_may_fire(state, p_idx)) break;
                if (ft >= 0 && ft < 4 && !state.tower_weapon_used[ft]) state.combat_selected_tower = ft;
                ok = game_combat_fire_tower_at_alien(state, real(args[$ "target"] ?? -1));
            }
            break;
        case "combat_tesla":
            if (state.phase == "combat_weapons" && state.combat_subphase == "player_weapons") {
                var tt = real(args[$ "tower"] ?? -1);
                if (!game_volley_may_fire(state, p_idx)) break;
                if (tt >= 0 && tt < 4) state.combat_selected_tower = tt;
                ok = game_combat_discharge_tesla(state);
            }
            break;
        case "combat_skip":
            if (!is_undefined(state[$ "volley"])) {
                // Leave the gun: the operative firing it, or the host if they're holding everyone up
                if (p_idx == state.volley.player || p_idx == 0) {
                    if (array_length(state.combat_player_projectiles) == 0) game_volley_end(state);
                    else state.volley.closing = true; // let the shots in the air land first
                    ok = true;
                } else game_log(state, state.players[state.volley.player].name + " is at the gun.");
            } else if (state.phase == "combat_weapons" && state.combat_subphase == "player_weapons" && array_length(state.combat_player_projectiles) == 0) {
                game_start_alien_attack_phase(state);
                ok = true;
            }
            break;
        case "combat_conclude":
            if (combat_phase && state.combat_subphase == "combat_concluded") { game_combat_conclude(state); ok = true; }
            break;
        case "combat_speed":
            if (combat_phase) { state.combat_speed_2x = !state.combat_speed_2x; ok = true; }
            break;
        case "endless":
            if (state.phase == "victory" && (!state.is_online || p_idx == 0)) {
                state.endless_mode = true;
                state.modal = undefined;
                game_advance_wave_phase(state);
                ok = true;
            }
            break;
        case "chat":
            var txt = string_copy(string_trim(string(args[$ "text"] ?? "")), 1, 80);
            if (txt != "") {
                game_log(state, "[CHAT] " + pl.name + ": " + txt);
                game_sfx(state, "chat");
                ok = true;
            }
            break;
    }

    if (!ok) game_action_failed(state, p_idx, log_before);
    if (state.is_online && state.is_host) state.net_dirty = true;
    return ok;
}

/// @desc Moves any log lines produced by a failed action out of the shared log and shows them only to the actor
function game_action_failed(state, p_idx, log_before) {
    var added = state.log_counter - log_before;
    var msg = "";
    if (added > 0 && array_length(state.action_logs) > 0) {
        msg = state.action_logs[0];
        array_delete(state.action_logs, 0, min(added, array_length(state.action_logs)));
        state.log_counter = log_before;
        state.action_log_cache_dirty = true;
        state.toast_timer = 0;
    }
    if (msg == "") return;
    if (!state.is_online || p_idx == state.net_my_player_idx) {
        state.toast_message = msg;
        state.toast_timer = 150;
        state.toast_is_error = true;
        game_play_sfx("error");
    } else {
        network_host_send_notice(state, p_idx, msg);
    }
}

// =============================================================================
// MATCH RESET (keeps settings & network session)
// =============================================================================
function game_reset_match(state) {
    // Free GPU surfaces owned by the old match
    var surf_keys = ["action_log_surf", "active_aliens_surf", "workstation_bp_surf"];
    for (var i = 0; i < array_length(surf_keys); i++) {
        var sf = state[$ surf_keys[i]];
        if (!is_undefined(sf) && surface_exists(sf)) surface_free(sf);
    }
    if (variable_struct_exists(state, "setup_surf") && is_array(state.setup_surf)) {
        for (var i = 0; i < array_length(state.setup_surf); i++) {
            if (!is_undefined(state.setup_surf[i]) && surface_exists(state.setup_surf[i])) surface_free(state.setup_surf[i]);
        }
    }
    var fresh = game_init_state(state.setup_player_count, state.setup_player_classes, state.setup_player_names);
    var keep = ["settings", "resolutions", "title_stars", "screen", "modal", "is_online", "is_host",
                "setup_player_count", "setup_player_classes", "setup_player_names", "transition"];
    var names = variable_struct_get_names(fresh);
    for (var i = 0; i < array_length(names); i++) {
        var k = names[i];
        if (array_contains(keep, k) || string_pos("net_", k) == 1) continue;
        state[$ k] = fresh[$ k];
    }
}

/// @desc Picks the connected node that best matches a keyboard direction (dx, dy in -1..1). Returns "" if none.
function game_node_in_direction(state, from_key, dx, dy) {
    if (dx == 0 && dy == 0) return "";
    var n0 = state.nodes[$ from_key];
    if (is_undefined(n0)) return "";
    var want = point_direction(0, 0, dx, dy);
    var best = "";
    var best_diff = 61;
    for (var i = 0; i < array_length(state.edges); i++) {
        var e = state.edges[i];
        var nb = "";
        if (e[0] == from_key) nb = e[1];
        else if (e[1] == from_key) nb = e[0];
        if (nb == "") continue;
        var n1 = state.nodes[$ nb];
        var diff = abs(angle_difference(want, point_direction(n0.x, n0.y, n1.x, n1.y)));
        if (diff < best_diff) { best_diff = diff; best = nb; }
    }
    return best;
}


/// @desc Starting team gold by squad size: solo 0, duo 5, trio 10, squad of four 15
function game_starting_gold(n) {
    return max(0, (clamp(n, 1, 4) - 1) * 5);
}

/// @desc Sells a mixed basket in one go. Every 3 items (any mix) is one trade costing the operative's task energy.
function game_player_sell_cart(state, player, cart) {
    if (player.node != "town") { game_log(state, "Travel to Town to sell."); return false; }
    if (!is_struct(cart)) { game_log(state, "Nothing picked to sell."); return false; }
    var keys = ["wood", "scrap", "stone", "metal", "crystals", "power_gem"];
    var defs = game_get_resource_definitions();
    var fav = state.town_favors[state.active_town_favor];
    var units = 0, gold = 0, parts = "";
    for (var i = 0; i < 6; i++) {
        var k = keys[i];
        var n = floor(real(cart[$ k] ?? 0));
        if (n <= 0) continue;
        if (state.storage[$ k] < n) { game_log(state, "Only " + string(state.storage[$ k]) + " " + defs[$ k].name + " in storage."); return false; }
        units += n;
        gold += n * (defs[$ k].sell_value + ((fav.resource == k) ? fav.bonus_gold : 0));
        parts += ((parts == "") ? "" : ", ") + string(n) + " " + defs[$ k].name;
    }
    if (units == 0) { game_log(state, "Nothing picked to sell."); return false; }
    var trades = ceil(units / 3);
    var cost = trades * game_task_cost(player);
    if (player.energy < cost) {
        game_log(state, "Selling " + string(units) + " items takes " + string(trades) + " trades (" + string(cost) + " energy) - you have " + string(player.energy) + ".");
        return false;
    }
    for (var i = 0; i < 6; i++) {
        var n2 = floor(real(cart[$ keys[i]] ?? 0));
        if (n2 > 0) state.storage[$ keys[i]] -= n2;
    }
    state.storage.gold += gold;
    player.energy -= cost;
    game_log(state, player.name + " sold " + parts + " for " + string(gold) + " Gold (" + string(trades) + " trade" + ((trades == 1) ? "" : "s") + ", " + string(cost) + " Energy).");
    game_sfx(state, "sell");
    game_trigger_player_action(state, player, "trade", "+" + string(gold) + " GOLD", make_color_rgb(255, 215, 0));
    game_check_player_energy_depleted(state, player);
    return true;
}

/// @desc Working Overcharge Pylons
function game_overcharge_pylons(state) {
    var n = 0;
    for (var i = 0; i < array_length(state.weapons); i++) {
        if (state.weapons[i].alive && state.weapons[i].catalog_id == "overcharge_pylon") n++;
    }
    return n;
}

/// @desc Bonus for a weapon fired by hand during the day: a working Pylon boosts every firing
function game_overcharge_bonus(state) {
    return (game_overcharge_pylons(state) > 0) ? 3 : 0;
}

/// @desc Can this tower be picked for the Overcharge boost right now?
function game_overcharge_can_pick(state, t) {
    if (state.combat_subphase != "overcharge_pick" || t < 0 || t > 3) return false;
    var w = state.towers[t].weapon;
    return state.towers[t].alive && !is_undefined(w) && w.alive && !state.tower_weapon_used[t] && w.damage > 0 && w.bonus_damage <= 0;
}

/// @desc The squad picks the weapon an Overcharge Pylon boosts this combat
function game_overcharge_pick(state, t) {
    if (!game_overcharge_can_pick(state, t)) {
        if (state.combat_subphase == "overcharge_pick") game_log(state, "Pick a weapon that's ready to fire.");
        return false;
    }
    var w = state.towers[t].weapon;
    w.bonus_damage = 3;
    state.overcharge_left -= 1;
    game_log(state, w.name + " on " + state.towers[t].name + " overcharged (+3 Damage)!");
    game_sfx(state, "emp", 0.7);
    if (t < array_length(state.combat_tower_coords)) {
        var oc = state.combat_tower_coords[t];
        game_fx(state, { k: "dmg", x: oc[0], y: oc[1] + 110, t: "+3 DMG", c: make_color_rgb(255, 214, 60), uid: -1, big: true });
    }
    if (state.overcharge_left <= 0) {
        state.combat_subphase = "player_weapons";
        state.combat_selected_tower = t;
    }
    if (state.is_online) state.net_dirty = true;
    return true;
}

/// @desc Manual fire during the day: opens the tactical attack screen for the tower weapon the operative stands on.
/// Shots are aimed and resolved exactly like the night's defense, so every ability (Tesla shock, Cryo freeze,
/// Flamethrower burn, Railgun pierce, Mortar splash, Lazer calibration) applies, and the status effects stay on the
/// aliens into the night's attack.
function game_player_start_volley(state, player) {
    var ti = game_player_tower_idx(player);
    if (ti < 0) {
        game_log(state, "Move onto Tower 1, 2, 3, or 4 to fire its mounted weapon!");
        return false;
    }
    var tower = state.towers[ti];
    if (is_undefined(tower.weapon) || !tower.weapon.alive || tower.weapon.hp <= 0) {
        game_log(state, tower.name + " has no mounted defense weapon!");
        return false;
    }
    var w = tower.weapon;
    if (w.damage <= 0) {
        game_log(state, w.name + " is a support structure and cannot directly fire!");
        return false;
    }
    if (tower.manual_cooldown > 0) {
        game_log(state, tower.name + "'s " + w.name + " is cooling down (" + string(tower.manual_cooldown) + " day(s) remaining)!");
        return false;
    }
    var cost = game_fire_cost(state, player, w);
    if (player.energy < cost) {
        game_log(state, "Need " + string(cost) + " Energy to fire " + w.name + "!");
        return false;
    }
    for (var i = array_length(state.active_zone) - 1; i >= 0; i--) if (!state.active_zone[i].alive) array_delete(state.active_zone, i, 1);
    if (array_length(state.active_zone) == 0) {
        game_log(state, "No aliens at the walls to attack!");
        return false;
    }

    w.bonus_damage = game_overcharge_bonus(state);
    var shots = game_weapon_shots(w);

    // Energy is paid per salvo, when its first shot is fired (see game_volley_pay)
    state.volley = { tower: ti, player: player.id, paid: false, salvos: 0, closing: false };
    state.volley_end_timer = 0;
    state.phase = "combat_weapons";
    state.combat_subphase = "player_weapons";
    state.modal = { type: "tactical_combat" };
    state.combat_projectiles = [];
    state.combat_player_projectiles = [];
    state.combat_concluded_reason = "";
    state.combat_conclude_btn_hover = false;
    state.tower_weapon_shots = [0, 0, 0, 0];
    state.tower_weapon_max_shots = [0, 0, 0, 0];
    state.tower_weapon_used = [true, true, true, true];
    state.tower_weapon_shots[ti] = shots;
    state.tower_weapon_max_shots[ti] = shots;
    state.tower_weapon_used[ti] = false;
    state.combat_selected_tower = ti;

    game_log(state, player.name + " manned the " + w.name + " at " + tower.name + ((w.bonus_damage > 0) ? " (overcharged +3 damage)." : "."));
    game_sfx(state, "click");
    return true;
}

/// @desc Pays for a salvo when its first shot is fired. Every salvo costs Energy and adds a day of cooldown.
/// Always true outside a day-time volley.
function game_volley_pay(state, t) {
    var v = state[$ "volley"];
    if (is_undefined(v)) return true;
    if (v.tower != t || v.closing) return false;
    if (v.paid) return true;
    var pl = state.players[v.player];
    var tower = state.towers[t];
    var cost = game_fire_cost(state, pl, tower.weapon);
    if (pl.energy < cost) {
        game_log(state, "Need " + string(cost) + " Energy to fire " + tower.weapon.name + " again!");
        return false;
    }
    pl.energy -= cost;
    tower.manual_powers_this_turn += 1;
    v.paid = true;
    v.salvos += 1;
    tower.weapon.bonus_damage = game_overcharge_bonus(state); // every salvo is overcharged
var cd = tower.manual_powers_this_turn;
    game_log(state, pl.name + " fired the " + tower.weapon.name + " at " + tower.name + " (" + string(cost) + " Energy) - cooldown after today: " + string(cd) + " day" + ((cd == 1) ? "" : "s") + ".");
    game_trigger_player_action(state, pl, "fire", "WEAPON FIRED!", make_color_rgb(255, 170, 0));
    return true;
}

/// @desc A salvo's last shot has left the barrel: reload if the operative can afford another one
function game_volley_salvo_done(state, t) {
    var v = state.volley;
    var pl = state.players[v.player];
    var w = state.towers[t].weapon;
    v.paid = false;
    var can = !is_undefined(w) && w.alive && w.hp > 0 && pl.energy >= game_fire_cost(state, pl, w);
    state.tower_weapon_shots[t] = can ? state.tower_weapon_max_shots[t] : 0;
    state.tower_weapon_used[t] = !can;
    state.combat_selected_tower = can ? t : -1;
    if (state.is_online) state.net_dirty = true;
}

/// @desc During a day-time volley only the operative at the gun may fire it
function game_volley_may_fire(state, p_idx) {
    var v = state[$ "volley"];
    if (is_undefined(v) || v.player == p_idx) return true;
    game_log(state, state.players[v.player].name + " is at the gun.");
    return false;
}

/// @desc Closes the day-time attack screen and returns the squad to planning. Status effects stay on the aliens.
function game_volley_end(state) {
    var v = state[$ "volley"];
    if (is_undefined(v)) return;
    var pl = state.players[clamp(v.player, 0, state.num_players - 1)];
    if (!is_undefined(state.towers[v.tower].weapon)) state.towers[v.tower].weapon.bonus_damage = 0;
    state.volley = undefined;
    state.volley_end_timer = 0;
    state.phase = "player_actions";
    state.combat_subphase = "player_weapons";
    state.combat_selected_tower = -1;
    state.combat_player_projectiles = [];
    state.combat_projectiles = [];
    state.tower_weapon_shots = [0, 0, 0, 0];
    state.tower_weapon_used = [true, true, true, true];
    if (!is_undefined(state.modal) && state.modal.type == "tactical_combat") state.modal = undefined;
    for (var i = array_length(state.active_zone) - 1; i >= 0; i--) if (!state.active_zone[i].alive) array_delete(state.active_zone, i, 1);
    if (state.is_online) state.net_dirty = true;
    if (v.salvos > 0) game_check_player_energy_depleted(state, pl);
}

// =============================================================================
// ALIEN ABILITY INDICATORS
// game_ability_fx() announces that an alien used its ability. It travels on the fx bus, so every player sees it.
// =============================================================================
/// @param {string} kind animation (see ui_draw_ability_fx)
/// @param {string} label short text shown over the alien ("" for none)
/// @param {array} uids aliens affected
/// @param {array} towers tower indices affected
function game_ability_fx(state, al, kind, label, col, uids = [], towers = [], sound = "", wait = 0, amount = 0) {
    if (sim_active()) return;
    var x0 = -1, y0 = -1;
    for (var i = 0; i < array_length(state.active_zone); i++) {
        if (state.active_zone[i].uid == al.uid) { var anc = game_combat_alien_anchor(state, i); x0 = anc[0]; y0 = anc[1]; break; }
    }
    game_fx(state, { k: "abil", a: kind, u: al.uid, t: label, c: col, ts: uids, tw: towers, s: sound, d: wait, n: amount, x: x0, y: y0 });
}

/// @desc Shows the same indicator on every living alien of one species at the walls
function game_ability_fx_kind(state, catalog_id, kind, label, col, wait = 0) {
    for (var i = 0; i < array_length(state.active_zone); i++) {
        var al = state.active_zone[i];
        if (al.alive && al.catalog_id == catalog_id) game_ability_fx(state, al, kind, label, col, [], [], "", wait);
    }
}

/// @desc Damage-reducing abilities: Armorback plating and the Apex Predator's 10-damage cap. raw = damage before they apply
function game_ability_fx_defense(state, al, raw) {
    if (al.catalog_id == "armorback" && raw > 1) game_ability_fx(state, al, "armor", "ARMOR -1", make_color_rgb(190, 205, 225), [], [], "shield");
    if (al.catalog_id == "apex_predator" && raw > 10) game_ability_fx(state, al, "armor", "CAPPED AT 10", make_color_rgb(255, 120, 200), [], [], "shield");
}

/// @desc Damage one hit of a weapon will really do to an alien (Burning, armour and the Apex cap included)
function game_predict_damage(w, al) {
    var d = w.damage + w.bonus_damage;
    if (al.vulnerable && w.catalog_id != "flamethrower") d += 1;
    if (al.catalog_id == "armorback") d = max(1, d - 1);
    if (al.catalog_id == "apex_predator") d = min(10, d);
    return d;
}

/// @desc How many living Screamers boost this alien's attack
function game_alien_scream_bonus(state, al) {
    if (al.catalog_id == "screamer" || al.damage <= 0) return 0;
    var n = 0;
    for (var i = 0; i < array_length(state.active_zone); i++) {
        if (state.active_zone[i].alive && state.active_zone[i].catalog_id == "screamer") n++;
    }
    return n;
}

/// @desc Every Screamer shrieks and the aliens it boosts light up. Returns true if any Screamer is alive
function game_ability_fx_screams(state) {
    var any = false;
    for (var i = 0; i < array_length(state.active_zone); i++) {
        var al = state.active_zone[i];
        if (!al.alive || al.catalog_id != "screamer") continue;
        var boosted = [];
        for (var j = 0; j < array_length(state.active_zone); j++) {
            var ot = state.active_zone[j];
            if (ot.alive && ot.catalog_id != "screamer" && ot.damage > 0) array_push(boosted, ot.uid);
        }
        game_ability_fx(state, al, "scream", "SCREEECH!", make_color_rgb(255, 90, 170), boosted, [], "scream", any ? 12 : 0, 1);
        any = true;
    }
    if (any) game_log(state, "Screamer's shriek enrages the swarm: every other alien hits harder!");
    return any;
}

