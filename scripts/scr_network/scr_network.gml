/// @desc Local Wi-Fi (LAN) multiplayer.
///
/// Architecture: HOST-AUTHORITATIVE.
///  - The host runs the only copy of the game simulation (decks, shop, aliens, combat dice...).
///  - Clients never mutate gameplay state. Every gameplay input is sent to the host as a
///    request ("req"); the host validates it against the sender's own operative, applies it,
///    then streams a state snapshot ("snap") back to every client.
///  - Visual/audio feedback (floating text, impacts, damage numbers, sounds) produced by the
///    simulation is queued as lightweight "fx" events and shipped with the next snapshot so
///    every screen sees and hears the same thing.
///  - Room discovery never sweeps the network (campus Wi-Fi treats that as an attack and kicks you).
///    A browser finds rooms four ways: IPv4 broadcast beacons (home Wi-Fi), IPv6 multicast beacons
///    (some networks that block broadcasts still pass these), a direct question to every friend it
///    has played with before (remembered in lan.ini, a handful of addresses), and room codes /
///    Direct IP typed by the player. The game itself runs over TCP.

#macro NET_PORT_TCP 6510
#macro NET_PORT_UDP 6511
#macro NET_PORT_QUERY 6512   // hosts answer direct room queries here
#macro NET_PORT_MCAST 6513   // IPv6 multicast room beacons
#macro NET_PROBE_MAX 10      // TCP room probes in flight at once
#macro NET_PROBE_TIMEOUT 1500 // ms before an unanswered TCP probe is closed
#macro NET_PEERS_MAX 16      // friends remembered for direct room queries
#macro NET_CODE_ALPHABET "ABCDEFGHJKLMNPQRSTUVWXYZ" // room code letters (no I / O)
#macro NET_PROTOCOL 8
#macro NET_MAX_PLAYERS 4

function network_init_manager(state) {
    state.net_username = "Operative" + string(irandom_range(100, 999));
    state.net_mode = "none"; // "none" | "host" | "client"
    state.net_server_socket = -1;
    state.net_client_socket = -1;
    state.net_udp_listener = -1;
    state.net_udp_broadcaster = -1;
    state.net_udp_query = -1;       // host: answers direct room queries
    state.net_udp_scanner = -1;     // browser: sends direct room queries
    state.net_udp_mcast_tx = -1;    // host: IPv6 multicast beacons
    state.net_udp_mcast_rx = -1;    // browser: hears IPv6 multicast beacons
    state.net_mcast_seen = false;   // a multicast beacon has arrived (diagnostics)
    state.net_scan_queue = [];      // browser: the few addresses asked directly (this PC + remembered friends)
    state.net_peers = network_peers_load();
    state.net_whoami_nonce = "";
    state.net_whoami_timer = 0;
    state.net_local_ips = [];
    state.net_probes = [];          // browser: TCP room probes in flight [{ sock, ip, t0, sent }]
    state.net_probe_timer = 0;
    state.net_scan_timer = 0;
    state.net_room_id = "";
    state.net_clients = [];          // Host only: [ { socket, peer, joined, p_idx, name } ]
    state.net_lobby_players = [];    // Roster: [ { name, is_host, character_id, p_idx, ip, peer } ]
    state.net_discovered_rooms = [];
    state.net_my_player_idx = 0;
    state.net_my_peer = 0;
    state.net_next_peer = 1;
    state.net_direct_ip_input = "";
    state.net_direct_ip_editing = false;
    state.net_username_input = state.net_username;
    state.net_username_editing = false;
    state.net_broadcast_timer = 0;
    state.net_status_message = "";
    state.is_online = false;
    state.is_host = false;
    state.net_error_message = "";
    state.net_error_timer = 0;
    state.net_local_ip = "";
    state.net_host_ip = "";
    // Sync bookkeeping
    state.net_dirty = false;
    state.net_snap_timer = 0;
    state.net_fx_queue = [];
    state.net_snap_seq = 0;
    state.net_last_log_sent = -1;
    state.net_last_popup_seen = -1;
    state.net_last_log_seen = -1;
    state.net_pending_requests = 0;
}

/// @desc Applies network socket configuration (connect timeout so a bad IP doesn't freeze the game)
function network_configure() {
    network_set_config(network_config_connect_timeout, 2500);
}

/// @desc Cleans up all networking sockets safely
function network_cleanup_sockets(state) {
    if (is_array(state[$ "net_clients"])) {
        for (var i = array_length(state.net_clients) - 1; i >= 0; i--) {
            if (state.net_clients[i].socket >= 0) network_destroy(state.net_clients[i].socket);
        }
    }
    if (state.net_server_socket >= 0) { network_destroy(state.net_server_socket); state.net_server_socket = -1; }
    if (state.net_client_socket >= 0) { network_destroy(state.net_client_socket); state.net_client_socket = -1; }
    if (state.net_udp_listener >= 0) { network_destroy(state.net_udp_listener); state.net_udp_listener = -1; }
    if (state.net_udp_broadcaster >= 0) { network_destroy(state.net_udp_broadcaster); state.net_udp_broadcaster = -1; }
    if (state.net_udp_query >= 0) { network_destroy(state.net_udp_query); state.net_udp_query = -1; }
    if (state.net_udp_scanner >= 0) { network_destroy(state.net_udp_scanner); state.net_udp_scanner = -1; }
    if (state.net_udp_mcast_tx >= 0) { network_destroy(state.net_udp_mcast_tx); state.net_udp_mcast_tx = -1; }
    if (state.net_udp_mcast_rx >= 0) { network_destroy(state.net_udp_mcast_rx); state.net_udp_mcast_rx = -1; }
    state.net_scan_queue = [];
    network_probes_clear(state);
    state.net_clients = [];
    state.net_mode = "none";
    state.is_online = false;
    state.is_host = false;
    state.net_fx_queue = [];
    state.net_dirty = false;
}

/// @desc Graceful shutdown on game exit: notifies connected players and closes all sockets cleanly
function network_shutdown(state) {
    if (is_undefined(state) || !is_struct(state)) return;
    if (state[$ "is_host"] ?? false) {
        network_broadcast_to_all_clients(state, { type: "room_closed", reason: "The host closed the game." });
    }
    network_cleanup_sockets(state);
}

/// @desc Best-effort lookup of this machine's LAN IPv4 address (for the "join by IP" hint)
function network_guess_local_ip() {
    var host = environment_get_variable("COMPUTERNAME");
    if (host == "") return "";
    var ip = network_resolve(host);
    return network_valid_lan_ip(ip) ? ip : "";
}

/// @desc A usable IPv4 address on the local network (not loopback, link-local or broadcast)
function network_valid_lan_ip(ip) {
    if (!is_string(ip) || string_count(".", ip) != 3 || string_count(":", ip) > 0) return false;
    var parts = string_split(ip, ".");
    if (array_length(parts) != 4) return false;
    for (var i = 0; i < 4; i++) {
        if (string_length(parts[i]) == 0 || string_length(string_digits(parts[i])) != string_length(parts[i])) return false;
        if (real(parts[i]) > 255) return false;
    }
    var a = real(parts[0]), b = real(parts[1]);
    if (a == 0 || a == 127 || a >= 224 || (a == 169 && b == 254)) return false;
    return true;
}

/// @desc Starts finding this PC's own address. Looking up the PC's name works on most machines;
/// as a fallback the game broadcasts a "whoami" and reads the sender address of its own echo.
function network_local_ip_begin(state) {
    state.net_local_ips = [];
    state.net_local_ip = "";
    if (!(state[$ "net_test_no_resolve"] ?? false)) network_note_local_ip(state, network_guess_local_ip());
    state.net_whoami_nonce = string(irandom(999999999));
    state.net_whoami_timer = 0;
    network_whoami_send(state);
}

function network_whoami_send(state) {
    var msg = { type: "whoami", nonce: state.net_whoami_nonce };
    if (state.net_mode == "host") {
        if (state.net_udp_broadcaster >= 0 && state.net_udp_query >= 0) network_broadcast_udp(state.net_udp_broadcaster, NET_PORT_QUERY, msg);
    } else if (state.net_udp_scanner >= 0 && state.net_udp_listener >= 0) {
        network_broadcast_udp(state.net_udp_scanner, NET_PORT_UDP, msg);
    }
}

/// @desc Records one of this PC's addresses: shown (with its room code) to the host's friends
function network_note_local_ip(state, ip) {
    if (!network_valid_lan_ip(ip)) return;
    for (var i = 0; i < array_length(state.net_local_ips); i++) if (state.net_local_ips[i] == ip) return;
    array_push(state.net_local_ips, ip);
    if (state.net_local_ip == "") state.net_local_ip = ip;
    if (state.net_mode == "host") {
        if (array_length(state.net_lobby_players) > 0 && state.net_lobby_players[0].ip == "127.0.0.1") {
            state.net_lobby_players[0].ip = state.net_local_ip;
            network_broadcast_lobby(state);
        }
    }
}

/// @desc Room code: the last two numbers of the host's address as 4 letters (10.48.130.25 -> "BTXV").
/// Friends on the same Wi-Fi share the first two numbers, so the code is all they need to type.
function network_room_code(ip) {
    if (!network_valid_lan_ip(ip)) return "";
    var p = string_split(ip, ".");
    var v = real(p[2]) * 256 + real(p[3]);
    var code = "";
    repeat (4) { code = string_char_at(NET_CODE_ALPHABET, (v mod 24) + 1) + code; v = v div 24; }
    return code;
}

/// @desc What the player typed in the Direct box -> an address to connect to ("" if unusable; sets an error)
function network_direct_target(state, txt) {
    txt = string_trim(txt);
    if (txt == "") return "";
    if (string_count(".", txt) > 0 || string_count(":", txt) > 0 || string_lower(txt) == "localhost") return txt;
    var code = string_upper(string_replace_all(string_replace_all(txt, "-", ""), " ", ""));
    var v = -1;
    if (string_length(code) == 4) {
        v = 0;
        for (var i = 1; i <= 4; i++) {
            var k = string_pos(string_char_at(code, i), NET_CODE_ALPHABET);
            if (k == 0) { v = -1; break; }
            v = v * 24 + (k - 1);
        }
    }
    if (v < 0 || v > 65535) {
        state.net_error_message = "\"" + txt + "\" isn't a room code. Codes are 4 letters (like BTXV), or type the host's full IP.";
        state.net_error_timer = 300;
        return "";
    }
    if (state.net_local_ip == "") {
        state.net_error_message = "Couldn't work out your own network yet - type the host's full IP instead of the code.";
        state.net_error_timer = 300;
        return "";
    }
    var lp = string_split(state.net_local_ip, ".");
    return lp[0] + "." + lp[1] + "." + string(v div 256) + "." + string(v mod 256);
}

// Remembered friends: everyone you've played with is asked directly next time (a few addresses, never a sweep)
function network_peers_load() {
    var arr = [];
    ini_open("lan.ini");
    for (var i = 0; i < NET_PEERS_MAX; i++) {
        var ip = ini_read_string("friends", "ip" + string(i), "");
        if (network_valid_lan_ip(ip)) array_push(arr, ip);
    }
    ini_close();
    return arr;
}

function network_peers_save(state) {
    ini_open("lan.ini");
    ini_section_delete("friends");
    for (var i = 0; i < array_length(state.net_peers); i++) ini_write_string("friends", "ip" + string(i), state.net_peers[i]);
    ini_close();
}

/// @desc Client: remembers everyone in the room, so their rooms show up next time too
function network_remember_squad(state) {
    for (var i = 0; i < array_length(state.net_lobby_players); i++) {
        var lp = state.net_lobby_players[i];
        if (lp.peer != state.net_my_peer && !array_contains(state.net_peers, lp.ip)) network_peers_remember(state, lp.ip);
    }
}

function network_peers_remember(state, ip) {
    if (!network_valid_lan_ip(ip)) return;
    for (var i = 0; i < array_length(state.net_local_ips); i++) if (state.net_local_ips[i] == ip) return; // that's this PC
    for (var j = array_length(state.net_peers) - 1; j >= 0; j--) if (state.net_peers[j] == ip) array_delete(state.net_peers, j, 1);
    array_insert(state.net_peers, 0, ip);
    if (array_length(state.net_peers) > NET_PEERS_MAX) array_resize(state.net_peers, NET_PEERS_MAX);
    network_peers_save(state);
}

/// @desc Multicast sockets: IPv6 group beacons get through some networks that drop IPv4 broadcasts
function network_mcast_open(state, as_host) {
    try {
        if (as_host) {
            state.net_udp_mcast_tx = network_create_socket(network_socket_udp);
            if (state.net_udp_mcast_tx >= 0) network_set_config(network_config_enable_multicast, state.net_udp_mcast_tx);
        } else {
            state.net_udp_mcast_rx = network_create_server(network_socket_udp, NET_PORT_MCAST, 10);
            if (state.net_udp_mcast_rx >= 0) network_set_config(network_config_enable_multicast, state.net_udp_mcast_rx);
        }
    } catch (e) {
        // Multicast is a bonus: broadcasts, remembered friends and room codes still work
        if (state.net_udp_mcast_tx >= 0) { network_destroy(state.net_udp_mcast_tx); state.net_udp_mcast_tx = -1; }
        if (state.net_udp_mcast_rx >= 0) { network_destroy(state.net_udp_mcast_rx); state.net_udp_mcast_rx = -1; }
    }
}

// =============================================================================
// LOBBY: HOSTING, BROWSING, JOINING
// =============================================================================
function network_start_hosting(state) {
    network_cleanup_sockets(state);
    network_configure();

    state.net_server_socket = network_create_server(network_socket_tcp, NET_PORT_TCP, NET_MAX_PLAYERS + 24); // extra room for short-lived discovery probes; the lobby still caps at 4
    if (state.net_server_socket < 0) {
        state.net_error_message = "Couldn't open port " + string(NET_PORT_TCP) + " - is another copy of the game already hosting?";
        state.net_error_timer = 240;
        game_play_sfx("error");
        return false;
    }
    state.net_udp_broadcaster = network_create_socket(network_socket_udp);
    state.net_udp_query = network_create_server(network_socket_udp, NET_PORT_QUERY, NET_MAX_PLAYERS * 4); // -1 if busy: beacons still work
    state.net_room_id = string(irandom(999999)) + "-" + string(current_time);
    network_mcast_open(state, true);

    state.net_mode = "host";
    state.is_online = true;
    state.is_host = true;
    state.net_my_player_idx = 0;
    state.net_my_peer = 0;
    state.net_next_peer = 1;
    state.net_lobby_players = [
        { name: state.net_username, is_host: true, character_id: "default", p_idx: 0, ip: "127.0.0.1", peer: 0 }
    ];
    network_local_ip_begin(state);
    state.net_broadcast_timer = 999; // beacon immediately
    ui_transition_to(state, "online_lobby");
    game_play_sfx("click");
    return true;
}

function network_start_browsing(state) {
    network_cleanup_sockets(state);
    network_configure();
    state.net_discovered_rooms = [];
    state.net_udp_listener = network_create_server(network_socket_udp, NET_PORT_UDP, 10);
    if (state.net_udp_listener < 0) {
        state.net_status_message = "UDP " + string(NET_PORT_UDP) + " is busy (another copy of the game?) - searching over TCP only.";
    } else {
        state.net_status_message = "Listening for rooms on your Wi-Fi...";
    }
    network_mcast_open(state, false);
    network_scan_begin(state);
    ui_transition_to(state, "online_browser");
    return true;
}

/// @desc Browser: clears the room list and searches again
function network_refresh_rooms(state) {
    state.net_discovered_rooms = [];
    network_scan_begin(state);
}

/// @desc Browser: asks this PC and every remembered friend directly whether they are hosting.
/// That's a handful of addresses: sweeping the whole network gets you kicked off campus Wi-Fi.
function network_scan_begin(state) {
    if (state.net_udp_scanner < 0) state.net_udp_scanner = network_create_socket(network_socket_udp);
    network_probes_clear(state);
    state.net_scan_queue = ["127.0.0.1"]; // a room hosted on this same PC
    for (var i = 0; i < array_length(state.net_peers); i++) array_push(state.net_scan_queue, state.net_peers[i]);
    state.net_scan_timer = 999;  // ask right away
    state.net_probe_timer = 0;
    network_local_ip_begin(state);
}

// TCP probes: connect to the room port, ask for the room details, hang up
function network_probe_start(state, ip) {
    var sock = network_create_socket(network_socket_tcp);
    if (sock < 0) return false;
    if (network_connect_async(sock, ip, NET_PORT_TCP) < 0) { network_destroy(sock); return false; }
    array_push(state.net_probes, { sock: sock, ip: ip, t0: current_time, sent: false });
    return true;
}

function network_probe_find(state, sock) {
    for (var i = 0; i < array_length(state.net_probes); i++) if (state.net_probes[i].sock == sock) return i;
    return -1;
}

function network_probe_close(state, idx) {
    network_destroy(state.net_probes[idx].sock);
    array_delete(state.net_probes, idx, 1);
}

function network_probes_clear(state) {
    if (!is_array(state[$ "net_probes"])) { state.net_probes = []; return; }
    for (var i = array_length(state.net_probes) - 1; i >= 0; i--) network_destroy(state.net_probes[i].sock);
    state.net_probes = [];
}

/// @desc The room details a host announces (broadcast beacon or direct answer)
function network_room_info(state, reply = false) {
    return {
        type: "room_beacon",
        reply: reply, // true when answering a direct query
        protocol: NET_PROTOCOL,
        room_id: state.net_room_id,
        room_name: state.net_username + "'s Outpost",
        host_name: state.net_username,
        players: array_length(state.net_lobby_players),
        max_players: NET_MAX_PLAYERS,
        port: NET_PORT_TCP,
        ip: state.net_local_ip, // multicast beacons arrive from an IPv6 address: this is the one to connect to
        code: network_room_code(state.net_local_ip)
    };
}

function network_connect_to_room(state, target_ip, target_port = NET_PORT_TCP) {
    network_cleanup_sockets(state);
    network_configure();

    state.net_client_socket = network_create_socket(network_socket_tcp);
    if (state.net_client_socket < 0) {
        state.net_error_message = "Failed to create network socket.";
        state.net_error_timer = 240;
        return false;
    }
    var res = network_connect(state.net_client_socket, target_ip, target_port);
    if (res < 0) {
        state.net_error_message = "No room answered at " + target_ip + ". Check the IP and that you're on the same Wi-Fi.";
        state.net_error_timer = 300;
        network_cleanup_sockets(state);
        network_start_browsing(state);
        game_play_sfx("error");
        return false;
    }
    state.net_mode = "client";
    state.is_online = true;
    state.is_host = false;
    state.net_host_ip = target_ip;
    state.net_lobby_players = [];
    state.net_status_message = "Connecting to host...";
    network_send_json(state.net_client_socket, {
        type: "join_request",
        protocol: NET_PROTOCOL,
        username: state.net_username,
        host_ip: target_ip // lets a host that couldn't detect its own address show it to the others
    });
    ui_transition_to(state, "online_lobby");
    game_play_sfx("click");
    return true;
}

/// @desc Leave the current room (client) or close it (host) and go back to the browser
function network_leave_room(state) {
    if (state.is_host) {
        network_broadcast_to_all_clients(state, { type: "room_closed", reason: "The host closed the room." });
    }
    network_cleanup_sockets(state);
    state.net_lobby_players = [];
    network_start_browsing(state);
}

// =============================================================================
// LOW LEVEL SEND HELPERS
// =============================================================================
function network_send_json(sock, struct_data) {
    if (sock < 0) return false;
    var json_str = json_stringify(struct_data);
    var buf = buffer_create(string_byte_length(json_str) + 1, buffer_fixed, 1);
    buffer_write(buf, buffer_string, json_str);
    var res = network_send_packet(sock, buf, buffer_tell(buf));
    buffer_delete(buf);
    return (res >= 0);
}

function network_broadcast_udp(sock, port, struct_data) {
    if (sock < 0) return false;
    var json_str = json_stringify(struct_data);
    var buf = buffer_create(string_byte_length(json_str) + 1, buffer_fixed, 1);
    buffer_write(buf, buffer_string, json_str);
    network_send_broadcast(sock, port, buf, buffer_tell(buf));
    buffer_delete(buf);
    return true;
}

/// @desc One JSON datagram to one address
function network_send_udp_json(sock, ip, port, struct_data) {
    if (sock < 0) return false;
    var json_str = json_stringify(struct_data);
    var buf = buffer_create(string_byte_length(json_str) + 1, buffer_fixed, 1);
    buffer_write(buf, buffer_string, json_str);
    var res = network_send_udp(sock, ip, port, buf, buffer_tell(buf));
    buffer_delete(buf);
    return (res >= 0);
}

function network_broadcast_to_all_clients(state, struct_data, exclude_socket = -1) {
    if (!state.is_host) return;
    // Serialize once, send to everyone
    var json_str = json_stringify(struct_data);
    var buf = buffer_create(string_byte_length(json_str) + 1, buffer_fixed, 1);
    buffer_write(buf, buffer_string, json_str);
    var sz = buffer_tell(buf);
    for (var i = 0; i < array_length(state.net_clients); i++) {
        var cl = state.net_clients[i];
        if (cl.socket != exclude_socket && cl.socket >= 0 && cl.joined) {
            network_send_packet(cl.socket, buf, sz);
        }
    }
    buffer_delete(buf);
}

function network_broadcast_lobby(state) {
    network_broadcast_to_all_clients(state, { type: "lobby", lobby: state.net_lobby_players });
}

/// @desc Host: private message to one operative (e.g. "not enough energy" for a rejected request)
function network_host_send_notice(state, p_idx, text) {
    for (var c = 0; c < array_length(state.net_clients); c++) {
        var cl = state.net_clients[c];
        if (cl.joined && cl.p_idx == p_idx) {
            network_send_json(cl.socket, { type: "notice", text: text });
            return;
        }
    }
}

/// @desc Client: sends a gameplay request to the host
function network_send_request(state, action, args) {
    if (state.net_client_socket < 0) return;
    state.net_pending_requests++;
    network_send_json(state.net_client_socket, { type: "req", a: action, args: args });
}

// =============================================================================
// STEP: BEACONS, DISCOVERY PRUNING, SNAPSHOT STREAMING
// =============================================================================
function network_step_update(state) {
    if (state.net_error_timer > 0) state.net_error_timer--;

    // Host: UDP room beacon (~2x per second) while in the lobby
    if (state.net_mode == "host" && state.screen == "online_lobby") {
        if (array_length(state.net_local_ips) == 0) {
            state.net_whoami_timer++;
            if (state.net_whoami_timer >= 90) { state.net_whoami_timer = 0; network_whoami_send(state); }
        }
        state.net_broadcast_timer++;
        if (state.net_broadcast_timer >= 30 && state.net_udp_broadcaster >= 0) {
            state.net_broadcast_timer = 0;
            var info = network_room_info(state);
            network_broadcast_udp(state.net_udp_broadcaster, NET_PORT_UDP, info);
            if (state.net_udp_mcast_tx >= 0) network_broadcast_udp(state.net_udp_mcast_tx, NET_PORT_MCAST, info);
        }
    }

    // Browser: ask this PC, remembered friends and the rooms already listed, every 1.5 s (a few packets)
    if (state.screen == "online_browser" && state.net_udp_scanner >= 0) {
        var ask = [];
        for (var a = 0; a < array_length(state.net_scan_queue); a++) array_push(ask, state.net_scan_queue[a]);
        for (var kr = 0; kr < array_length(state.net_discovered_rooms); kr++) {
            var rip = state.net_discovered_rooms[kr].ip;
            if (!array_contains(ask, rip)) array_push(ask, rip);
        }
        state.net_scan_timer++;
        if (state.net_scan_timer >= 90) {
            state.net_scan_timer = 0;
            for (var u = 0; u < array_length(ask); u++) network_send_udp_json(state.net_udp_scanner, ask[u], NET_PORT_QUERY, { type: "room_query", protocol: NET_PROTOCOL });
        }
        // The same few addresses over TCP, in case a network passes TCP but not UDP
        for (var probe_i = array_length(state.net_probes) - 1; probe_i >= 0; probe_i--) {
            if (current_time - state.net_probes[probe_i].t0 > NET_PROBE_TIMEOUT) network_probe_close(state, probe_i);
        }
        state.net_probe_timer--;
        if (state.net_probe_timer <= 0) {
            state.net_probe_timer = 180;
            for (var tp = 0; tp < array_length(ask) && array_length(state.net_probes) < NET_PROBE_MAX; tp++) {
                var busy = false;
                for (var q2 = 0; q2 < array_length(state.net_probes); q2++) if (state.net_probes[q2].ip == ask[tp]) busy = true;
                if (!busy) network_probe_start(state, ask[tp]);
            }
        }
        // Keep asking (one broadcast every 1.5 s) until our own address is known
        if (array_length(state.net_local_ips) == 0) {
            state.net_whoami_timer++;
            if (state.net_whoami_timer >= 90) { state.net_whoami_timer = 0; network_whoami_send(state); }
        }
    }

    // Browser: prune rooms that stopped answering
    if (state.screen == "online_browser") {
        for (var r = array_length(state.net_discovered_rooms) - 1; r >= 0; r--) {
            if (current_time - state.net_discovered_rooms[r].last_seen > 6000) {
                array_delete(state.net_discovered_rooms, r, 1);
            }
        }
    }

    // Host: stream state snapshots during a match
    if (state.net_mode == "host" && state.screen == "game") {
        state.net_snap_timer++;
        var in_combat = (state.phase == "combat_weapons" || state.phase == "combat_aliens");
        var animating = in_combat && (array_length(state.combat_player_projectiles) > 0 || array_length(state.combat_projectiles) > 0 || state.combat_subphase == "alien_attacks");
        var interval = animating ? 3 : 2;
        if ((state.net_dirty || array_length(state.net_fx_queue) > 0 || animating) && state.net_snap_timer >= interval) {
            network_host_send_snapshot(state);
        } else if (state.net_snap_timer >= 90) {
            network_host_send_snapshot(state); // heartbeat
        }
    }
}

function network_host_send_snapshot(state) {
    var include_logs = (state.log_counter != state.net_last_log_sent);
    var snap = net_snapshot_build(state, include_logs);
    snap.type = "snap";
    snap.fx = state.net_fx_queue;
    network_broadcast_to_all_clients(state, snap);
    state.net_fx_queue = [];
    state.net_last_log_sent = state.log_counter;
    state.net_dirty = false;
    state.net_snap_timer = 0;
}

// =============================================================================
// ASYNC NETWORK EVENT
// =============================================================================
function network_handle_async(state, load_map) {
    var net_type = load_map[? "type"];
    var sock_id = load_map[? "id"];
    var ip_from = load_map[? "ip"] ?? "127.0.0.1";
    var port_from = load_map[? "port"] ?? NET_PORT_UDP;

    switch (net_type) {
        case network_type_connect: {
            if (!state.is_host) break;
            var new_socket = load_map[? "socket"];
            if (array_length(state.net_lobby_players) >= NET_MAX_PLAYERS || state.screen == "game") {
                network_send_json(new_socket, { type: "join_reject", reason: (state.screen == "game") ? "That mission is already in progress." : "That room is full (4/4)." });
                break;
            }
            array_push(state.net_clients, { socket: new_socket, peer: state.net_next_peer, joined: false, p_idx: -1, name: "", ip: ip_from });
            state.net_next_peer++;
            break;
        }

        case network_type_non_blocking_connect: {
            var pidx = network_probe_find(state, sock_id);
            if (pidx < 0) break;
            if ((load_map[? "succeeded"] ?? 0) == 1) {
                network_send_json(sock_id, { type: "room_query", protocol: NET_PROTOCOL });
                state.net_probes[pidx].sent = true;
                state.net_probes[pidx].t0 = current_time;
            } else {
                network_probe_close(state, pidx);
            }
            break;
        }

        case network_type_disconnect: {
            var dis_socket = load_map[? "socket"];
            var dprobe = network_probe_find(state, dis_socket);
            if (dprobe < 0) dprobe = network_probe_find(state, sock_id);
            if (dprobe >= 0) { network_probe_close(state, dprobe); break; }
            if (state.is_host) {
                network_host_on_client_lost(state, dis_socket);
            } else if (state.net_mode == "client") {
                network_client_lost_host(state, "Lost connection to the host.");
            }
            break;
        }

        case network_type_data: {
            var buf = load_map[? "buffer"];
            if (is_undefined(buf)) break;
            buffer_seek(buf, buffer_seek_start, 0);
            var raw_str = buffer_read(buf, buffer_string);
            var msg = undefined;
            try { msg = json_parse(raw_str); } catch (e) { break; }
            if (!is_struct(msg) || !variable_struct_exists(msg, "type")) break;

            // Room discovery datagrams
            if (msg.type == "room_query") {
                if (state.net_mode == "host" && state.screen == "online_lobby") {
                    if (sock_id == state.net_udp_query) network_send_udp_json(state.net_udp_query, ip_from, port_from, network_room_info(state, true));
                    else network_send_json(sock_id, network_room_info(state, true)); // asked over a TCP probe
                }
                break;
            }
            if (msg.type == "whoami") {
                if (string(msg[$ "nonce"] ?? "") == state.net_whoami_nonce) network_note_local_ip(state, ip_from);
                break;
            }
            var from_probe = network_probe_find(state, sock_id);
            if (from_probe >= 0) {
                if (msg.type == "room_beacon") network_client_on_message(state, sock_id, ip_from, msg);
                if (msg.type == "room_beacon" || msg.type == "join_reject") {
                    from_probe = network_probe_find(state, sock_id);
                    if (from_probe >= 0) network_probe_close(state, from_probe);
                }
                break;
            }

            if (state.is_host) network_host_on_message(state, sock_id, ip_from, msg);
            else network_client_on_message(state, sock_id, ip_from, msg);
            break;
        }
    }
}

function network_host_find_client(state, sock) {
    for (var c = 0; c < array_length(state.net_clients); c++) {
        if (state.net_clients[c].socket == sock) return c;
    }
    return -1;
}

function network_host_reindex_lobby(state) {
    for (var lp = 0; lp < array_length(state.net_lobby_players); lp++) {
        state.net_lobby_players[lp].p_idx = lp;
    }
}

function network_host_on_client_lost(state, sock) {
    var ci = network_host_find_client(state, sock);
    if (ci < 0) return;
    var cl = state.net_clients[ci];
    array_delete(state.net_clients, ci, 1);
    if (!cl.joined) return;

    if (state.screen == "game") {
        // Mid-mission: the operative stays on the board but is marked offline and can't hold up the squad
        if (cl.p_idx >= 0 && cl.p_idx < state.num_players) {
            var pl = state.players[cl.p_idx];
            pl.disconnected = true;
            pl.ended_turn = true;
            pl.energy = 0;
            game_log(state, pl.name + " lost connection. Their operative will stand by.");
            state.net_dirty = true;
            if (!is_undefined(state[$ "volley"]) && state.volley.player == cl.p_idx) game_volley_end(state); // don't leave the squad stuck on their attack screen
            if (state.phase == "player_actions" && game_check_all_players_ready(state)) {
                game_online_all_ready(state);
            }
        }
    } else {
        for (var lp = 0; lp < array_length(state.net_lobby_players); lp++) {
            if (state.net_lobby_players[lp].peer == cl.peer) { array_delete(state.net_lobby_players, lp, 1); break; }
        }
        network_host_reindex_lobby(state);
        network_broadcast_lobby(state);
        state.net_status_message = cl.name + " left the room.";
    }
}

function network_client_lost_host(state, reason) {
    var was_in_game = (state.screen == "game");
    network_cleanup_sockets(state);
    state.net_error_message = reason;
    state.net_error_timer = 300;
    state.modal = undefined;
    if (was_in_game) {
        game_reset_match(state);
    }
    network_start_browsing(state);
    game_play_sfx("error");
}

// -----------------------------------------------------------------------------
// HOST MESSAGE HANDLING
// -----------------------------------------------------------------------------
function network_host_on_message(state, sock, ip_from, msg) {
    var t = msg.type;

    // UDP traffic is ignored by the host (it only sends beacons)
    if (t == "room_beacon") return;

    var ci = network_host_find_client(state, sock);
    if (ci < 0) return;
    var cl = state.net_clients[ci];

    if (t == "join_request") {
        var proto = msg[$ "protocol"] ?? 0;
        if (proto != NET_PROTOCOL) {
            network_send_json(sock, { type: "join_reject", reason: "Version mismatch - make sure everyone runs the same build of the game." });
            return;
        }
        if (state.screen == "game") {
            network_send_json(sock, { type: "join_reject", reason: "That mission is already in progress." });
            return;
        }
        if (array_length(state.net_lobby_players) >= NET_MAX_PLAYERS) {
            network_send_json(sock, { type: "join_reject", reason: "That room is full (4/4)." });
            return;
        }
        var nm = string_copy(string_trim(string(msg[$ "username"] ?? "Operative")), 1, 14);
        if (nm == "") nm = "Operative";
        // Avoid duplicate callsigns so the squad can tell everyone apart
        var base_nm = nm; var dup_n = 2; var clash = true;
        while (clash) {
            clash = false;
            for (var lp = 0; lp < array_length(state.net_lobby_players); lp++) {
                if (string_lower(state.net_lobby_players[lp].name) == string_lower(nm)) { clash = true; break; }
            }
            if (clash) { nm = string_copy(base_nm, 1, 12) + string(dup_n); dup_n++; }
        }
        cl.joined = true;
        cl.name = nm;
        network_note_local_ip(state, string(msg[$ "host_ip"] ?? ""));
        network_peers_remember(state, ip_from);
        array_push(state.net_lobby_players, { name: nm, is_host: false, character_id: "default", p_idx: array_length(state.net_lobby_players), ip: ip_from, peer: cl.peer });
        network_send_json(sock, { type: "join_accept", peer: cl.peer, lobby: state.net_lobby_players, host_name: state.net_username });
        network_broadcast_lobby(state);
        state.net_status_message = nm + " joined the room.";
        game_play_sfx("join");
        return;
    }

    if (!cl.joined) return;

    if (t == "lobby_char") {
        if (state.screen != "online_lobby") return;
        var req_cid = string(msg[$ "character_id"] ?? "default");
        var my_lp = -1;
        for (var lp = 0; lp < array_length(state.net_lobby_players); lp++) if (state.net_lobby_players[lp].peer == cl.peer) my_lp = lp;
        if (my_lp >= 0 && network_class_available(state, req_cid, my_lp)) {
            state.net_lobby_players[my_lp].character_id = req_cid;
        }
        // Always answer with the authoritative roster (rejections snap the client back)
        network_broadcast_lobby(state);
        return;
    }

    if (t == "req") {
        if (state.screen != "game") return;
        if (cl.p_idx < 0 || cl.p_idx >= state.num_players) return;
        var a = string(msg[$ "a"] ?? "");
        var args = msg[$ "args"] ?? {};
        if (!is_struct(args)) args = {};
        game_execute_action(state, cl.p_idx, a, args);
        // Even a rejected request gets a fresh snapshot so the client UI stays truthful
        state.net_dirty = true;
        return;
    }
}

function network_class_available(state, cid, my_lp) {
    if (cid == "default") return true;
    var classes = game_get_character_classes();
    var exists = false;
    for (var c = 0; c < array_length(classes); c++) if (classes[c].id == cid) exists = true;
    if (!exists) return false;
    for (var lp = 0; lp < array_length(state.net_lobby_players); lp++) {
        if (lp != my_lp && state.net_lobby_players[lp].character_id == cid) return false;
    }
    return true;
}

// -----------------------------------------------------------------------------
// CLIENT MESSAGE HANDLING
// -----------------------------------------------------------------------------
function network_client_on_message(state, sock, ip_from, msg) {
    var t = msg.type;

    if (t == "room_beacon") {
        if (state.screen != "online_browser") return;
        var proto = msg[$ "protocol"] ?? 0;
        var rid = string(msg[$ "room_id"] ?? "");
        var direct = msg[$ "reply"] ?? false;
        var via_mcast = (sock == state.net_udp_mcast_rx);
        if (via_mcast) state.net_mcast_seen = true;
        if (!direct && !via_mcast && (state[$ "net_test_drop_broadcast"] ?? false)) return; // autotest: behave like campus Wi-Fi
        if ((state[$ "net_test_tcp_only"] ?? false) && network_probe_find(state, sock) < 0) return; // autotest: UDP blocked entirely
        // Connect to the IPv4 address the host announces when the packet came over IPv6 or loopback
        var adv_ip = string(msg[$ "ip"] ?? "");
        if ((!network_valid_lan_ip(ip_from) || string_pos("127.", ip_from) == 1) && network_valid_lan_ip(adv_ip)) ip_from = adv_ip;
        if (!network_valid_lan_ip(ip_from) && string_pos("127.", ip_from) != 1) return; // nothing we could connect to
        var found = false;
        for (var r = 0; r < array_length(state.net_discovered_rooms); r++) {
            var rm = state.net_discovered_rooms[r];
            var same = (rid != "") ? (rm.room_id == rid) : (rm.ip == ip_from && rm.port == msg.port);
            if (same) {
                // The same room can answer from 127.0.0.1 and from its Wi-Fi address: friends need the Wi-Fi one
                if (string_pos("127.", rm.ip) == 1 && string_pos("127.", ip_from) != 1) rm.ip = ip_from;
                rm.room_name = msg.room_name; rm.host_name = msg.host_name;
                rm.players = msg.players; rm.max_players = msg.max_players;
                rm.last_seen = current_time; rm.compatible = (proto == NET_PROTOCOL);
                rm.direct = rm.direct || direct;
                rm.code = string(msg[$ "code"] ?? "");
                found = true;
                break;
            }
        }
        if (!found) {
            array_push(state.net_discovered_rooms, {
                ip: ip_from, port: msg.port, room_id: rid, direct: direct, code: string(msg[$ "code"] ?? ""), room_name: msg.room_name, host_name: msg.host_name,
                players: msg.players, max_players: msg.max_players, last_seen: current_time, compatible: (proto == NET_PROTOCOL)
            });
            game_play_sfx("hover", 0.6);
        }
        return;
    }

    if (state.net_mode != "client" || sock != state.net_client_socket) return;

    switch (t) {
        case "join_accept":
            state.net_my_peer = msg.peer;
            state.net_lobby_players = msg.lobby;
            network_client_sync_my_index(state);
            network_peers_remember(state, state.net_host_ip);
            network_remember_squad(state);
            state.net_status_message = "Connected to " + string(msg[$ "host_name"] ?? "host") + "'s room.";
            game_play_sfx("join");
            break;
        case "join_reject":
            network_client_lost_host(state, msg[$ "reason"] ?? "The host rejected the connection.");
            break;
        case "room_closed":
            network_client_lost_host(state, msg[$ "reason"] ?? "The host closed the room.");
            break;
        case "lobby":
            state.net_lobby_players = msg.lobby;
            network_client_sync_my_index(state);
            network_remember_squad(state);
            break;
        case "start":
            state.net_lobby_players = msg.lobby;
            network_client_sync_my_index(state);
            game_reset_match(state);
            state.net_last_log_seen = -1;
            state.net_last_popup_seen = -1;
            net_snapshot_apply(state, msg.snap);
            ui_transition_to(state, "game");
            state.modal = undefined;
            game_play_sfx("wave");
            break;
        case "snap":
            if (state.screen == "game") {
                state.net_pending_requests = 0;
                net_snapshot_apply(state, msg);
                var fx = msg[$ "fx"];
                if (is_array(fx)) {
                    for (var i = 0; i < array_length(fx); i++) game_fx_apply(state, fx[i]);
                }
            }
            break;
        case "notice":
            state.toast_message = string(msg[$ "text"] ?? "");
            state.toast_timer = 150;
            state.toast_is_error = true;
            game_play_sfx("error");
            break;
        case "return_lobby":
            state.net_lobby_players = msg.lobby;
            network_client_sync_my_index(state);
            state.modal = undefined;
            game_reset_match(state);
            ui_transition_to(state, "online_lobby");
            break;
    }
}

function network_client_sync_my_index(state) {
    for (var lp = 0; lp < array_length(state.net_lobby_players); lp++) {
        if (state.net_lobby_players[lp].peer == state.net_my_peer) {
            state.net_my_player_idx = lp;
            return;
        }
    }
}

// =============================================================================
// LOBBY ACTIONS
// =============================================================================
function network_lobby_change_character(state, new_char_id) {
    var my_idx = state.net_my_player_idx;
    if (state.is_host) {
        if (my_idx >= 0 && my_idx < array_length(state.net_lobby_players) && network_class_available(state, new_char_id, my_idx)) {
            state.net_lobby_players[my_idx].character_id = new_char_id;
            network_broadcast_lobby(state);
        }
    } else {
        // Optimistic local update; the host's roster reply is authoritative
        if (my_idx >= 0 && my_idx < array_length(state.net_lobby_players)) {
            state.net_lobby_players[my_idx].character_id = new_char_id;
        }
        network_send_json(state.net_client_socket, { type: "lobby_char", character_id: new_char_id });
    }
}

/// @desc Host launches the mission (2-4 operatives)
function network_host_start_mission(state) {
    if (!state.is_host) return false;
    var p_count = array_length(state.net_lobby_players);
    if (p_count < 2) {
        state.net_error_message = "At least 2 operatives are needed to launch an online mission.";
        state.net_error_timer = 180;
        return false;
    }

    // Fresh match, roster taken from the lobby
    game_reset_match(state);
    var char_classes = game_get_character_classes();
    state.setup_player_count = p_count;
    state.setup_player_names = [];
    state.setup_player_classes = [];
    for (var p = 0; p < p_count; p++) {
        var pl = state.net_lobby_players[p];
        array_push(state.setup_player_names, pl.name);
        var c_idx = 0;
        for (var ci = 0; ci < array_length(char_classes); ci++) if (char_classes[ci].id == pl.character_id) { c_idx = ci; break; }
        array_push(state.setup_player_classes, c_idx);
        // Bind each connected socket to its operative index for the whole mission
        for (var c = 0; c < array_length(state.net_clients); c++) {
            if (state.net_clients[c].peer == pl.peer) state.net_clients[c].p_idx = p;
        }
    }
    game_apply_setup_roster(state);
    state.storage.gold = game_starting_gold(p_count);
    state.net_my_player_idx = 0;
    game_log(state, "Strike team deployed over the local network (" + string(p_count) + " operatives). Good luck!");

    var snap = net_snapshot_build(state, true);
    network_broadcast_to_all_clients(state, { type: "start", lobby: state.net_lobby_players, snap: snap });
    state.net_last_log_sent = state.log_counter;
    state.net_fx_queue = [];

    ui_transition_to(state, "game");
    state.modal = undefined;
    game_play_sfx("wave");
    return true;
}

/// @desc Host sends everyone back to the lobby after a match ends
function network_host_return_to_lobby(state) {
    if (!state.is_host) return;
    game_reset_match(state);
    state.modal = undefined;
    network_broadcast_to_all_clients(state, { type: "return_lobby", lobby: state.net_lobby_players });
    ui_transition_to(state, "online_lobby");
}

// =============================================================================
// SNAPSHOTS
// =============================================================================
function net_weapon_index(state, w) {
    if (is_undefined(w)) return -1;
    for (var i = 0; i < array_length(state.weapons); i++) if (state.weapons[i] == w) return i;
    return -1;
}

/// @desc Serializes every piece of gameplay state the clients need to render the match
function net_snapshot_build(state, include_logs) {
    var players = [];
    for (var p = 0; p < state.num_players; p++) {
        var pl = state.players[p];
        array_push(players, {
            id: pl.id, name: pl.name, character_idx: pl.character_idx, color: pl.color,
            energy: pl.energy, max_energy: pl.max_energy, energy_penalty: pl.energy_penalty,
            node: pl.node, ended_turn: pl.ended_turn, backpack: pl.backpack,
            disconnected: pl[$ "disconnected"] ?? false
        });
    }
    var towers = [];
    for (var t = 0; t < 4; t++) {
        var tw = state.towers[t];
        array_push(towers, { hp: tw.hp, max_hp: tw.max_hp, alive: tw.alive, rebuilt: tw[$ "rebuilt"] ?? false, manual_cooldown: tw.manual_cooldown, manual_powers_this_turn: tw.manual_powers_this_turn, w: net_weapon_index(state, tw.weapon) });
    }
    var pproj = [];
    for (var i = 0; i < array_length(state.combat_player_projectiles); i++) {
        var pp = state.combat_player_projectiles[i];
        array_push(pproj, { tower_idx: pp.tower_idx, target_idx: pp.target_idx, target_uid: pp.target_uid, damage: pp.damage, progress: pp.progress, speed: pp.speed, catalog_id: pp.catalog_id });
    }
    var aproj = [];
    for (var i = 0; i < array_length(state.combat_projectiles); i++) {
        var pr = state.combat_projectiles[i];
        array_push(aproj, { alien_idx: pr.alien_idx, target_tower_idx: pr.target_tower_idx, damage: pr.damage, progress: pr.progress, speed: pr.speed, is_acid_spitter: pr.is_acid_spitter, skips_weapon: pr.skips_weapon, alien_catalog_id: pr.alien.catalog_id });
    }
    state.net_snap_seq += 1;
    var snap = {
        seq: state.net_snap_seq,
        round_number: state.round_number,
        phase: state.phase,
        endless_mode: state.endless_mode,
        num_players: state.num_players,
        players: players,
        towers: towers,
        weapons: state.weapons,
        storage: state.storage,
        blueprints: state.blueprints,
        shop_items: state.shop_available_items,
        shop_deck_count: array_length(state.shop_deck),
        shop_reroll_cost: state.shop_reroll_cost,
        days_without_reroll: state.days_without_reroll,
        rerolled_this_day: state.rerolled_this_day,
        active_town_favor: state.active_town_favor,
        spawn_zone: state.spawn_zone,
        active_zone: state.active_zone,
        log_counter: state.log_counter,
        popup: { seq: state.popup_seq, title: state.turn_popup_title, msg: state.turn_popup_message, color: state.turn_popup_color, timer: state.turn_popup_timer },
        combat: {
            subphase: state.combat_subphase,
            reason: state.combat_concluded_reason,
            speed_2x: state.combat_speed_2x,
            shots: state.tower_weapon_shots,
            max_shots: state.tower_weapon_max_shots,
            used: state.tower_weapon_used,
            selected: state.combat_selected_tower,
            volley_tower: is_undefined(state[$ "volley"]) ? -1 : state.volley.tower,
            overcharge_left: state.overcharge_left,
            volley_player: is_undefined(state[$ "volley"]) ? 0 : state.volley.player,
            volley_paid: is_undefined(state[$ "volley"]) ? false : state.volley.paid,
            volley_salvos: is_undefined(state[$ "volley"]) ? 0 : state.volley.salvos,
            pproj: pproj,
            aproj: aproj
        }
    };
    if (include_logs) {
        var n = min(80, array_length(state.action_logs));
        var logs = array_create(n);
        array_copy(logs, 0, state.action_logs, 0, n);
        snap.logs = logs;
    }
    return snap;
}

/// @desc Client: replaces local gameplay state with the host's snapshot while preserving local animation state
function net_snapshot_apply(state, snap) {
    var classes = game_get_character_classes();
    state.round_number = snap.round_number;
    state.phase = snap.phase;
    state.endless_mode = snap.endless_mode;

    // Players (keep pawn animation fields; animate moves that happened on the host)
    var np = snap.num_players;
    if (array_length(state.players) != np) {
        state.setup_player_count = np;
        state.setup_player_names = [];
        state.setup_player_classes = [];
        for (var p = 0; p < np; p++) {
            array_push(state.setup_player_names, snap.players[p].name);
            array_push(state.setup_player_classes, snap.players[p].character_idx);
        }
        game_apply_setup_roster(state);
    }
    state.num_players = np;
    for (var p = 0; p < np; p++) {
        var sp = snap.players[p];
        var pl = state.players[p];
        var old_node = pl.node;
        pl.name = sp.name;
        pl.character_idx = sp.character_idx;
        pl.character = classes[sp.character_idx % array_length(classes)];
        pl.color = sp.color;
        pl.energy = sp.energy;
        pl.max_energy = sp.max_energy;
        pl.energy_penalty = sp.energy_penalty;
        pl.ended_turn = sp.ended_turn;
        pl.backpack = sp.backpack;
        pl.disconnected = sp.disconnected;
        if (sp.node != old_node && variable_struct_exists(state.nodes, sp.node)) {
            pl.node = sp.node;
            game_player_anim_move(state, pl, old_node, sp.node);
        }
    }

    // Weapons & towers (tower.weapon must reference the same struct as in state.weapons)
    state.weapons = snap.weapons;
    for (var t = 0; t < 4; t++) {
        var st = snap.towers[t];
        var tw = state.towers[t];
        tw.hp = st.hp; tw.max_hp = st.max_hp; tw.alive = st.alive; tw.rebuilt = st[$ "rebuilt"] ?? false;
        tw.manual_cooldown = st.manual_cooldown; tw.manual_powers_this_turn = st.manual_powers_this_turn;
        tw.weapon = (st.w >= 0 && st.w < array_length(state.weapons)) ? state.weapons[st.w] : undefined;
    }

    state.storage = snap.storage;
    state.blueprints = snap.blueprints;
    state.shop_available_items = snap.shop_items;
    for (var i = 0; i < array_length(state.shop_available_items); i++) {
        if (!is_struct(state.shop_available_items[i])) state.shop_available_items[i] = undefined;
    }
    state.shop_deck = array_create(snap.shop_deck_count, 0);
    state.shop_reroll_cost = snap.shop_reroll_cost;
    state.days_without_reroll = snap.days_without_reroll;
    state.rerolled_this_day = snap.rerolled_this_day;
    state.active_town_favor = snap.active_town_favor;

    // Aliens: keep per-alien visual flash timers across snapshots
    var flashes = {};
    for (var a = 0; a < array_length(state.active_zone); a++) {
        var al = state.active_zone[a];
        if ((al[$ "flash"] ?? 0) > 0) flashes[$ string(al.uid)] = al.flash;
    }
    state.spawn_zone = snap.spawn_zone;
    state.active_zone = snap.active_zone;
    for (var a = 0; a < array_length(state.active_zone); a++) {
        var fl = flashes[$ string(state.active_zone[a].uid)];
        if (!is_undefined(fl)) state.active_zone[a].flash = fl;
    }

    // Logs & toast for new entries
    if (variable_struct_exists(snap, "logs")) {
        state.action_logs = snap.logs;
        state.action_log_cache_dirty = true;
    }
    if (snap.log_counter != state.net_last_log_seen) {
        if (state.net_last_log_seen >= 0 && array_length(state.action_logs) > 0) {
            state.toast_message = state.action_logs[0];
            state.toast_timer = 180;
            state.toast_is_error = false;
        }
        state.net_last_log_seen = snap.log_counter;
        state.log_counter = snap.log_counter;
    }

    // Turn popup / banner
    var pop = snap.popup;
    if (pop.seq != state.net_last_popup_seen) {
        if (state.net_last_popup_seen >= 0 || pop.timer > 0) {
            state.turn_popup_title = pop.title;
            state.turn_popup_message = pop.msg;
            state.turn_popup_color = pop.color;
            state.turn_popup_timer = pop.timer;
        }
        state.net_last_popup_seen = pop.seq;
        state.popup_seq = pop.seq;
    }

    // Combat
    var cb = snap.combat;
    state.combat_subphase = cb.subphase;
    state.combat_concluded_reason = cb.reason;
    state.combat_speed_2x = cb.speed_2x;
    state.tower_weapon_shots = cb.shots;
    state.tower_weapon_max_shots = cb.max_shots;
    state.tower_weapon_used = cb.used;
    state.combat_selected_tower = cb.selected;
    state.overcharge_left = cb.overcharge_left;
var vt_snap = cb[$ "volley_tower"] ?? -1;
    state.volley = (vt_snap >= 0) ? { tower: vt_snap, player: cb.volley_player, paid: cb.volley_paid, salvos: cb.volley_salvos, closing: false } : undefined;
    state.combat_player_projectiles = cb.pproj;
    // Rebuild alien projectiles with a lightweight alien stub for rendering
    state.combat_projectiles = [];
    for (var i = 0; i < array_length(cb.aproj); i++) {
        var pr = cb.aproj[i];
        pr.alien = { catalog_id: pr.alien_catalog_id, name: "", uid: -1 };
        array_push(state.combat_projectiles, pr);
    }

    // Modals follow the authoritative phase
    var in_combat = (state.phase == "combat_weapons" || state.phase == "combat_aliens");
    if (state.phase == "game_over") {
        if (is_undefined(state.modal) || state.modal.type != "game_over") state.modal = { type: "game_over" };
    } else if (state.phase == "victory") {
        if (is_undefined(state.modal) || state.modal.type != "victory") state.modal = { type: "victory" };
    } else if (in_combat) {
        if (is_undefined(state.modal) || (state.modal.type != "tactical_combat" && state.modal.type != "settings" && state.modal.type != "pause" && state.modal.type != "help")) {
            state.modal = { type: "tactical_combat" };
        }
    } else if (!is_undefined(state.modal) && (state.modal.type == "tactical_combat" || state.modal.type == "game_over" || state.modal.type == "victory")) {
        state.modal = undefined;
    }
}
