/// @desc UI rendering and interaction drawing for Alien Attack

function ui_point_in_rect(px, py, rx, ry, rw, rh) {
    return (px >= rx && px <= rx + rw && py >= ry && py <= ry + rh);
}

function ui_draw_heart(hx, hy, size, color, border_color = undefined, border_width = 2) {
    if (!is_undefined(border_color)) {
        draw_set_color(border_color);
        var bsize = size + border_width * 2;
        var br = bsize * 0.28;
        var bcy = hy - bsize * 0.12;
        draw_circle(hx - br, bcy, br, false);
        draw_circle(hx + br, bcy, br, false);
        draw_rectangle(hx - br, bcy, hx + br, bcy + br * 0.6, false);
        draw_triangle(hx - bsize * 0.52, bcy + br * 0.2, hx + bsize * 0.52, bcy + br * 0.2, hx, hy + bsize * 0.52, false);
    }
    
    draw_set_color(color);
    var r = size * 0.28;
    var cy = hy - size * 0.12;
    // Left & Right lobes
    draw_circle(hx - r, cy, r, false);
    draw_circle(hx + r, cy, r, false);
    // Center connector
    draw_rectangle(hx - r, cy, hx + r, cy + r * 0.6, false);
    // Bottom triangle pointing down
    draw_triangle(hx - size * 0.52, cy + r * 0.2, hx + size * 0.52, cy + r * 0.2, hx, hy + size * 0.52, false);
}

function ui_draw_lightning(bx, by, size, is_filled) {
    var w = size * 0.7;
    var h = size;
    
    var x0 = bx + w * 0.1,  y0 = by - h * 0.5; // Top tip
    var x1 = bx - w * 0.5,  y1 = by + h * 0.05; // Left bend
    var x2 = bx - w * 0.05, y2 = by + h * 0.05; // Inner left notch
    var x3 = bx - w * 0.2,  y3 = by + h * 0.5; // Bottom tip
    var x4 = bx + w * 0.5,  y4 = by - h * 0.05; // Right bend
    var x5 = bx + w * 0.05, y5 = by - h * 0.05; // Inner right notch
    
    if (is_filled) {
        // Bright radiant yellow fill
        draw_set_color(make_color_rgb(255, 215, 0));
        draw_triangle(x0, y0, x1, y1, x5, y5, false);
        draw_triangle(x1, y1, x2, y2, x5, y5, false);
        draw_triangle(x2, y2, x4, y4, x5, y5, false);
        draw_triangle(x2, y2, x3, y3, x4, y4, false);
        
        // Crisp outline
        draw_set_color(make_color_rgb(255, 250, 180));
        draw_line(x0, y0, x1, y1);
        draw_line(x1, y1, x2, y2);
        draw_line(x2, y2, x3, y3);
        draw_line(x3, y3, x4, y4);
        draw_line(x4, y4, x5, y5);
        draw_line(x5, y5, x0, y0);
    } else {
        // Empty / Depleted socket: dark fill with subdued slate outline
        draw_set_color(make_color_rgb(28, 34, 45));
        draw_triangle(x0, y0, x1, y1, x5, y5, false);
        draw_triangle(x1, y1, x2, y2, x5, y5, false);
        draw_triangle(x2, y2, x4, y4, x5, y5, false);
        draw_triangle(x2, y2, x3, y3, x4, y4, false);
        
        draw_set_color(make_color_rgb(75, 88, 105));
        draw_line(x0, y0, x1, y1);
        draw_line(x1, y1, x2, y2);
        draw_line(x2, y2, x3, y3);
        draw_line(x3, y3, x4, y4);
        draw_line(x4, y4, x5, y5);
        draw_line(x5, y5, x0, y0);
    }
}

function ui_draw_resource_token(tx, ty, res_type, rad = 9) {
    ui_icon_resource(tx, ty, res_type, rad * 2.2);
}

function ui_draw_die(dx, dy, dsize, value, die_color, dot_color) {
    ui_box(dx, dy, dx + dsize, dy + dsize, die_color, c_black, 8);
    
    draw_set_color(dot_color);
    var rad = dsize * 0.1;
    var c = dx + dsize * 0.5;
    var cy = dy + dsize * 0.5;
    var l = dx + dsize * 0.28;
    var r = dx + dsize * 0.72;
    var t = dy + dsize * 0.28;
    var b = dy + dsize * 0.72;
    
    if (value == 1) {
        draw_circle(c, cy, rad, false);
    } else if (value == 2) {
        draw_circle(l, t, rad, false);
        draw_circle(r, b, rad, false);
    } else if (value == 3) {
        draw_circle(l, t, rad, false);
        draw_circle(c, cy, rad, false);
        draw_circle(r, b, rad, false);
    } else if (value == 4) {
        draw_circle(l, t, rad, false);
        draw_circle(r, t, rad, false);
        draw_circle(l, b, rad, false);
        draw_circle(r, b, rad, false);
    } else if (value == 5) {
        draw_circle(l, t, rad, false);
        draw_circle(r, t, rad, false);
        draw_circle(c, cy, rad, false);
        draw_circle(l, b, rad, false);
        draw_circle(r, b, rad, false);
    } else if (value >= 6) {
        draw_circle(l, t, rad, false);
        draw_circle(r, t, rad, false);
        draw_circle(l, cy, rad, false);
        draw_circle(r, cy, rad, false);
        draw_circle(l, b, rad, false);
        draw_circle(r, b, rad, false);
    }
}

function ui_draw_d20(dx, dy, dsize, value, die_color, text_color) {
    // Hexagonal approximation for D20 die
    draw_set_color(die_color);
    var cx = dx + dsize * 0.5;
    var cy = dy + dsize * 0.5;
    var r = dsize * 0.48;
    
    draw_primitive_begin(pr_trianglefan);
    draw_vertex(cx, cy);
    for (var i = 0; i <= 6; i++) {
        var ang = degtorad(i * 60 + 30);
        draw_vertex(cx + cos(ang) * r, cy + sin(ang) * r);
    }
    draw_primitive_end();
    
    draw_set_color(c_white);
    for (var i = 0; i < 6; i++) {
        var a1 = degtorad(i * 60 + 30);
        var a2 = degtorad((i + 1) * 60 + 30);
        draw_line_width(cx + cos(a1) * r, cy + sin(a1) * r, cx + cos(a2) * r, cy + sin(a2) * r, 2);
        draw_line(cx, cy, cx + cos(a1) * r, cy + sin(a1) * r);
    }
    
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    draw_set_color(text_color);
    draw_text(cx, cy, string(value));
}

/// @desc Modal layer: fades the backdrop and scales the panel in whenever a different modal opens
function ui_draw_modals(state, mx, my) {
    if (is_undefined(state.modal)) { state.modal_anim_key = ""; return; }
    var key = state.modal.type;
    if ((state[$ "modal_anim_key"] ?? "") != key) { state.modal_anim_key = key; state.modal_anim_t = 0; }
    state.modal_anim_t = min(1, (state[$ "modal_anim_t"] ?? 1) + 0.13);
    var e = 1 - power(1 - state.modal_anim_t, 3);
    draw_set_color(make_color_rgb(2, 4, 8));
    draw_set_alpha(0.72 * e);
    draw_rectangle(0, 0, 1920, 1080, false);
    draw_set_alpha(1.0);
    var base = matrix_get(matrix_world);
    var sc = 0.93 + 0.07 * e;
    var mt = matrix_multiply(matrix_multiply(matrix_build(-960, -540, 0, 0, 0, 0, 1, 1, 1), matrix_build(0, 0, 0, 0, 0, 0, sc, sc, 1)), matrix_build(960, 540 + (1 - e) * 24, 0, 0, 0, 0, 1, 1, 1));
    matrix_set(matrix_world, matrix_multiply(mt, base));
    ui_draw_modal_body(state, mx, my);
    matrix_set(matrix_world, base);
}

function ui_draw_modal_body(state, mx, my) {
    var m = state.modal;

    if (m.type == "pause") { ui_draw_pause_menu(state, mx, my); state.modal_close_hover = false; return; }
    if (m.type == "help") { ui_draw_help(state, mx, my); state.modal_close_hover = false; return; }

    var mw = 840;
    var mh = 560;
    if (m.type == "settings") { mw = 900; mh = 640; }
    if (m.type == "victory" || m.type == "game_over") { mw = 860; mh = 600; }
    if (m.type == "player_setup") {
        mw = 1060;
        mh = 570;
    } else if (m.type == "shop" || m.type == "town") {
        mw = 1240;
        mh = 720;
    } else if (m.type == "repair" || m.type == "workstation") {
        mw = 1240;
        mh = 780;
    } else if (m.type == "tactical_combat") {
        mw = 1720;
        mh = 940;
    } else if (m.type == "alien_damage_decision") {
        mw = 860;
        mh = 480;
    }
    var mx0 = (1920 - mw) * 0.5;
    var my0 = (1080 - mh) * 0.5;
    
    var frame_col = C_LINE_HI;
    if (m.type == "tactical_combat") frame_col = (state.combat_subphase == "alien_attacks") ? C_BAD : C_WARN;
    else if (m.type == "game_over") frame_col = C_BAD;
    else if (m.type == "victory") frame_col = C_GOOD;
    ui_shadow(mx0, my0, mx0 + mw, my0 + mh, 16, 0.7);
    ui_box(mx0, my0, mx0 + mw, my0 + mh, C_PANEL, frame_col, 16);
    draw_set_color(frame_col);
    draw_line_width(mx0 + 24, my0 + 1, mx0 + mw - 24, my0 + 1, 2);
    ui_corner_brackets(mx0 - 4, my0 - 4, mx0 + mw + 4, my0 + mh + 4, 22, frame_col, 2);

    // Close button (hidden where the player must pick an explicit option)
    if (m.type != "player_setup" && m.type != "game_over" && m.type != "victory" && m.type != "tactical_combat" && m.type != "alien_damage_decision") {
        state.modal_close_hover = ui_draw_button(mx0 + mw - 50, my0 + 14, 34, 32, "×", true, false, mx, my, "ghost");
    } else {
        state.modal_close_hover = false;
    }
    
    if (m.type == "alien_inspect") {
        var al = m.alien;
        
        var tier_col = make_color_rgb(76, 175, 80); // Green
        if (al.tier == 2) tier_col = make_color_rgb(255, 152, 0); // Amber
        else if (al.tier == 3) tier_col = make_color_rgb(244, 67, 54); // Crimson
        
        draw_set_halign(fa_center); draw_set_valign(fa_top);
        draw_set_color(tier_col);
        ui_modal_title(mx0 + mw * 0.5, my0 + 16, string_upper(al.name) + "  //  THREAT DOSSIER", tier_col);
        ui_draw_alien_glyph(mx0 + mw - 110, my0 + 112, al.catalog_id, al.tier, 70, current_time / 1000, 0);
        
        // Stats Overview Box
        var box_x = mx0 + 40;
        var box_y = my0 + 65;
        var box_w = mw - 80;
        var box_h = 95;
        
        ui_box(box_x, box_y, box_x + box_w, box_y + box_h, make_color_rgb(18, 24, 34), tier_col, 8);
        
        // Health with Red Heart Icon
        ui_draw_heart(box_x + 35, box_y + 32, 20, make_color_rgb(231, 76, 60), c_white, 2);
        draw_set_halign(fa_left); draw_set_valign(fa_middle);
        draw_set_color(c_white);
        draw_text(box_x + 55, box_y + 32, "Health: " + string(al.hp) + " / " + string(al.max_hp) + " HP");
        
        // Attack Damage
        draw_set_color(C_AMBER);
        draw_text(box_x + 280, box_y + 32, "Attack Power: " + string(al.damage) + " Damage");
        
        // Status Condition
        var stat_str = al.frozen ? "FROZEN (Deals 0 dmg next attack)" : (al.vulnerable ? "BURNING (+1 damage from other weapons)" : "Active Combat Ready");
        draw_set_color(al.frozen ? C_ACCENT : (al.vulnerable ? C_WARN : make_color_rgb(180, 210, 240)));
        draw_text(box_x + 55, box_y + 68, "Status Condition: " + stat_str);
        
        // Special Ability Profile
        var ab_y = box_y + box_h + 18;
        var ab_h = 295;
        ui_box(box_x, ab_y, box_x + box_w, ab_y + ab_h, make_color_rgb(18, 24, 34), make_color_rgb(70, 85, 110), 8);
        
        draw_set_halign(fa_left); draw_set_valign(fa_top);
        draw_set_color(C_AMBER);
        draw_text(box_x + 20, ab_y + 16, "TACTICAL PROFILE & SPECIAL ABILITY:");
        
        draw_set_color(c_white);
        ui_text_ext(box_x + 20, ab_y + 46, al.ability, 22, box_w - 40);
        
        // Tactical Tip / Lore
        var tip_text = "";
        if (al.catalog_id == "scout") tip_text = "Priority Target: All base weapons must target this Scout first before hitting other aliens.";
        else if (al.catalog_id == "armorback") tip_text = "Thick Carapace: Reduces all incoming attack damage by 1 (minimum 1 damage).";
        else if (al.catalog_id == "screamer") tip_text = "Pack Leader: Buffs all other active aliens with +1 Damage while alive.";
        else if (al.catalog_id == "acid_spitter") tip_text = "Anti-Defense: Deals DOUBLE damage (2x) when striking player defense weapons stationed at towers.";
        else if (al.catalog_id == "drooper") tip_text = "Aerial Assault: Ignores tower roll and strikes ALL 4 base towers simultaneously!";
        else if (al.catalog_id == "saboteur") tip_text = "Death Retaliation: Deals 2 damage back to whichever weapon deals the killing blow.";
        else if (al.catalog_id == "goliath") tip_text = "Siege Juggernaut: Direct damage cannot be tanked by defense weapons; strikes tower directly!";
        else if (al.catalog_id == "emp_weaver") tip_text = "Electromagnetic Pulse: Completely disables the base's highest damage weapon each wave!";
        else if (al.catalog_id == "hatcher") tip_text = "Brood Mother: Spawns 1 Hatchling (2 HP, 1 Dmg) after its first day at the walls, then 2 every day it survives after that.";
        else if (al.catalog_id == "alien_queen") tip_text = "Apex Swarm Matriarch: Summons Tier 1 and Tier 2 alien reinforcements with +3 HP each wave!";
        else if (al.catalog_id == "apex_predator") tip_text = "Colossal Health Pool: Max 10 damage taken from any single attack. Requires sustained team fire.";
        
        if (tip_text != "") {
            draw_set_color(make_color_rgb(100, 210, 255));
            draw_text(box_x + 20, ab_y + 140, "BASE DEFENSE INTEL & TACTICS:");
            draw_set_color(make_color_rgb(200, 225, 245));
            ui_text_ext(box_x + 20, ab_y + 170, tip_text, 22, box_w - 40);
        }
        
        // Close Button
        state.alien_inspect_close_hover = ui_draw_button(mx0 + (mw - 240) * 0.5, my0 + mh - 55, 240, 38, "Close Dossier [Esc]", true, true, mx, my);
    }
    else if (m.type == "tactical_combat") {
        // Reset interactive hover flags
        state.combat_alien_hover = -1;
        state.combat_tower_hover = [false, false, false, false];
        state.combat_tesla_btn_hover = false;
        state.combat_advance_hover = false;
        state.combat_conclude_btn_hover = false;
        
        // -------------------------------------------------------------
        // 1. HEADER BANNER: MISSION STATUS & TACTICAL DIRECTIVE
        // -------------------------------------------------------------
        var head_y = my0 + 12;
        ui_box(mx0 + 16, head_y, mx0 + mw - 16, head_y + 54, make_color_rgb(18, 24, 38), make_color_rgb(45, 65, 95), 8);
        
        draw_set_halign(fa_left); draw_set_valign(fa_middle);
        draw_set_color(make_color_rgb(255, 215, 0));
        draw_set_font(fnt_h3);
        var vol_ui = state[$ "volley"];
        draw_text(mx0 + 32, head_y + 17, is_undefined(vol_ui) ? ("TACTICAL DEFENSE  //  DAY " + string(state.round_number))
                                                             : ("WEAPON VOLLEY  //  " + string_upper(state.towers[vol_ui.tower].name) + "  //  DAY " + string(state.round_number)));
        draw_set_font(fnt_body);
        
        // Dynamic prompt / subphase instruction
        var prompt_str = "";
        var prompt_col = c_white;
        if (state.combat_subphase == "player_weapons") {
            if (!is_undefined(vol_ui)) {
                var v_pl = state.players[vol_ui.player];
                var v_tw = state.towers[vol_ui.tower];
                var v_name = is_undefined(v_tw.weapon) ? "weapon" : v_tw.weapon.name;
                var v_cd = v_tw.manual_powers_this_turn;
                var v_cost = game_fire_cost(state, v_pl, v_tw.weapon);
                var v_shots = state.tower_weapon_shots[vol_ui.tower];
                prompt_col = make_color_rgb(100, 230, 255);
                if (state.is_online && game_local_player_idx(state) != vol_ui.player) {
                    prompt_str = string_upper(v_pl.name) + " IS FIRING THE " + string_upper(v_name) + "...";
                } else if (state.tower_weapon_used[vol_ui.tower]) {
                    prompt_str = (array_length(state.active_zone) == 0) ? "WALLS CLEAR: every alien is down!" : "OUT OF ENERGY: Shocked, Frozen and Burning effects stay on the aliens into tonight's attack.";
                    prompt_col = make_color_rgb(255, 200, 90);
                } else if (vol_ui.paid) {
                    prompt_str = "FIRING " + string_upper(v_name) + ": click an alien (" + string(v_shots) + " shot" + ((v_shots == 1) ? "" : "s") + " left in this salvo)";
                } else {
                    prompt_str = ((vol_ui.salvos == 0) ? "FIRE " : "FIRE AGAIN: ") + string_upper(v_name) + " - " + string(v_cost) + " of your " + string(v_pl.energy) + " Energy.  Cooldown if you fire: " + string(v_cd + 1) + " day" + ((v_cd == 0) ? "" : "s") + ".";
                }
            } else if (state.combat_selected_tower >= 0 && !state.tower_weapon_used[state.combat_selected_tower]) {
                var sel_tw = state.towers[state.combat_selected_tower];
                var sel_w = sel_tw.weapon;
                var shots_l = state.tower_weapon_shots[state.combat_selected_tower];
                prompt_str = "AIMING " + string_upper(sel_w.name) + " (" + sel_tw.name + "): Click any alien above to attack! (" + string(shots_l) + " shot" + (shots_l > 1 ? "s" : "") + " remaining)";
                prompt_col = make_color_rgb(100, 230, 255);
            } else {
                prompt_str = "SELECT WEAPON: Click a mounted weapon below, then target an alien above to attack!";
                prompt_col = make_color_rgb(255, 230, 140);
            }
        } else if (state.combat_subphase == "overcharge_pick") {
            prompt_str = "OVERCHARGE PYLON: pick the weapon that gets +3 damage this combat" + ((state.overcharge_left > 1) ? (" (" + string(state.overcharge_left) + " picks left)") : "") + " - click it below or press 1-4.";
            prompt_col = make_color_rgb(255, 214, 60);
        } else if (state.combat_subphase == "alien_attacks") {
            prompt_str = "ALIEN RETALIATION: Swarm hostiles are shooting projectiles at base fortifications!";
            prompt_col = make_color_rgb(255, 120, 120);
        } else if (state.combat_subphase == "combat_concluded") {
            if (state.combat_concluded_reason == "aliens_eradicated") {
                prompt_str = "MISSION CLEAR: All active hostiles eradicated! Sector perimeter secured.";
                prompt_col = make_color_rgb(105, 240, 174);
            } else if (state.combat_concluded_reason == "no_threats") {
                prompt_str = "ALL CLEAR: No hostile threats in range! Sector perimeter secured.";
                prompt_col = make_color_rgb(100, 230, 255);
            } else {
                prompt_str = "COMBAT CONCLUDED: All attacks finished! Sector perimeter secured.";
                prompt_col = make_color_rgb(255, 215, 0);
            }
        }
        draw_set_color(prompt_col);
        draw_text(mx0 + 32, head_y + 38, ui_fit_text(prompt_str, mw - 470));
        
        // Header buttons in top-right
        var spd_w = 150;
        var spd_h = 36;
        var spd_x = mx0 + mw - 16 - spd_w;
        var spd_y = head_y + 9;
        var is_2x = (variable_struct_exists(state, "combat_speed_2x") && state.combat_speed_2x);
        var spd_lbl = is_2x ? "Speed 2x" : "Speed 1x";
        state.combat_speed_btn_hover = ui_draw_button(spd_x, spd_y, spd_w, spd_h, spd_lbl, true, is_2x, mx, my, "default", "Tab");
        if (state.combat_speed_btn_hover) {
            state.hover_tooltip = "Toggle 2x speed for weapon attacks, projectiles and animations.";
        }
        
        if (state.combat_subphase == "player_weapons") {
            var adv_w = 250;
            var adv_h = 36;
            var adv_x = spd_x - adv_w - 12;
            var adv_y = head_y + 9;
            var adv_lbl = "End Volley";
            var adv_tip = "End weapons attack phase immediately and proceed to alien retaliation.";
            if (!is_undefined(vol_ui)) {
                adv_lbl = (vol_ui.salvos == 0) ? "Cancel" : "Back to Base";
                adv_tip = (vol_ui.salvos == 0) ? "Close the attack screen without firing." : (vol_ui.paid ? "Return to the base. The rest of this salvo is lost." : "Return to the base.");
            }
            var adv_on = is_undefined(vol_ui) ? (array_length(state.combat_player_projectiles) == 0)
                                              : (game_local_player_idx(state) == vol_ui.player || game_local_player_idx(state) == 0);
            state.combat_advance_hover = ui_draw_button(adv_x, adv_y, adv_w, adv_h, adv_lbl, adv_on, false, mx, my, is_undefined(vol_ui) ? "danger" : "default", "Space");
            if (state.combat_advance_hover) {
                state.hover_tooltip = adv_tip;
            }
        } else if (state.combat_subphase == "combat_concluded") {
            var conc_w = 260;
            var conc_h = 36;
            var conc_x = spd_x - conc_w - 12;
            var conc_y = head_y + 9;
            var chov = ui_draw_button(conc_x, conc_y, conc_w, conc_h, "Continue", true, true, mx, my, "success", "Space");
            if (chov) {
                state.combat_conclude_btn_hover = true;
                state.hover_tooltip = "Close tactical combat menu and return to the main base.";
            }
        }
        
        // Tower section layout measurements (shared across engagement, projectiles, and tower drawing)
        var tw_sec_y = my0 + 580;
        var slot_w = 390;
        var slot_h = 320;
        var slot_gap = 20;
        var slot_start_x = mx0 + (mw - (4 * slot_w + 3 * slot_gap)) * 0.5;
        var slot_y = tw_sec_y + 16;
        
        // -------------------------------------------------------------
        // 2. TOP SECTION: ACTIVE INVASION ZONE (ALIENS)
        // -------------------------------------------------------------
        var num_act = array_length(state.active_zone);
        var combat_order = ui_alien_display_order(state, "order_combat");
        var num_disp = array_length(combat_order);
        var act_zone_y = head_y + 64;
        
        draw_set_halign(fa_left); draw_set_valign(fa_middle);
        draw_set_color(make_color_rgb(255, 100, 100));
        draw_text(mx0 + 32, act_zone_y + 10, "ACTIVE THREAT CLUSTER (" + string(num_act) + " Hostiles In Range)");
        
        var max_act_w = mw - 60;
        var card_w = 186;
        var card_h = 220;
        var card_gap = 14;
        if (num_disp * (card_w + card_gap) - card_gap > max_act_w) {
            // Cards shrink a little first; past that the row scrolls instead of running off the window
            card_gap = 10;
            card_w = clamp(floor((max_act_w - (num_disp - 1) * card_gap) / num_disp), 150, 186);
        }
        var cards_total_w = (num_disp > 0) ? (num_disp * (card_w + card_gap) - card_gap) : 0;
        var card_y = act_zone_y + 24;
        var view_x = mx0 + 30;
        var row_max = max(0, cards_total_w - max_act_w);
        var row_scrolls = (row_max > 0);
        var card_start_x = row_scrolls ? view_x : (mx0 + (mw - cards_total_w) * 0.5);

        state.combat_alien_coords = [];
        var has_scout_alive = game_has_active_scout(state);

        // Bring whoever matters into view: the Scout that must be shot when a phase starts, then each attacker in turn
        if (row_scrolls && !(state[$ "combat_row_drag"] ?? false)) {
            var focus_uid = -1;
            var focus_key = string(state.round_number) + state.combat_subphase;
            if (state.combat_subphase == "alien_attacks") {
                var at_i = state.alien_attack_idx - 1;
                focus_key += string(at_i);
                if (at_i >= 0 && at_i < num_act) focus_uid = state.active_zone[at_i].uid;
            } else if (has_scout_alive) {
                for (var a = 0; a < num_act; a++) if (state.active_zone[a].catalog_id == "scout") { focus_uid = state.active_zone[a].uid; break; }
            }
            if ((state[$ "combat_focus_key"] ?? "") != focus_key) {
                state.combat_focus_key = focus_key;
                for (var oi = 0; oi < num_disp; oi++) {
                    if (combat_order[oi] == focus_uid) state.combat_scroll_x = oi * (card_w + card_gap) + card_w * 0.5 - max_act_w * 0.5;
                }
            }
        }
        state.combat_scroll_x = clamp(state.combat_scroll_x, 0, row_max);
        var row_scroll = row_scrolls ? clamp(ui_anim("combat_scroll", state.combat_scroll_x, 0.25), 0, row_max) : 0;

        if (num_disp == 0) {
            state.combat_row = undefined;
            ui_box(mx0 + 30, card_y, mx0 + mw - 30, card_y + 80, make_color_rgb(18, 24, 34), make_color_rgb(46, 60, 80), 8);
            draw_set_halign(fa_center); draw_set_valign(fa_middle);
            draw_set_color(make_color_rgb(120, 230, 150));
            draw_text(mx0 + mw * 0.5, card_y + 40, "ALL ACTIVE THREATS NEUTRALIZED  -  SECTOR PERIMETER CLEAR");
        } else {
            // When the row scrolls it is drawn on its own surface, so cards are cut off at the window's edge
            var off_x = 0, off_y = 0, world_m = undefined;
            if (row_scrolls) {
                off_x = view_x - 6;
                off_y = card_y - 18;
                var rs_w = max_act_w + 12, rs_h = card_h + 34;
                var rs = state[$ "combat_row_surf"];
                if (is_undefined(rs) || !surface_exists(rs) || surface_get_width(rs) != rs_w || surface_get_height(rs) != rs_h) {
                    if (!is_undefined(rs) && surface_exists(rs)) surface_free(rs);
                    state.combat_row_surf = surface_create(rs_w, rs_h);
                }
                world_m = matrix_get(matrix_world);
                surface_set_target(state.combat_row_surf);
                matrix_set(matrix_world, matrix_build_identity());
                draw_clear_alpha(c_black, 0);
            }
            var in_row = !row_scrolls || (mx >= view_x && mx <= view_x + max_act_w);
            var hidden_l = 0, hidden_r = 0, hidden_scout_l = false, hidden_scout_r = false;
            var c_idx_of = {};
            for (var a = 0; a < num_act; a++) c_idx_of[$ string(state.active_zone[a].uid)] = a;
            for (var oi = 0; oi < num_disp; oi++) {
                var uid_c = string(combat_order[oi]);
                var ac_x = ui_anim("cax" + uid_c, card_start_x + oi * (card_w + card_gap), 0.16) - row_scroll;
                var mid_x = ac_x + card_w * 0.5;
                // Effects and shots aimed at a hidden card go to the edge it is hidden behind
                var fx_x = row_scrolls ? clamp(mid_x, view_x + 20, view_x + max_act_w - 20) : mid_x;
                state.combat_card_pos[$ uid_c] = [fx_x, card_y + card_h - 110];
                var on_screen = !row_scrolls || (ac_x + card_w > view_x - 6 && ac_x < view_x + max_act_w + 6);
                if (!variable_struct_exists(c_idx_of, uid_c)) {
                    if (on_screen) ui_draw_dead_card(ac_x - off_x, card_y - off_y, card_w, card_h, ui_find_dying(state, combat_order[oi]));
                    continue;
                }
                var a = c_idx_of[$ uid_c];
                var al = state.active_zone[a];
                state.combat_alien_coords[a] = [fx_x, card_y + card_h];
                var is_scout = (al.catalog_id == "scout");
                if (row_scrolls && mid_x < view_x) { hidden_l++; if (is_scout) hidden_scout_l = true; }
                if (row_scrolls && mid_x > view_x + max_act_w) { hidden_r++; if (is_scout) hidden_scout_r = true; }
                if (!on_screen) continue;

                var is_al_hov = in_row && ui_point_in_rect(mx, my, ac_x, card_y, card_w, card_h) && !(state[$ "combat_row_drag"] ?? false);
                if (is_al_hov) state.combat_alien_hover = a;
                var is_target_locked = (has_scout_alive && !is_scout);
                if (is_al_hov) state.hover_tooltip = ui_combat_alien_tip(state, al, is_target_locked);

                ui_draw_combat_alien_card(state, ac_x - off_x, card_y - off_y, card_w, card_h, al, a, is_al_hov, is_target_locked, is_scout);
            }
            if (row_scrolls) {
                surface_reset_target();
                matrix_set(matrix_world, world_m);
                draw_surface(state.combat_row_surf, off_x, off_y);
                // Scroll bar
                var bar_y = card_y + card_h + 8;
                var thumb_w = max(70, max_act_w * max_act_w / cards_total_w);
                var thumb_x = view_x + (row_scroll / row_max) * (max_act_w - thumb_w);
                var bar_hot = (state[$ "combat_row_drag"] ?? false) || ui_point_in_rect(mx, my, view_x, bar_y - 6, max_act_w, 22);
                draw_set_color(C_BG1);
                draw_roundrect_ext(view_x, bar_y, view_x + max_act_w, bar_y + 9, 5, 5, false);
                draw_set_color(bar_hot ? C_ACCENT : C_LINE_HI);
                draw_roundrect_ext(thumb_x, bar_y, thumb_x + thumb_w, bar_y + 9, 5, 5, false);
                state.combat_row = { x: view_x, w: max_act_w, y1: card_y - 10, bar_y: bar_y, thumb_w: thumb_w, max: row_max, step: card_w + card_gap };
                // How many are hidden on each side
                draw_set_font(fnt_bold);
                for (var sd = 0; sd < 2; sd++) {
                    var hid = (sd == 0) ? hidden_l : hidden_r;
                    if (hid == 0) continue;
                    var hcol = ((sd == 0) ? hidden_scout_l : hidden_scout_r) ? C_AMBER : C_ACCENT;
                    var hx = (sd == 0) ? (view_x + 4) : (view_x + max_act_w - 58), hy = card_y + card_h * 0.5;
                    ui_box(hx, hy - 17, hx + 54, hy + 17, make_color_rgb(8, 12, 20), hcol, 8);
                    draw_set_color(hcol);
                    if (sd == 0) draw_triangle(hx + 18, hy - 8, hx + 18, hy + 8, hx + 8, hy, false);
                    else draw_triangle(hx + 36, hy - 8, hx + 36, hy + 8, hx + 46, hy, false);
                    draw_set_halign(fa_center); draw_set_valign(fa_middle);
                    draw_text(hx + ((sd == 0) ? 36 : 18), hy, string(hid));
                }
                draw_set_font(fnt_body);
            } else state.combat_row = undefined;
        }

        // -------------------------------------------------------------
        // 3. MIDDLE ENGAGEMENT ZONE: TARGETING RETICLES, PROJECTILES & IMPACTS
        // -------------------------------------------------------------
        var mid_y0 = card_y + card_h + (row_scrolls ? 24 : 10);
        ui_draw_combat_battlefield(state, mx0, mw, mid_y0, tw_sec_y - 8);
        
        // Targeting line from active selected tower to hovered alien
        if (state.combat_subphase == "player_weapons" && state.combat_selected_tower >= 0 && state.combat_alien_hover >= 0) {
            var st_idx = state.combat_selected_tower;
            var al_idx = state.combat_alien_hover;
            if (st_idx < array_length(state.combat_tower_coords) && al_idx < array_length(state.combat_alien_coords)) {
                var p_start = state.combat_tower_coords[st_idx];
                var p_end = state.combat_alien_coords[al_idx];
                var can_tgt = !(has_scout_alive && state.active_zone[al_idx].catalog_id != "scout");
                
                draw_set_color(can_tgt ? C_ACCENT : make_color_rgb(255, 80, 80));
                draw_set_alpha(0.75);
                draw_line_width(p_start[0], p_start[1], p_end[0], p_end[1], 3);
                draw_circle(p_end[0], p_end[1] - card_h * 0.5, 24, true);
                draw_set_alpha(1.0);
                
                // Damage projection tag
                if (can_tgt && !is_undefined(state.towers[st_idx].weapon)) {
                    var w = state.towers[st_idx].weapon;
                    var dmg_proj = game_predict_damage(w, state.active_zone[al_idx]);
                    var tag_x = (p_start[0] + p_end[0]) * 0.5;
                    var tag_y = (p_start[1] + p_end[1]) * 0.5;
                    ui_box(tag_x - 45, tag_y - 14, tag_x + 45, tag_y + 14, c_black, C_AMBER, 4);
                    draw_set_halign(fa_center); draw_set_valign(fa_middle);
                    draw_text(tag_x, tag_y, "-" + string(dmg_proj) + " DMG");
                }
            }
        }
        
        // In-flight Player Projectiles (Traveling from tower to alien)
        if (variable_struct_exists(state, "combat_player_projectiles") && is_array(state.combat_player_projectiles)) {
            for (var pp_i = 0; pp_i < array_length(state.combat_player_projectiles); pp_i++) {
                var pp = state.combat_player_projectiles[pp_i];
                var st_pos = (pp.tower_idx < array_length(state.combat_tower_coords)) ? state.combat_tower_coords[pp.tower_idx] : [mx0 + mw * 0.5, slot_y];
                var al_pos = (pp.target_idx < array_length(state.combat_alien_coords)) ? state.combat_alien_coords[pp.target_idx] : [mx0 + mw * 0.5, card_y + card_h];
                
                var start_y = st_pos[1] + 20;
                var target_y = al_pos[1] - card_h * 0.5;
                
                var cur_px = lerp(st_pos[0], al_pos[0], pp.progress);
                var cur_py = lerp(start_y, target_y, pp.progress);
                
                var trail_px = lerp(st_pos[0], al_pos[0], max(0, pp.progress - 0.16));
                var trail_py = lerp(start_y, target_y, max(0, pp.progress - 0.16));
                
                var pp_col = make_color_rgb(0, 229, 255); // bright cyan
                switch (pp.catalog_id) {
                    case "railgun": pp_col = make_color_rgb(200, 245, 255); break;
                    case "plasma_mortar": pp_col = make_color_rgb(190, 70, 255); break;
                    case "flamethrower": pp_col = make_color_rgb(255, 110, 30); break;
                    case "gatling_gun": pp_col = make_color_rgb(255, 205, 70); break;
                    case "cryo_emitter": pp_col = make_color_rgb(150, 235, 255); break;
                    case "lazer_gun": pp_col = make_color_rgb(255, 70, 90); break;
                    case "cannon": case "makeshift_cannon": pp_col = make_color_rgb(255, 160, 80); break;
                }
                
                draw_set_color(pp_col);
                draw_set_alpha(0.6);
                draw_line_width(trail_px, trail_py, cur_px, cur_py, 6);
                draw_set_alpha(1.0);
                
                draw_set_color(pp_col);
                draw_circle(cur_px, cur_py, 9, false);
                draw_set_color(c_white);
                draw_circle(cur_px, cur_py, 4, false);
            }
        }
        
        // In-flight Alien Projectiles (Traveling from alien to tower)
        if (variable_struct_exists(state, "combat_projectiles") && is_array(state.combat_projectiles)) {
            for (var p_i = 0; p_i < array_length(state.combat_projectiles); p_i++) {
                var pr = state.combat_projectiles[p_i];
                var a_pos = (pr.alien_idx < array_length(state.combat_alien_coords)) ? state.combat_alien_coords[pr.alien_idx] : [mx0 + mw * 0.5, card_y + card_h];
                var t_pos = (pr.target_tower_idx < array_length(state.combat_tower_coords)) ? state.combat_tower_coords[pr.target_tower_idx] : [mx0 + mw * 0.5, my0 + mh - 100];
                
                var start_y = a_pos[1] - 20;
                var target_y = t_pos[1] + 160;
                
                var cur_px = lerp(a_pos[0], t_pos[0], pr.progress);
                var cur_py = lerp(start_y, target_y, pr.progress);
                
                var trail_px = lerp(a_pos[0], t_pos[0], max(0, pr.progress - 0.12));
                var trail_py = lerp(start_y, target_y, max(0, pr.progress - 0.12));
                
                var p_col = make_color_rgb(255, 170, 0); // bio orange
                if (pr.is_acid_spitter) p_col = make_color_rgb(57, 255, 20); // neon acidic green
                else if (pr.skips_weapon) p_col = make_color_rgb(255, 50, 50); // deep crimson
                else if (pr.alien.catalog_id == "drooper") p_col = make_color_rgb(180, 50, 255); // purple
                
                // Motion Trail
                draw_set_color(p_col);
                draw_set_alpha(0.5);
                draw_line_width(trail_px, trail_py, cur_px, cur_py, 6);
                draw_set_alpha(1.0);
                
                // Glowing core
                draw_set_color(p_col);
                draw_circle(cur_px, cur_py, 10, false);
                draw_set_color(c_white);
                draw_circle(cur_px, cur_py, 5, false);
            }
        }
        
        // Impact Particle Effects (Explosion fireball blasts, smoke puffs, shockwaves & debris sparks)
        if (variable_struct_exists(state, "combat_impact_effects") && is_array(state.combat_impact_effects)) {
            for (var e_i = 0; e_i < array_length(state.combat_impact_effects); e_i++) {
                var eff = state.combat_impact_effects[e_i];
                var life_ratio = eff.life / max(1, eff.max_life);
                var ring_rad = eff.max_radius * life_ratio;
                var ring_alpha = 1.0 - life_ratio;
                
                // 1. Smoke puffs (background soft charcoal smoke drifting up)
                if (variable_struct_exists(eff, "smoke") && is_array(eff.smoke)) {
                    for (var sm_i = 0; sm_i < array_length(eff.smoke); sm_i++) {
                        var sm = eff.smoke[sm_i];
                        var sm_alpha = clamp(sm.life / max(1, sm.max_life), 0.0, 1.0) * 0.45;
                        draw_set_color(sm.color);
                        draw_set_alpha(sm_alpha);
                        draw_circle(sm.x, sm.y, sm.radius, false);
                    }
                }
                
                // 2. Expanding shockwave rings
                draw_set_color(eff.color);
                draw_set_alpha(ring_alpha * 0.9);
                draw_circle(eff.x, eff.y, ring_rad, true);
                draw_set_alpha(ring_alpha * 0.5);
                draw_circle(eff.x, eff.y, max(1, ring_rad * 0.65), true);
                
                // 3. Fireball blast puffs
                if (variable_struct_exists(eff, "fireballs") && is_array(eff.fireballs)) {
                    for (var fb_i = 0; fb_i < array_length(eff.fireballs); fb_i++) {
                        var fb = eff.fireballs[fb_i];
                        var fb_ratio = fb.life / max(1, fb.max_life);
                        var fb_alpha = clamp(fb_ratio * 1.2, 0.0, 1.0);
                        draw_set_color(fb.color);
                        draw_set_alpha(fb_alpha * 0.85);
                        draw_circle(fb.x, fb.y, fb.radius, false);
                        draw_set_color(make_color_rgb(255, 240, 180));
                        draw_set_alpha(fb_alpha * 0.95);
                        draw_circle(fb.x, fb.y, max(1, fb.radius * 0.5), false);
                    }
                }
                
                // 4. Central bright blast flash
                if (eff.life < 8) {
                    var flash_alpha = 1.0 - (eff.life / 8.0);
                    draw_set_color(c_white);
                    draw_set_alpha(flash_alpha * 0.95);
                    draw_circle(eff.x, eff.y, eff.max_radius * 0.45, false);
                }
                
                // 5. Fiery sparks & high-velocity shrapnel debris
                for (var s_i = 0; s_i < array_length(eff.sparks); s_i++) {
                    var sp = eff.sparks[s_i];
                    var sp_alpha = clamp(sp.life / max(1, sp.max_life), 0.0, 1.0);
                    draw_set_color(sp.color);
                    draw_set_alpha(sp_alpha);
                    draw_circle(sp.x, sp.y, sp.size, false);
                    draw_set_color(c_white);
                    draw_set_alpha(sp_alpha * 0.75);
                    draw_circle(sp.x, sp.y, max(1, sp.size * 0.4), false);
                }
                draw_set_alpha(1.0);
            }
        }
        
        // Central Concluded Mission HUD Panel & Prominent Close Button
        if (state.combat_subphase == "combat_concluded") {
            var mid_center_y = (card_y + card_h + tw_sec_y) * 0.5;
            var con_panel_w = 840;
            var con_panel_h = 160;
            var con_panel_x = mx0 + (mw - con_panel_w) * 0.5;
            var con_panel_y = mid_center_y - con_panel_h * 0.5;
            
            ui_box(con_panel_x, con_panel_y, con_panel_x + con_panel_w, con_panel_y + con_panel_h, make_color_rgb(18, 24, 36), make_color_rgb(46, 204, 113), 12);
            
            draw_set_halign(fa_center); draw_set_valign(fa_top);
            var con_title = "COMBAT ENGAGEMENT CONCLUDED";
            var con_desc = "All sector weapons have fired and hostile swarm attacks have ended.";
            var con_col = make_color_rgb(255, 215, 0);
            if (state.combat_concluded_reason == "aliens_eradicated") {
                con_title = "MISSION SUCCESS // ALL ACTIVE THREATS NEUTRALIZED";
                con_desc = "Every active alien in the sector has been wiped out. Base perimeter secured!";
                con_col = make_color_rgb(105, 240, 174);
            } else if (state.combat_concluded_reason == "no_threats") {
                con_title = "ALL CLEAR // NO HOSTILE DETECTIONS";
                con_desc = "No incoming alien threats detected in combat sector.";
                con_col = make_color_rgb(100, 220, 255);
            }
            draw_set_color(con_col);
            draw_text(con_panel_x + con_panel_w * 0.5, con_panel_y + 18, con_title);
            draw_set_color(make_color_rgb(190, 215, 240));
            draw_text(con_panel_x + con_panel_w * 0.5, con_panel_y + 46, con_desc);
            
            var conc_btn_w = 480;
            var conc_btn_h = 44;
            var conc_btn_x = con_panel_x + (con_panel_w - conc_btn_w) * 0.5;
            var conc_btn_y = con_panel_y + 92;
            var conc_b_hover = ui_draw_button(conc_btn_x, conc_btn_y, conc_btn_w, conc_btn_h, "Return to Base", true, true, mx, my, "success", "Space");
            if (conc_b_hover) {
                state.combat_conclude_btn_hover = true;
                state.hover_tooltip = "Close tactical combat display and return to the main base.";
            }
        }
        
        // -------------------------------------------------------------
        // 4. BOTTOM SECTION: TOWER HARDPOINTS
        // -------------------------------------------------------------
        ui_section_label(mx0 + 32, tw_sec_y, "Base hardpoints  -  arm a weapon, then click an alien");
        state.combat_tower_coords = [];
        for (var t = 0; t < 4; t++) {
            var t_x = slot_start_x + t * (slot_w + slot_gap);
            state.combat_tower_coords[t] = [t_x + slot_w * 0.5, slot_y];
            var tres = ui_draw_combat_tower_card(state, t, t_x, slot_y, slot_w, slot_h, mx, my);
            state.combat_tower_hover[t] = tres.hover;
            if (tres.tesla_hover) {
                state.combat_tesla_btn_hover = true;
                state.hover_tooltip = "Discharge the Tesla coil: damages and weakens every active alien.";
            }
        }
        // Splash / pierce arcs
        ui_draw_combat_arcs(state);
        ui_draw_ability_fx(state, true);
        // Floating damage numbers
        if (is_array(state.combat_texts)) {
            draw_set_halign(fa_center); draw_set_valign(fa_middle);
            for (var ct = 0; ct < array_length(state.combat_texts); ct++) {
                var ctx = state.combat_texts[ct];
                var pop = 1 + max(0, (ctx.life - (ctx.max_life - 8)) / 8) * 0.6;
                draw_set_font(ctx.big ? fnt_h1 : fnt_h2);
                draw_set_alpha(clamp(ctx.life / 18, 0, 1));
                if (pop > 1.01) draw_text_transformed_color(ctx.x, ctx.y, ctx.text, pop, pop, 0, ctx.color, ctx.color, ctx.color, ctx.color, draw_get_alpha());
                else ui_text_outline(ctx.x, ctx.y, ctx.text, ctx.color);
            }
            draw_set_alpha(1);
            draw_set_font(fnt_body);
        }
    }
    else if (m.type == "shop") {
        ui_draw_shop(state, mx, my, mx0, my0, mw, mh);
    }
    else if (m.type == "town") {
        ui_draw_market(state, mx, my, mx0, my0, mw, mh);
    }
    else if (m.type == "repair" || m.type == "workstation") {
        ui_draw_workshop(state, mx, my, mx0, my0, mw, mh);
    }
    else if (m.type == "victory" || state.phase == "victory") {
        ui_draw_end_screen(state, mx, my, mx0, my0, mw, mh, true);
    }
    else if (m.type == "game_over" || state.phase == "game_over") {
        ui_draw_end_screen(state, mx, my, mx0, my0, mw, mh, false);
    }
    else if (m.type == "player_setup") {
        draw_set_halign(fa_center); draw_set_valign(fa_top);
        draw_set_color(C_AMBER);
        draw_text(mx0 + mw * 0.5, my0 + 16, "STRIKE TEAM DEPLOYMENT // OPERATIVE SETUP");
        
        draw_set_color(make_color_rgb(180, 200, 220));
        draw_text(mx0 + mw * 0.5, my0 + 38, "Select team size (1-4 players) and pick any role for each operative (duplicates allowed):");
        
        // -------------------------------------------------------------
        // 1. PLAYER COUNT SELECTION BUTTONS
        // -------------------------------------------------------------
        var count_w = 200;
        var count_h = 32;
        var count_x0 = mx0 + (mw - (4 * count_w + 3 * 10)) * 0.5;
        var count_y = my0 + 60;
        
        var count_labels = ["1P Solo (3x Energy)", "2P Duo (1.5x Energy)", "3P Trio (Normal)", "4P Squad (-1 Energy)"];
        for (var c = 0; c < 4; c++) {
            var is_sel = (state.setup_player_count == (c + 1));
            state.setup_count_hover[c] = ui_draw_button(count_x0 + c * (count_w + 10), count_y, count_w, count_h, count_labels[c], true, is_sel, mx, my);
        }
        
        // -------------------------------------------------------------
        // 2. PLAYER ROSTER & INDIVIDUAL ROLE SELECTOR WITH HORIZONTAL SCROLL
        // -------------------------------------------------------------
        var char_classes = game_get_character_classes();
        var num_classes = array_length(char_classes);
        var p_colors = [
            make_color_rgb(229, 57, 53),   // P1 Red
            make_color_rgb(30, 136, 229),  // P2 Blue
            make_color_rgb(253, 216, 53),  // P3 Yellow
            make_color_rgb(67, 160, 71)    // P4 Green
        ];
        
        var row_h = 78;
        var row_spacing = 8;
        var row_y0 = my0 + 102;
        var row_w = mw - 60;
        var row_x = mx0 + 30;
        
        if (!variable_struct_exists(state, "setup_scroll_x") || !is_array(state.setup_scroll_x)) {
            state.setup_scroll_x = [0, 0, 0, 0];
        }
        if (!variable_struct_exists(state, "setup_surf") || !is_array(state.setup_surf)) {
            state.setup_surf = [undefined, undefined, undefined, undefined];
        }
        
        for (var p = 0; p < state.setup_player_count; p++) {
            var ry = row_y0 + p * (row_h + row_spacing);
            
            // Operative card background & color border
            ui_box(row_x, ry, row_x + row_w, ry + row_h, make_color_rgb(26, 33, 46), p_colors[p], 8);
            
            // Editable Player Name Box
            var name_bx = row_x + 12;
            var name_by = ry + 24;
            var name_bw = 140;
            var name_bh = 32;
            
            var is_editing = (state.editing_player_name_idx == p);
            var name_hov = ui_point_in_rect(mx, my, name_bx, name_by, name_bw, name_bh);
            state.setup_name_hover[p] = name_hov;
            
            draw_set_halign(fa_left); draw_set_valign(fa_top);
            draw_set_color(p_colors[p]);
            draw_text(name_bx, ry + 7, "Operative " + string(p + 1) + ":");
            
            ui_box(name_bx, name_by, name_bx + name_bw, name_by + name_bh, is_editing ? make_color_rgb(42, 52, 72) : (name_hov ? make_color_rgb(32, 42, 58) : make_color_rgb(18, 24, 34)), is_editing ? C_AMBER : (name_hov ? c_white : make_color_rgb(80, 100, 130)), 6);
            
            draw_set_valign(fa_middle);
            draw_set_color(is_editing ? C_AMBER : c_white);
            var disp_name = state.setup_player_names[p];
            if (is_editing) {
                var cursor_bar = (state.name_cursor_timer % 30 < 15) ? "|" : "";
                draw_text(name_bx + 8, name_by + name_bh * 0.5, disp_name + cursor_bar);
            } else {
                draw_text(name_bx + 8, name_by + name_bh * 0.5, disp_name);
                if (name_hov) {
                    state.hover_tooltip = "Click to rename Operative " + string(p + 1);
                }
            }
            
            var c_idx = state.setup_player_classes[p] % num_classes;
            var cur_class = char_classes[c_idx];
            
            // Interactive Role Cycler: [<] [ Role Name ] [>]
            var btn_cy = ry + 24;
            state.setup_prev_hover[p] = ui_draw_button(row_x + 160, btn_cy, 34, 32, "<", true, false, mx, my);
            ui_draw_button(row_x + 198, btn_cy, 155, 32, cur_class.name, true, true, mx, my);
            state.setup_next_hover[p] = ui_draw_button(row_x + 357, btn_cy, 34, 32, ">", true, false, mx, my);
            
            // ---------------------------------------------------------
            // Bounded Role Description Section with Horizontal Scrolling
            // ---------------------------------------------------------
            var info_x = row_x + 398;
            var info_y = ry + 8;
            var info_w = (row_x + row_w - 10) - info_x;
            var info_h = row_h - 16;
            
            // Background box for the info section
            ui_box(info_x, info_y, info_x + info_w, info_y + info_h, make_color_rgb(18, 23, 33), make_color_rgb(52, 70, 95), 6);
            
            var p_scaled_e = game_calculate_player_max_energy(cur_class, state.setup_player_count, 0);
            var title_str = cur_class.role + " (" + string(p_scaled_e) + " Energy)  [" + cur_class.perk_tag + "]";
            var desc_str = cur_class.desc;
            var text_max_w = max(string_width(title_str), string_width(desc_str)) + 16;
            var can_scroll = (text_max_w > (info_w - 8));
            var view_w = can_scroll ? (info_w - 56) : (info_w - 8);
            var max_scroll = max(0, text_max_w - view_w);
            
            state.setup_scroll_x[p] = clamp(state.setup_scroll_x[p], 0, max_scroll);
            
            // Mouse wheel scroll when hovered over this operative's info section
            var in_info_box = ui_point_in_rect(mx, my, info_x, info_y, info_w, info_h);
            if (in_info_box && max_scroll > 0) {
                if (mouse_wheel_down()) state.setup_scroll_x[p] = min(max_scroll, state.setup_scroll_x[p] + 40);
                if (mouse_wheel_up()) state.setup_scroll_x[p] = max(0, state.setup_scroll_x[p] - 40);
            }
            
            // Scroll buttons [<] and [>] on the right of the section
            if (can_scroll) {
                var can_sc_left = (state.setup_scroll_x[p] > 0);
                var can_sc_right = (state.setup_scroll_x[p] < max_scroll);
                state.setup_scroll_left_hover[p] = ui_draw_button(info_x + info_w - 50, info_y + 18, 22, 24, "<", can_sc_left, false, mx, my);
                state.setup_scroll_right_hover[p] = ui_draw_button(info_x + info_w - 25, info_y + 18, 22, 24, ">", can_sc_right, false, mx, my);
            } else {
                state.setup_scroll_left_hover[p] = false;
                state.setup_scroll_right_hover[p] = false;
            }
            
            // Surface-clipped text rendering (guarantees text NEVER bleeds outside the section)
            var surf_w = max(1, view_w);
            var surf_h = max(1, info_h - 6);
            
            if (!is_undefined(state.setup_surf[p]) && surface_exists(state.setup_surf[p])) {
                if (surface_get_width(state.setup_surf[p]) != surf_w || surface_get_height(state.setup_surf[p]) != surf_h) {
                    surface_free(state.setup_surf[p]);
                    state.setup_surf[p] = surface_create(surf_w, surf_h);
                }
            } else {
                state.setup_surf[p] = surface_create(surf_w, surf_h);
            }
            
            surface_set_target(state.setup_surf[p]);
            draw_clear_alpha(c_black, 0);
            
            draw_set_halign(fa_left); draw_set_valign(fa_top);
            var sx = 6 - state.setup_scroll_x[p];
            
            // Role Title & Tag
            draw_set_color(C_AMBER);
            draw_text(sx, 4, title_str);
            
            // Role Description
            draw_set_color(make_color_rgb(190, 215, 245));
            draw_text(sx, 26, desc_str);
            
            surface_reset_target();
            draw_surface(state.setup_surf[p], info_x + 4, info_y + 3);
        }
        
        // -------------------------------------------------------------
        // 3. START MISSION / DEPLOY BUTTON
        // -------------------------------------------------------------
        var start_btn_w = 460;
        var start_btn_h = 44;
        var start_btn_x = mx0 + (mw - start_btn_w) * 0.5;
        var start_btn_y = my0 + mh - 54;
        state.setup_start_hover = ui_draw_button(start_btn_x, start_btn_y, start_btn_w, start_btn_h, "DEPLOY STRIKE TEAM (START MISSION)", true, true, mx, my);
    }
    else if (m.type == "settings") {
        ui_draw_settings(state, mx, my, mx0, my0, mw, mh);
    }
}

// =============================================================================
// SCREEN RENDERING FUNCTIONS: TITLE, LOCAL SETUP, ONLINE MULTIPLAYER
// =============================================================================

/// @desc Draws animated background starfield and subtle deep space nebula
function ui_draw_screen_starfield(state) {
    // Deep space gradient
    draw_set_color(make_color_rgb(10, 14, 22));
    draw_rectangle(0, 0, 1920, 1080, false);
    
    // Ambient nebula glows (smooth radial gradients that drift slowly)
    var nt = current_time / 1000;
    ui_glow(450 + sin(nt * 0.05) * 40, 320, 620, make_color_rgb(30, 90, 160), 0.35);
    ui_glow(1480, 700 + cos(nt * 0.04) * 30, 700, make_color_rgb(110, 50, 150), 0.28);
    ui_glow(960, 540, 420, make_color_rgb(16, 110, 110), 0.18);
    
    // Subtle sci-fi background grid
    draw_set_alpha(0.04);
    draw_set_color(make_color_rgb(100, 181, 246));
    for (var gx = 0; gx <= 1920; gx += 80) {
        draw_line(gx, 0, gx, 1080);
    }
    for (var gy = 0; gy <= 1080; gy += 80) {
        draw_line(0, gy, 1920, gy);
    }
    draw_set_alpha(1.0);
    
    // Moving starfield
    if (variable_struct_exists(state, "title_stars") && is_array(state.title_stars)) {
        for (var s = 0; s < array_length(state.title_stars); s++) {
            var st = state.title_stars[s];
            st.x -= st.spd;
            if (st.x < 0) {
                st.x = 1920;
                st.y = random(1080);
            }
            st.twinkle += 0.05;
            var cur_alpha = st.alpha * (0.6 + 0.4 * sin(st.twinkle));
            draw_set_alpha(cur_alpha);
            draw_set_color(c_white);
            if (st.size > 1.8) {
                draw_circle(st.x, st.y, st.size * 0.5, false);
            } else {
                draw_point(st.x, st.y);
            }
        }
        draw_set_alpha(1.0);
    }
}

/// @desc Draws distinct sci-fi vector emblem for character classes
function ui_draw_class_emblem(ex, ey, class_id, p_color, is_large = false) {
    var scale = is_large ? 1.4 : 1.0;
    
    // Circular background plate
    var bg_rad = 34 * scale;
    draw_set_color(make_color_rgb(18, 24, 34));
    draw_circle(ex, ey, bg_rad, false);
    draw_set_color(p_color);
    draw_circle(ex, ey, bg_rad, true);
    draw_circle(ex, ey, bg_rad - 3, true);
    
    draw_set_color(p_color);
    switch (class_id) {
        case "scout": {
            // Winged swift chevrons
            var s = 14 * scale;
            draw_triangle(ex, ey - s * 1.3, ex - s * 1.2, ey + s * 0.5, ex, ey, false);
            draw_triangle(ex, ey - s * 1.3, ex + s * 1.2, ey + s * 0.5, ex, ey, false);
            draw_triangle(ex, ey - s * 0.3, ex - s * 1.0, ey + s * 1.2, ex, ey + s * 0.6, false);
            draw_triangle(ex, ey - s * 0.3, ex + s * 1.0, ey + s * 1.2, ex, ey + s * 0.6, false);
            break;
        }
        case "engineer": {
            // Fortified shield + inner wrench/gear
            var s = 15 * scale;
            draw_rectangle(ex - s * 0.7, ey - s, ex + s * 0.7, ey + s * 0.4, false);
            draw_triangle(ex - s * 0.7, ey + s * 0.4, ex + s * 0.7, ey + s * 0.4, ex, ey + s * 1.3, false);
            draw_set_color(c_white);
            draw_circle(ex, ey - s * 0.2, 5 * scale, true);
            draw_line_width(ex - s * 0.5, ey + s * 0.3, ex + s * 0.5, ey - s * 0.7, 3);
            break;
        }
        case "miner": {
            // Crossed pickaxe and mineral core
            var s = 16 * scale;
            draw_line_width(ex - s * 0.8, ey + s * 0.8, ex + s * 0.8, ey - s * 0.8, 3 * scale);
            draw_triangle(ex + s * 0.4, ey - s * 1.1, ex + s * 1.1, ey - s * 0.4, ex + s * 0.6, ey - s * 0.6, false);
            draw_set_color(make_color_rgb(255, 215, 0));
            draw_triangle(ex, ey - 6 * scale, ex - 6 * scale, ey, ex, ey + 6 * scale, false);
            draw_triangle(ex, ey - 6 * scale, ex + 6 * scale, ey, ex, ey + 6 * scale, false);
            break;
        }
        case "gunner": {
            // Heavy dual artillery barrels & crosshair
            var s = 16 * scale;
            draw_rectangle(ex - s * 0.6, ey - s * 1.1, ex - s * 0.2, ey + s * 0.6, false);
            draw_rectangle(ex + s * 0.2, ey - s * 1.1, ex + s * 0.6, ey + s * 0.6, false);
            draw_rectangle(ex - s * 0.8, ey + s * 0.3, ex + s * 0.8, ey + s * 0.9, false);
            draw_set_color(c_white);
            draw_circle(ex, ey - s * 0.2, 7 * scale, true);
            draw_line(ex - 10 * scale, ey - s * 0.2, ex + 10 * scale, ey - s * 0.2);
            draw_line(ex, ey - s * 0.2 - 10 * scale, ex, ey - s * 0.2 + 10 * scale);
            break;
        }
        case "pathfinder": {
            // 8-point compass star
            var s = 17 * scale;
            draw_triangle(ex, ey - s * 1.2, ex - s * 0.3, ey, ex + s * 0.3, ey, false);
            draw_triangle(ex, ey + s * 1.2, ex - s * 0.3, ey, ex + s * 0.3, ey, false);
            draw_triangle(ex - s * 1.2, ey, ex, ey - s * 0.3, ex, ey + s * 0.3, false);
            draw_triangle(ex + s * 1.2, ey, ex, ey - s * 0.3, ex, ey + s * 0.3, false);
            draw_set_color(c_white);
            draw_circle(ex, ey, 4 * scale, false);
            break;
        }
        default: {
            // Survivor: Balanced tactical crest & reticle
            var s = 16 * scale;
            draw_circle(ex, ey, s * 0.8, true);
            draw_line(ex - s, ey, ex + s, ey);
            draw_line(ex, ey - s, ex, ey + s);
            draw_set_color(c_white);
            draw_circle(ex, ey, 3 * scale, false);
            break;
        }
    }
}

/// @desc Title screen: animated planet horizon, glowing logo and a keyboard/mouse menu
function ui_draw_title_screen(state, mx, my) {
    ui_draw_screen_starfield(state);
    var t = current_time / 1000;

    // Planet horizon with atmosphere glow
    var pcx = 1300, pcy = 2050, pr = 1250;
    // Atmosphere: gradient band hugging the horizon
    draw_primitive_begin(pr_trianglestrip);
    for (var ang = 40; ang <= 140; ang += 1.5) {
        draw_vertex_color(pcx + lengthdir_x(pr + 150, ang), pcy + lengthdir_y(pr + 150, ang), make_color_rgb(40, 120, 220), 0);
        draw_vertex_color(pcx + lengthdir_x(pr, ang), pcy + lengthdir_y(pr, ang), make_color_rgb(60, 150, 255), 0.35);
    }
    draw_primitive_end();
    // Outpost silhouette. Drawn before the planet so each building's base is buried below the curved horizon.
    var blds = [[1336, 54, 56], [1398, 32, 96], [1462, 100, 46], [1534, 22, 78], [1574, 46, 30]];
    var spire_x = 0, spire_y = 0, mast_x = 0, mast_y = 0;
    for (var bi = 0; bi < array_length(blds); bi++) {
        var bx = blds[bi][0], bw = blds[bi][1], bh = blds[bi][2];
        var y_l = pcy - sqrt(max(0, sqr(pr) - sqr(bx - bw * 0.5 - pcx)));
        var y_r = pcy - sqrt(max(0, sqr(pr) - sqr(bx + bw * 0.5 - pcx)));
        var base = max(y_l, y_r) + 2;
        var top = min(y_l, y_r) - bh;
        draw_set_color(make_color_rgb(14, 22, 36));
        draw_rectangle(bx - bw * 0.5, top, bx + bw * 0.5, base + 60, false);
        draw_set_color(make_color_rgb(30, 48, 74));
        draw_line(bx - bw * 0.5, top, bx + bw * 0.5, top);
        if (bi == 1) {
            draw_set_color(make_color_rgb(14, 22, 36));
            draw_triangle(bx - bw * 0.5 - 8, top, bx + bw * 0.5 + 8, top, bx, top - 34, false);
            spire_x = bx; spire_y = top - 36;
        }
        if (bi == 3) { mast_x = bx; mast_y = top - 3; }
        // Lit windows
        for (var wy = top + 10; wy < base - 12; wy += 14) {
            for (var wx = bx - bw * 0.5 + 8; wx < bx + bw * 0.5 - 8; wx += 12) {
                if (((wx * 7 + wy * 13) mod 5) < 2) {
                    draw_set_color(make_color_rgb(255, 196, 110));
                    draw_set_alpha(0.55 + 0.25 * sin(t * 0.8 + wx + wy));
                    draw_rectangle(wx, wy, wx + 4, wy + 5, false);
                    draw_set_alpha(1);
                }
            }
        }
    }
    // Planet body as a finely tessellated arc so the horizon stays perfectly smooth
    draw_set_color(make_color_rgb(9, 15, 26));
    draw_primitive_begin(pr_trianglefan);
    draw_vertex(pcx, pcy);
    for (var ang = 30; ang <= 150; ang += 1) draw_vertex(pcx + lengthdir_x(pr, ang), pcy + lengthdir_y(pr, ang));
    draw_primitive_end();
    draw_set_color(make_color_rgb(90, 180, 255));
    for (var ang = 30; ang < 150; ang += 1) {
        draw_line_width(pcx + lengthdir_x(pr, ang), pcy + lengthdir_y(pr, ang), pcx + lengthdir_x(pr, ang + 1), pcy + lengthdir_y(pr, ang + 1), 2);
    }
    var blink = (frac(t * 0.7) < 0.5);
    draw_set_color(blink ? make_color_rgb(255, 80, 80) : make_color_rgb(90, 30, 30));
    draw_circle(spire_x, spire_y, 3, false);
    if (blink) ui_glow(spire_x, spire_y, 18, make_color_rgb(255, 80, 80), 0.6);
    draw_set_color(make_color_rgb(120, 220, 255));
    draw_circle(mast_x, mast_y, 2, false);
    // Distant swarm silhouettes drifting over the planet
    for (var i = 0; i < 7; i++) {
        var sx = 1920 - ((t * (18 + i * 4) + i * 260) mod 2200) + 140;
        var sy = 520 + i * 34 + sin(t * 1.3 + i) * 12;
        draw_set_alpha(0.35);
        ui_draw_alien_glyph(sx, sy, (i mod 3 == 0) ? "drooper" : "drone", 1 + (i mod 3), 22 + (i mod 3) * 6, t + i, 0);
        draw_set_alpha(1);
    }

    // Logo
    var lx = 160, ly = 210;
    var intro = 1 - (state[$ "transition"] ?? 0);
    draw_set_font(fnt_small);
    draw_set_halign(fa_left); draw_set_valign(fa_middle);
    draw_set_color(C_ACCENT);
    draw_text(lx + 4, ly - 82, "CO-OP OUTPOST DEFENSE   //   1-4 OPERATIVES   //   LOCAL & LAN");
    draw_set_color(C_ACCENT);
    draw_set_font(fnt_title);
    var title_w = string_width("ALIEN ATTACK");
    draw_line_width(lx, ly - 64, lx + 120 * intro + title_w - 120, ly - 64, 2);
    ui_glow(lx + 360, ly + 10, 260, C_ACCENT, 0.12 + 0.04 * sin(t * 2));
    draw_set_alpha(0.6);
    draw_set_color(C_ACCENT_D);
    draw_text(lx + 4, ly + 6, "ALIEN ATTACK");
    draw_set_alpha(1);
    draw_set_color(c_white);
    draw_text(lx, ly, "ALIEN ATTACK");
    draw_set_font(fnt_h2);
    draw_set_color(C_AMBER);
    draw_text(lx + 6, ly + 74, "HOLD THE OUTPOST FOR 20 DAYS");
    // Autotest "showcase" capture: just the logo and the planet, no menu, footer or credits
    if (autotest_active() && (global.at[$ "showcase"] ?? false)) { draw_set_font(fnt_body); return; }

    // Menu
    var items = [
        ["PLAY LOCAL", "1-4 operatives sharing this screen"],
        ["PLAY ON LAN", "Host or join a squad on your Wi-Fi network"],
        ["HOW TO PLAY", "Rules and controls"],
        ["SETTINGS", "Display, audio and gameplay options"],
        ["QUIT", "Exit to desktop"]
    ];
    var my0 = 430, bh = 70;
    state.title_hover = -1;
    state.title_btn_local_hover = false; state.title_btn_online_hover = false; state.title_btn_settings_hover = false; state.title_btn_quit_hover = false;
    for (var i = 0; i < array_length(items); i++) {
        var by = my0 + i * (bh + 6);
        var hov = ui_point_in_rect(mx, my, lx - 20, by, 560, bh);
        if (hov && is_undefined(state.modal)) {
            state.title_hover = i;
            state.title_sel = i;
        }
        var sel = (state[$ "title_sel"] ?? 0) == i;
        var a = ui_anim("title_item" + string(i), sel ? 1 : 0, 0.22);
        if (sel) global.ui_hover_key = "title" + string(i);
        // Highlight bar
        if (a > 0.01) {
            draw_set_alpha(0.85 * a);
            draw_set_color(make_color_rgb(12, 30, 46));
            draw_rectangle(lx - 20, by, lx - 20 + 560 * a, by + bh, false);
            draw_set_alpha(a);
            draw_set_color(i == 4 ? C_BAD : C_ACCENT);
            draw_rectangle(lx - 20, by, lx - 15, by + bh, false);
            draw_set_alpha(1);
        }
        draw_set_font(fnt_h2);
        draw_set_halign(fa_left); draw_set_valign(fa_middle);
        draw_set_color(ui_col_mix(C_DIM, (i == 4) ? C_BAD : c_white, a));
        draw_text(lx + 10 + a * 14, by + 26, items[i][0]);
        draw_set_font(fnt_small);
        draw_set_color(ui_col_mix(C_FAINT, C_DIM, a));
        draw_text(lx + 10 + a * 14, by + 52, items[i][1]);
    }

    // Footer
    draw_set_font(fnt_small);
    draw_set_halign(fa_left); draw_set_valign(fa_middle);
    draw_set_color(C_FAINT);
    var kx = lx - 20;
    kx += ui_keycap(kx, 1030, "W") + 4;
    kx += ui_keycap(kx, 1030, "S") + 8;
    draw_text(kx, 1030, "Navigate");
    kx += 80;
    kx += ui_keycap(kx, 1030, "Enter") + 8;
    draw_set_color(C_FAINT);
    draw_text(kx, 1030, "Select");
    kx += 70;
    kx += ui_keycap(kx, 1030, "F11") + 8;
    draw_set_color(C_FAINT);
    draw_text(kx, 1030, "Fullscreen");
    draw_set_halign(fa_right);
    draw_text(1890, 1030, "V2.3  -  LAN ports TCP 6510 / UDP 6511-6512");

    // Credits (top right)
    var credits = ["Ethan Farrell", "Owen McCracken", "Joshua Gallo"];
    var cr_a = clamp(intro, 0, 1);
    var cr_x1 = 1880, cr_y = 70;
    var cr_w = 300;
    draw_set_alpha(0.55 * cr_a);
    draw_set_color(make_color_rgb(8, 14, 24));
    draw_roundrect_ext(cr_x1 - cr_w, cr_y, cr_x1, cr_y + 58 + array_length(credits) * 34, 12, 12, false);
    draw_set_alpha(cr_a);
    draw_set_color(C_ACCENT);
    draw_line_width(cr_x1 - cr_w + 20, cr_y + 46, cr_x1 - 20, cr_y + 46, 2);
    draw_set_font(fnt_small);
    draw_set_halign(fa_right); draw_set_valign(fa_middle);
    draw_set_color(C_ACCENT);
    draw_text(cr_x1 - 20, cr_y + 26, "CREATED BY");
    draw_set_font(fnt_h3);
    for (var ci = 0; ci < array_length(credits); ci++) {
        draw_set_color(c_white);
        draw_text(cr_x1 - 20, cr_y + 72 + ci * 34, credits[ci]);
    }
    draw_set_alpha(1);
    draw_set_font(fnt_body);
}

/// @desc Draws dedicated, significantly improved Local Setup Screen (1-4 players & character roles)
function ui_draw_local_setup_screen(state, mx, my) {
    ui_draw_screen_starfield(state);
    
    var con_x = 70;
    var con_y = 35;
    var con_w = 1780;
    var con_h = 1010;
    
    // Main Console Housing
    ui_box(con_x, con_y, con_x + con_w, con_y + con_h, make_color_rgb(16, 22, 32), make_color_rgb(44, 60, 84), 14);
    
    // High-tech corner brackets
    draw_set_color(make_color_rgb(0, 229, 255));
    draw_line_width(con_x, con_y + 30, con_x, con_y, 3);
    draw_line_width(con_x, con_y, con_x + 30, con_y, 3);
    draw_line_width(con_x + con_w, con_y + 30, con_x + con_w, con_y, 3);
    draw_line_width(con_x + con_w - 30, con_y, con_x + con_w, con_y, 3);
    draw_line_width(con_x, con_y + con_h - 30, con_x, con_y + con_h, 3);
    draw_line_width(con_x, con_y + con_h, con_x + 30, con_y + con_h, 3);
    draw_line_width(con_x + con_w, con_y + con_h - 30, con_x + con_w, con_y + con_h, 3);
    draw_line_width(con_x + con_w - 30, con_y + con_h, con_x + con_w, con_y + con_h, 3);
    
    // Header Bar
    ui_box(con_x + 10, con_y + 10, con_x + con_w - 10, con_y + 70, make_color_rgb(24, 32, 48), make_color_rgb(52, 73, 94), 8);
    
    draw_set_halign(fa_left); draw_set_valign(fa_middle);
    draw_set_color(C_AMBER);
    ui_text_scaled(con_x + 30, con_y + 32, "TACTICAL SQUAD BRIEFING // ROSTER ALLOCATION", 1.35);
    draw_set_color(make_color_rgb(140, 180, 215));
    draw_text(con_x + 30, con_y + 54, "Select operative count and assign specialized tactical classes.");
    
    // -----------------------------------------------------------------
    // SECTION 1: SQUAD SIZE SELECTOR CARDS (Top Row)
    // -----------------------------------------------------------------
    var count_y = con_y + 85;
    var count_h = 75;
    var count_spacing = 16;
    var count_w = (con_w - 60 - count_spacing * 3) / 4;
    
    var size_info = [
        ["1 SOLO SURVIVOR", "Pure solo endurance"],
        ["2 DUO SQUAD", "Coordinated tactical pair"],
        ["3 TRIO FIRETEAM", "Balanced squad distribution"],
        ["4 BATTALION", "Full 4-corner defense coverage"]
    ];
    
    for (var c = 0; c < 4; c++) {
        var cx = con_x + 30 + c * (count_w + count_spacing);
        var is_sel = (state.setup_player_count == (c + 1));
        var chov = ui_point_in_rect(mx, my, cx, count_y, count_w, count_h);
        state.local_setup_count_hover[c] = chov;
        
        var card_bg = is_sel ? make_color_rgb(32, 60, 88) : (chov ? make_color_rgb(28, 40, 58) : make_color_rgb(20, 26, 38));
        var card_bd = is_sel ? C_AMBER : (chov ? c_white : make_color_rgb(60, 80, 110));
        
        ui_box(cx, count_y, cx + count_w, count_y + count_h, card_bg, card_bd, 8);
        if (is_sel) {
            draw_roundrect_ext(cx + 1, count_y + 1, cx + count_w - 1, count_y + count_h - 1, 8, 8, true);
        }
        
        draw_set_halign(fa_left); draw_set_valign(fa_top);
        draw_set_color(is_sel ? C_AMBER : (chov ? c_white : make_color_rgb(180, 205, 230)));
        ui_text_scaled(cx + 16, count_y + 14, size_info[c][0], 1.1);

        draw_set_color(is_sel ? make_color_rgb(200, 215, 235) : make_color_rgb(130, 145, 165));
        draw_text(cx + 16, count_y + 44, size_info[c][1]);
        
        // Active radio check indicator on right
        var rad_x = cx + count_w - 24;
        var rad_y = count_y + 22;
        draw_set_color(is_sel ? C_AMBER : make_color_rgb(60, 75, 100));
        draw_circle(rad_x, rad_y, 9, is_sel ? false : true);
        if (is_sel) {
            draw_set_color(c_black);
            draw_circle(rad_x, rad_y, 4, false);
        }
    }
    
    // -----------------------------------------------------------------
    // SECTION 2: OPERATIVE DOSSIER CARDS (Middle Row)
    // -----------------------------------------------------------------
    var p_colors = [
        make_color_rgb(229, 57, 53),   // P1 Red
        make_color_rgb(30, 136, 229),  // P2 Blue
        make_color_rgb(253, 216, 53),  // P3 Yellow
        make_color_rgb(67, 160, 71)    // P4 Green
    ];
    
    var char_classes = game_get_character_classes();
    var num_classes = array_length(char_classes);
    var p_count = state.setup_player_count;
    
    var dossier_y = count_y + count_h + 16;
    var dossier_h = 710;
    var d_spacing = 18;
    var total_w = con_w - 60;
    var card_w = (total_w - d_spacing * (p_count - 1)) / p_count;
    
    for (var p = 0; p < p_count; p++) {
        var card_x = con_x + 30 + p * (card_w + d_spacing);
        var c_idx = state.setup_player_classes[p] % num_classes;
        var p_class = char_classes[c_idx];
        var p_col = p_colors[p];
        var calc_energy = game_calculate_player_max_energy(p_class, p_count, 0);
        
        // Card Body Housing
        ui_box(card_x, dossier_y, card_x + card_w, dossier_y + dossier_h, make_color_rgb(20, 26, 38), p_col, 10);
        draw_roundrect_ext(card_x + 1, dossier_y + 1, card_x + card_w - 1, dossier_y + dossier_h - 1, 10, 10, true);
        
        // 1. Operative Header Strip
        draw_set_color(p_col);
        draw_roundrect_ext(card_x + 4, dossier_y + 4, card_x + card_w - 4, dossier_y + 42, 6, 6, false);
        
        draw_set_halign(fa_left); draw_set_valign(fa_middle);
        draw_set_color(c_black);
        ui_text_scaled(card_x + 16, dossier_y + 23, "OPERATIVE 0" + string(p + 1), 1.15);
        
        draw_set_halign(fa_right);
        draw_text(card_x + card_w - 16, dossier_y + 23, "TEAM SLOT " + string(p + 1));
        
        // 2. Callsign / Name Plate
        var name_bx = card_x + 16;
        var name_by = dossier_y + 54;
        var name_bw = card_w - 32;
        var name_bh = 46;
        
        var is_editing = (state.editing_player_name_idx == p);
        var name_hov = ui_point_in_rect(mx, my, name_bx, name_by, name_bw, name_bh);
        state.local_setup_name_hover[p] = name_hov;
        
        ui_box(name_bx, name_by, name_bx + name_bw, name_by + name_bh, is_editing ? make_color_rgb(38, 52, 74) : (name_hov ? make_color_rgb(30, 42, 60) : make_color_rgb(14, 18, 28)), is_editing ? C_AMBER : (name_hov ? c_white : make_color_rgb(70, 95, 130)), 6);
        
        var name_cy = name_by + name_bh * 0.5;
        draw_set_font(fnt_small);
        draw_set_halign(fa_left); draw_set_valign(fa_middle);
        draw_set_color(make_color_rgb(130, 160, 195));
        draw_text(name_bx + 14, name_cy, "CALLSIGN");
        var lab_w = string_width("CALLSIGN");

        var disp_name = state.setup_player_names[p];
        if (is_editing && ((state.name_cursor_timer div 25) % 2 == 0)) {
            disp_name += "|";
        }
        draw_set_font(fnt_h3);
        draw_set_color(is_editing ? C_AMBER : c_white);
        draw_text(name_bx + 14 + lab_w + 14, name_cy, disp_name);

        draw_set_font(fnt_small);
        draw_set_halign(fa_right);
        draw_set_color(make_color_rgb(90, 115, 145));
        draw_text(name_bx + name_bw - 12, name_cy, is_editing ? "Typing..." : "Edit");
        draw_set_font(fnt_body);
        
        // 3. Class Navigation Bar (< Class Name >)
        var cycler_y = name_by + name_bh + 14;
        var cycler_h = 52;
        var arrow_w = 46;
        
        var prev_x = card_x + 16;
        var next_x = card_x + card_w - 16 - arrow_w;
        var cname_x = prev_x + arrow_w + 8;
        var cname_w = next_x - cname_x - 8;
        
        var prev_hov = ui_draw_button(prev_x, cycler_y, arrow_w, cycler_h, "<", true, false, mx, my);
        var next_hov = ui_draw_button(next_x, cycler_y, arrow_w, cycler_h, ">", true, false, mx, my);
        state.local_setup_prev_hover[p] = prev_hov;
        state.local_setup_next_hover[p] = next_hov;
        
        ui_box(cname_x, cycler_y, cname_x + cname_w, cycler_y + cycler_h, make_color_rgb(26, 36, 52), make_color_rgb(52, 73, 94), 6);
        
        draw_set_halign(fa_center); draw_set_valign(fa_middle);
        draw_set_color(C_AMBER);
        ui_text_scaled(cname_x + cname_w * 0.5, cycler_y + 18, p_class.name, 1.2);
        draw_set_color(make_color_rgb(100, 181, 246));
        draw_text(cname_x + cname_w * 0.5, cycler_y + 38, "// " + p_class.role + " //");
        
        // 4. Class Emblem & Holographic Avatar Plate
        var avatar_y = cycler_y + cycler_h + 14;
        var avatar_h = 135;
        ui_box(card_x + 16, avatar_y, card_x + card_w - 16, avatar_y + avatar_h, make_color_rgb(14, 18, 28), make_color_rgb(40, 56, 80), 8);
        
        // Draw Class Emblem Vector
        var emblem_cx = card_x + card_w * 0.5;
        var emblem_cy = avatar_y + avatar_h * 0.5;
        ui_draw_class_emblem(emblem_cx, emblem_cy, p_class.id, p_col, true);
        
        // 5. Tactical Specification Dossier Box
        var spec_y = avatar_y + avatar_h + 14;
        var spec_h = 230;
        var spec_w = card_w - 32;
        var spec_x = card_x + 16;
        
        ui_box(spec_x, spec_y, spec_x + spec_w, spec_y + spec_h, make_color_rgb(16, 22, 34), make_color_rgb(45, 62, 88), 8);
        
        draw_set_halign(fa_left); draw_set_valign(fa_top);
        draw_set_color(make_color_rgb(0, 229, 255));
        draw_text(spec_x + 14, spec_y + 12, "[FIELD SPECIFICATIONS]");
        
        // Perk Tag Badge
        ui_box(spec_x + 14, spec_y + 36, spec_x + spec_w - 14, spec_y + 64, make_color_rgb(32, 45, 65), make_color_rgb(64, 90, 130), 4);
        
        draw_set_valign(fa_middle);
        draw_set_color(C_AMBER);
        draw_text(spec_x + 22, spec_y + 50, p_class.perk_tag);
        
        // Descriptive perks text
        draw_set_valign(fa_top);
        draw_set_color(c_white);
        ui_text_ext(spec_x + 14, spec_y + 74, p_class.desc, 20, spec_w - 28);
        
        // Base Energy & Move Cost stat line
        var move_cost_str = (p_class.id == "scout" || p_class.id == "pathfinder") ? "1 Energy (Agile)" : "2 Energy (Standard)";
        draw_set_color(make_color_rgb(140, 185, 220));
        draw_text(spec_x + 14, spec_y + 172, "Tactical Movement Cost: " + move_cost_str);
        
        var b_e = p_class.bonus_energy;
        var b_str = (b_e > 0) ? ("+" + string(b_e)) : string(b_e);
        draw_text(spec_x + 14, spec_y + 196, "Class Base Energy Modifier: " + b_str);
        
        // 6. Max Energy Plate (Bottom of Dossier Card)
        var eplate_y = dossier_y + dossier_h - 70;
        var eplate_h = 56;
        var eplate_x = card_x + 16;
        var eplate_w = card_w - 32;
        
        ui_box(eplate_x, eplate_y, eplate_x + eplate_w, eplate_y + eplate_h, make_color_rgb(26, 38, 56), make_color_rgb(255, 215, 0), 8);
        
        draw_set_halign(fa_left); draw_set_valign(fa_middle);
        draw_set_color(c_white);
        ui_text_scaled(eplate_x + 16, eplate_y + eplate_h * 0.5, "STARTING ENERGY:", 1.1);
        
        draw_set_halign(fa_right);
        draw_set_color(C_AMBER);
        ui_text_scaled(eplate_x + eplate_w - 44, eplate_y + eplate_h * 0.5, string(calc_energy), 1.4);
        ui_draw_lightning(eplate_x + eplate_w - 20, eplate_y + eplate_h * 0.5, 20, true);
    }
    
    // -----------------------------------------------------------------
    // SECTION 3: BOTTOM NAVIGATION & LAUNCH BUTTONS
    // -----------------------------------------------------------------
    var bottom_y = con_y + con_h - 75;
    
    // Back to Title Button
    var back_w = 260;
    var back_h = 52;
    var back_x = con_x + 30;
    var back_hov = ui_draw_button(back_x, bottom_y, back_w, back_h, "< BACK TO TITLE", true, false, mx, my);
    state.local_setup_back_hover = back_hov;
    
    // Launch Mission Button
    var launch_w = 540;
    var launch_h = 56;
    var launch_x = con_x + con_w - 30 - launch_w;
    var l_hov = ui_point_in_rect(mx, my, launch_x, bottom_y, launch_w, launch_h);
    state.local_setup_start_hover = l_hov;
    
    ui_box(launch_x, bottom_y, launch_x + launch_w, bottom_y + launch_h, l_hov ? make_color_rgb(46, 204, 113) : make_color_rgb(39, 174, 96), l_hov ? C_AMBER : c_white, 10);
    draw_roundrect_ext(launch_x + 1, bottom_y + 1, launch_x + launch_w - 1, bottom_y + launch_h - 1, 10, 10, true);
    
    draw_set_halign(fa_center); draw_set_valign(fa_middle);
    draw_set_color(l_hov ? c_black : c_white);
    ui_text_scaled(launch_x + launch_w * 0.5, bottom_y + launch_h * 0.5, "LAUNCH MISSION   [ENTER]", 1.15);
}

/// @desc Draws Callsign / Username Entry Screen for Online Wi-Fi Multiplayer
function ui_draw_online_username_screen(state, mx, my) {
    ui_draw_screen_starfield(state);
    
    var term_w = 760;
    var term_h = 520;
    var term_x = (1920 - term_w) * 0.5;
    var term_y = (1080 - term_h) * 0.5;
    
    // Terminal Housing
    ui_box(term_x, term_y, term_x + term_w, term_y + term_h, make_color_rgb(18, 24, 36), make_color_rgb(0, 180, 216), 14);
    
    // Glowing Laser Accent Brackets
    draw_set_color(make_color_rgb(0, 229, 255));
    draw_line_width(term_x, term_y + 24, term_x, term_y, 3);
    draw_line_width(term_x, term_y, term_x + 24, term_y, 3);
    draw_line_width(term_x + term_w, term_y + 24, term_x + term_w, term_y, 3);
    draw_line_width(term_x + term_w - 24, term_y, term_x + term_w, term_y, 3);
    draw_line_width(term_x, term_y + term_h - 24, term_x, term_y + term_h, 3);
    draw_line_width(term_x, term_y + term_h, term_x + 24, term_y + term_h, 3);
    draw_line_width(term_x + term_w, term_y + term_h - 24, term_x + term_w, term_y + term_h, 3);
    draw_line_width(term_x + term_w - 24, term_y + term_h, term_x + term_w, term_y + term_h, 3);
    
    // Header
    draw_set_halign(fa_center); draw_set_valign(fa_top);
    draw_set_color(make_color_rgb(0, 229, 255));
    ui_text_scaled(960, term_y + 36, "OPERATIVE IDENTIFICATION TERMINAL", 1.4);
    draw_set_color(make_color_rgb(140, 185, 225));
    draw_text(960, term_y + 76, "// SECURE LOCAL WI-FI PROTOCOL // LAN DISCOVERY REGISTRATION //");
    
    draw_set_color(make_color_rgb(45, 65, 95));
    draw_line(term_x + 40, term_y + 106, term_x + term_w - 40, term_y + 106);
    
    // Information Notice
    draw_set_color(make_color_rgb(200, 225, 245));
    ui_text_ext(960, term_y + 130, "Please enter your Tactical Callsign before entering public Wi-Fi rooms.\nOther players on your local network will identify your room and actions by this name.", 24, term_w - 100);
    
    // Textbox
    var input_w = 560;
    var input_h = 58;
    var input_x = 960 - input_w * 0.5;
    var input_y = term_y + 225;
    
    ui_box(input_x, input_y, input_x + input_w, input_y + input_h, make_color_rgb(12, 16, 24), C_AMBER, 8);
    draw_roundrect_ext(input_x + 1, input_y + 1, input_x + input_w - 1, input_y + input_h - 1, 8, 8, true);
    
    var disp_input = state.net_username_input;
    if ((state.name_cursor_timer div 25) % 2 == 0) {
        disp_input += "|";
    }
    
    draw_set_halign(fa_center); draw_set_valign(fa_middle);
    draw_set_color(c_white);
    ui_text_scaled(960, input_y + input_h * 0.5, disp_input, 1.4);
    
    draw_set_color(make_color_rgb(100, 130, 165));
    draw_text(960, input_y + input_h + 24, "Type your callsign (up to 14 characters) and press ENTER to confirm.");
    
    // Error Notification Banner (if any)
    if (state.net_error_timer > 0 && state.net_error_message != "") {
        draw_set_color(make_color_rgb(231, 76, 60));
        draw_text(960, input_y + input_h + 52, state.net_error_message);
    }
    
    // Bottom Buttons
    var btn_w = 260;
    var btn_h = 52;
    var by = term_y + term_h - 75;
    
    state.online_user_back_hover = ui_draw_button(term_x + 50, by, btn_w, btn_h, "< BACK TO TITLE", true, false, mx, my);
    
    var conf_w = 360;
    var conf_x = term_x + term_w - 50 - conf_w;
    var conf_hov = ui_point_in_rect(mx, my, conf_x, by, conf_w, btn_h);
    state.online_user_confirm_hover = conf_hov;
    
    ui_box(conf_x, by, conf_x + conf_w, by + btn_h, conf_hov ? make_color_rgb(46, 204, 113) : make_color_rgb(39, 174, 96), conf_hov ? C_AMBER : c_white, 8);
    
    draw_set_halign(fa_center); draw_set_valign(fa_middle);
    draw_set_color(conf_hov ? c_black : c_white);
    ui_text_scaled(conf_x + conf_w * 0.5, by + btn_h * 0.5, "CONTINUE TO WI-FI ROOMS >>", 1.1);
}

/// @desc Draws Public Room Browser for Local Wi-Fi Multiplayer
function ui_draw_online_browser_screen(state, mx, my) {
    ui_draw_screen_starfield(state);
    
    var con_x = 70;
    var con_y = 35;
    var con_w = 1780;
    var con_h = 1010;
    
    // Console Housing
    ui_box(con_x, con_y, con_x + con_w, con_y + con_h, make_color_rgb(16, 22, 32), make_color_rgb(44, 60, 84), 14);
    
    // Corner brackets
    draw_set_color(make_color_rgb(0, 229, 255));
    draw_line_width(con_x, con_y + 30, con_x, con_y, 3);
    draw_line_width(con_x, con_y, con_x + 30, con_y, 3);
    draw_line_width(con_x + con_w, con_y + 30, con_x + con_w, con_y, 3);
    draw_line_width(con_x + con_w - 30, con_y, con_x + con_w, con_y, 3);
    draw_line_width(con_x, con_y + con_h - 30, con_x, con_y + con_h, 3);
    draw_line_width(con_x, con_y + con_h, con_x + 30, con_y + con_h, 3);
    draw_line_width(con_x + con_w, con_y + con_h - 30, con_x + con_w, con_y + con_h, 3);
    draw_line_width(con_x + con_w - 30, con_y + con_h, con_x + con_w, con_y + con_h, 3);
    
    // Header Bar
    ui_box(con_x + 10, con_y + 10, con_x + con_w - 10, con_y + 70, make_color_rgb(24, 32, 48), make_color_rgb(52, 73, 94), 8);
    
    draw_set_halign(fa_left); draw_set_valign(fa_middle);
    draw_set_color(make_color_rgb(0, 229, 255));
    ui_text_scaled(con_x + 30, con_y + 32, "LOCAL WI-FI MULTIPLAYER // PUBLIC ROOM BROWSER", 1.35);
    draw_set_color(make_color_rgb(140, 180, 215));
    var my_ip_txt = (state.net_local_ip != "") ? ("Your IP: " + state.net_local_ip) : "Your IP: detecting...";
    var n_friends = array_length(state.net_peers);
    draw_text(con_x + 30, con_y + 54, my_ip_txt + "   |   Listening for Wi-Fi beacons" + ((n_friends > 0) ? ("  +  asking " + string(n_friends) + " friend" + ((n_friends == 1) ? "" : "s") + " you've played with") : "") + "   |   Have a room code? Type it in the box below.");
    
    // User Identity & Status Strip
    draw_set_halign(fa_right);
    draw_set_color(c_white);
    draw_text(con_x + con_w - 180, con_y + 32, "CALLSIGN: " + state.net_username);
    state.online_browser_edit_user_hover = ui_draw_button(con_x + con_w - 160, con_y + 18, 130, 28, "[Change]", true, false, mx, my);
    
    // Status message / pulsing green dot
    draw_set_color(make_color_rgb(46, 204, 113));
    draw_circle(con_x + con_w - 250, con_y + 54, 5, false);
    draw_set_color(make_color_rgb(160, 220, 180));
    draw_set_halign(fa_left);
    draw_text(con_x + con_w - 238, con_y + 54, "Listening for rooms...");
    
    // -----------------------------------------------------------------
    // ACTION CONTROLS ROW
    // -----------------------------------------------------------------
    var act_y = con_y + 85;
    var act_h = 56;
    
    // Create Public Room Button
    var create_w = 340;
    var create_x = con_x + 30;
    var c_hov = ui_point_in_rect(mx, my, create_x, act_y, create_w, act_h);
    state.online_browser_create_hover = c_hov;
    
    ui_box(create_x, act_y, create_x + create_w, act_y + act_h, c_hov ? make_color_rgb(46, 204, 113) : make_color_rgb(39, 174, 96), c_hov ? C_AMBER : c_white, 8);
    
    draw_set_halign(fa_center); draw_set_valign(fa_middle);
    draw_set_color(c_hov ? c_black : c_white);
    ui_text_scaled(create_x + create_w * 0.5, act_y + act_h * 0.5, "+ CREATE PUBLIC ROOM", 1.2);
    
    // Refresh Discovery Ping Button
    var ref_w = 250;
    var ref_x = create_x + create_w + 16;
    state.online_browser_refresh_hover = ui_draw_button(ref_x, act_y, ref_w, act_h, "REFRESH ROOMS [R]", true, false, mx, my);
    
    // Direct IP Connect Box (For local subnets / same machine multi-instance testing)
    var dir_w = 560;
    var dir_x = con_x + con_w - 30 - dir_w;
    ui_box(dir_x, act_y, dir_x + dir_w, act_y + act_h, make_color_rgb(20, 28, 42), make_color_rgb(52, 73, 94), 8);
    
    draw_set_halign(fa_left); draw_set_valign(fa_middle);
    draw_set_color(make_color_rgb(140, 180, 220));
    draw_text(dir_x + 14, act_y + act_h * 0.5, "Code / IP:");
    
    // IP input textbox
    var ip_bx = dir_x + 95;
    var ip_bw = 250;
    var ip_bh = 38;
    var ip_by = act_y + (act_h - ip_bh) * 0.5;
    
    var is_editing_ip = state.net_direct_ip_editing;
    state.online_browser_ip_hover = ui_point_in_rect(mx, my, ip_bx, ip_by, ip_bw, ip_bh);
    if (state.online_browser_ip_hover && !is_editing_ip) state.hover_tooltip = "Type the 4-letter room code or the IP shown in the host's lobby";
    ui_box(ip_bx, ip_by, ip_bx + ip_bw, ip_by + ip_bh, is_editing_ip ? make_color_rgb(32, 45, 68) : make_color_rgb(14, 18, 28), is_editing_ip ? C_AMBER : make_color_rgb(60, 85, 120), 6);
    
    var disp_ip = state.net_direct_ip_input;
    if (is_editing_ip && ((state.name_cursor_timer div 25) % 2 == 0)) disp_ip += "|";
    draw_set_color(c_white);
    if (disp_ip == "" && !is_editing_ip) { draw_set_color(make_color_rgb(90, 110, 140)); disp_ip = "e.g. BTXV or 10.48.130.25"; }
    draw_text(ip_bx + 10, ip_by + ip_bh * 0.5, disp_ip);
    
    // Direct Connect Button
    var conn_w = 170;
    var conn_x = ip_bx + ip_bw + 12;
    state.online_browser_direct_hover = ui_draw_button(conn_x, ip_by, conn_w, ip_bh, "JOIN >>", true, false, mx, my);
    
    // -----------------------------------------------------------------
    // DISCOVERED ROOMS LIST / RADAR SECTION
    // -----------------------------------------------------------------
    var list_y = act_y + act_h + 18;
    var list_h = 740;
    var list_w = con_w - 60;
    var list_x = con_x + 30;
    
    ui_box(list_x, list_y, list_x + list_w, list_y + list_h, make_color_rgb(20, 26, 38), make_color_rgb(45, 60, 85), 10);
    
    var num_rooms = array_length(state.net_discovered_rooms);
    state.online_browser_room_hover = -1;
    
    if (num_rooms == 0) {
        // Sci-Fi Radar Animation
        var rad_cx = list_x + list_w * 0.5;
        var rad_cy = list_y + 300;
        var rad_r = 130;
        
        draw_set_color(make_color_rgb(24, 34, 50));
        draw_circle(rad_cx, rad_cy, rad_r, false);
        draw_set_color(make_color_rgb(0, 180, 216));
        draw_circle(rad_cx, rad_cy, rad_r, true);
        draw_circle(rad_cx, rad_cy, rad_r * 0.66, true);
        draw_circle(rad_cx, rad_cy, rad_r * 0.33, true);
        draw_line(rad_cx - rad_r, rad_cy, rad_cx + rad_r, rad_cy);
        draw_line(rad_cx, rad_cy - rad_r, rad_cx, rad_cy + rad_r);
        
        // Rotating sweep line
        var sweep_ang = (current_time * 0.12) % 360;
        var sw_x = rad_cx + lengthdir_x(rad_r, sweep_ang);
        var sw_y = rad_cy + lengthdir_y(rad_r, sweep_ang);
        draw_set_color(make_color_rgb(0, 229, 255));
        draw_line_width(rad_cx, rad_cy, sw_x, sw_y, 2);
        
        draw_set_halign(fa_center); draw_set_valign(fa_middle);
        draw_set_color(c_white);
        ui_text_scaled(rad_cx, rad_cy + rad_r + 45, "SCANNING LOCAL WI-FI SUBNET FOR DEFENSE ROOMS...", 1.25);
        draw_set_color(make_color_rgb(140, 170, 205));
        draw_text(rad_cx, rad_cy + rad_r + 85, "No rooms detected yet on your local network.\nClick '+ CREATE PUBLIC ROOM' to host your own, or ask another player on the same Wi-Fi to create a room.");
        draw_set_color(make_color_rgb(110, 135, 165));
        draw_text(rad_cx, rad_cy + rad_r + 160, "School and work Wi-Fi blocks the beacons rooms send out. Ask the host for the 4-letter ROOM CODE in their lobby and type it in the Code / IP box above.\nAfter you've played together once, their rooms show up here automatically.  Everyone needs V2.3, and allow the game through Windows Firewall on Private AND Public networks.");
    } else {
        // Table Header
        var th_y = list_y + 12;
        draw_set_color(make_color_rgb(26, 36, 52));
        draw_rectangle(list_x + 12, th_y, list_x + list_w - 12, th_y + 36, false);
        draw_set_halign(fa_left); draw_set_valign(fa_middle);
        draw_set_color(make_color_rgb(100, 181, 246));
        draw_text(list_x + 30, th_y + 18, "ROOM NAME");
        draw_text(list_x + 480, th_y + 18, "HOST CALLSIGN");
        draw_text(list_x + 850, th_y + 18, "PLAYERS CONNECTED");
        draw_text(list_x + 1150, th_y + 18, "IP ADDRESS / PORT");
        draw_set_halign(fa_center);
        draw_text(list_x + list_w - 130, th_y + 18, "ACTION");
        
        // List each room
        var r_row_h = 68;
        var r_start_y = th_y + 46;
        for (var r = 0; r < min(8, num_rooms); r++) {
            var rm = state.net_discovered_rooms[r];
            var ry = r_start_y + r * (r_row_h + 10);
            
            ui_box(list_x + 12, ry, list_x + list_w - 12, ry + r_row_h, make_color_rgb(24, 32, 48), make_color_rgb(45, 65, 95), 8);
            
            draw_set_halign(fa_left); draw_set_valign(fa_middle);
            draw_set_color(C_AMBER);
            ui_text_scaled(list_x + 30, ry + r_row_h * 0.5, rm.room_name, 1.15);
            
            draw_set_color(c_white);
            draw_text(list_x + 480, ry + r_row_h * 0.5, rm.host_name);
            
            // Player capacity indicator with dots
            var p_str = string(rm.players) + " / " + string(rm.max_players) + " Operatives";
            draw_set_color(make_color_rgb(0, 229, 255));
            draw_text(list_x + 850, ry + r_row_h * 0.5, p_str);
            
            draw_set_color(make_color_rgb(160, 185, 215));
            draw_text(list_x + 1150, ry + r_row_h * 0.5, rm.ip + ":" + string(rm.port));
            
            // Join Room Button
            var j_btn_w = 180;
            var j_btn_h = 44;
            var j_btn_x = list_x + list_w - 24 - j_btn_w;
            var j_btn_y = ry + (r_row_h - j_btn_h) * 0.5;
            var is_full = (rm.players >= rm.max_players);
            
            var j_hov = ui_draw_button(j_btn_x, j_btn_y, j_btn_w, j_btn_h, is_full ? "ROOM FULL" : "JOIN ROOM >>", !is_full, false, mx, my);
            if (j_hov && !is_full) {
                state.online_browser_room_hover = r;
            }
        }
    }
    
    // Bottom Controls Bar
    var bottom_y = con_y + con_h - 75;
    state.online_browser_back_hover = ui_draw_button(con_x + 30, bottom_y, 240, 52, "< BACK TO TITLE", true, false, mx, my);
    
    if (state.net_error_timer > 0 && state.net_error_message != "") {
        draw_set_halign(fa_left); draw_set_valign(fa_middle);
        draw_set_color(make_color_rgb(231, 76, 60));
        draw_text(con_x + 300, bottom_y + 26, "ERROR: " + state.net_error_message);
    }
}

/// @desc Draws 4-slot Room Lobby Screen for Local Wi-Fi Multiplayer
function ui_draw_online_lobby_screen(state, mx, my) {
    ui_draw_screen_starfield(state);
    
    var con_x = 70;
    var con_y = 35;
    var con_w = 1780;
    var con_h = 1010;
    
    // Console Housing
    ui_box(con_x, con_y, con_x + con_w, con_y + con_h, make_color_rgb(16, 22, 32), make_color_rgb(44, 60, 84), 14);
    
    // Corner brackets
    draw_set_color(make_color_rgb(0, 229, 255));
    draw_line_width(con_x, con_y + 30, con_x, con_y, 3);
    draw_line_width(con_x, con_y, con_x + 30, con_y, 3);
    draw_line_width(con_x + con_w, con_y + 30, con_x + con_w, con_y, 3);
    draw_line_width(con_x + con_w - 30, con_y, con_x + con_w, con_y, 3);
    draw_line_width(con_x, con_y + con_h - 30, con_x, con_y + con_h, 3);
    draw_line_width(con_x, con_y + con_h, con_x + 30, con_y + con_h, 3);
    draw_line_width(con_x + con_w, con_y + con_h - 30, con_x + con_w, con_y + con_h, 3);
    draw_line_width(con_x + con_w - 30, con_y + con_h, con_x + con_w, con_y + con_h, 3);
    
    // Header Bar
    ui_box(con_x + 10, con_y + 10, con_x + con_w - 10, con_y + 70, make_color_rgb(24, 32, 48), make_color_rgb(52, 73, 94), 8);
    
    var num_joined = array_length(state.net_lobby_players);
    draw_set_halign(fa_left); draw_set_valign(fa_middle);
    draw_set_color(C_AMBER);
    ui_text_scaled(con_x + 30, con_y + 32, "TACTICAL DEFENSE OUTPOST // WI-FI MISSION LOBBY", 1.35);
    
    draw_set_color(make_color_rgb(140, 180, 215));
    var role_label = state.is_host ? "You are the host - launch when your squad is ready" : "Joined - waiting for the host to launch";
    var my_code = network_room_code(state.net_local_ip);
    var ip_hint = state.is_host ? ((state.net_local_ip != "") ? ("ROOM CODE: " + my_code + "   (IP " + state.net_local_ip + ")") : "Finding your IP... (or run 'ipconfig' in Command Prompt: IPv4 Address)") : ("Host: " + state.net_host_ip + ((network_room_code(state.net_host_ip) != "") ? ("   (room code " + network_room_code(state.net_host_ip) + ")") : ""));
    if (state.is_host && array_length(state.net_local_ips) > 1) ip_hint += "  (also " + state.net_local_ips[1] + ")";
    var hint_txt = role_label + "   |   " + ip_hint;
    draw_text(con_x + 30, con_y + 54, hint_txt);
    state.online_lobby_copy_hover = false;
    if (state.is_host && state.net_local_ip != "") {
        state.online_lobby_copy_hover = ui_draw_button(con_x + 30 + string_width(hint_txt) + 16, con_y + 42, 120, 26, "COPY", true, false, mx, my);
        if (state.online_lobby_copy_hover) state.hover_tooltip = "Copy the room code and IP to send to your friends";
        draw_set_halign(fa_left); draw_set_valign(fa_middle);
    }
    if (state.net_status_message != "") {
        draw_set_halign(fa_right);
        draw_set_color(C_FAINT);
        draw_text(con_x + con_w - 30, con_y + 96, state.net_status_message);
        draw_set_halign(fa_left);
    }
    
    draw_set_halign(fa_right);
    draw_set_color(make_color_rgb(0, 229, 255));
    ui_text_scaled(con_x + con_w - 30, con_y + 40, string(num_joined) + " / 4 OPERATIVES CONNECTED", 1.25);
    
    // -----------------------------------------------------------------
    // 4 OPERATIVE SLOTS (Large columns side-by-side)
    // -----------------------------------------------------------------
    var p_colors = [
        make_color_rgb(229, 57, 53),   // P1 Red
        make_color_rgb(30, 136, 229),  // P2 Blue
        make_color_rgb(253, 216, 53),  // P3 Yellow
        make_color_rgb(67, 160, 71)    // P4 Green
    ];
    
    var char_classes = game_get_character_classes();
    var num_classes = array_length(char_classes);
    
    var slot_y = con_y + 85;
    var slot_h = 750;
    var s_spacing = 18;
    var total_w = con_w - 60;
    var slot_w = (total_w - s_spacing * 3) / 4;
    
    state.online_lobby_prev_hover = false;
    state.online_lobby_next_hover = false;
    
    for (var s = 0; s < 4; s++) {
        var sx = con_x + 30 + s * (slot_w + s_spacing);
        var p_col = p_colors[s];
        var is_occupied = (s < num_joined);
        var pl = is_occupied ? state.net_lobby_players[s] : undefined;
        var is_me = (s == state.net_my_player_idx);
        
        // Slot Box
        ui_box(sx, slot_y, sx + slot_w, slot_y + slot_h, is_occupied ? make_color_rgb(20, 26, 38) : make_color_rgb(14, 18, 26), is_occupied ? p_col : make_color_rgb(45, 60, 80), 10);
        if (is_occupied) {
            draw_roundrect_ext(sx + 1, slot_y + 1, sx + slot_w - 1, slot_y + slot_h - 1, 10, 10, true);
        }
        
        // Header Strip
        draw_set_color(is_occupied ? p_col : make_color_rgb(28, 38, 52));
        draw_roundrect_ext(sx + 4, slot_y + 4, sx + slot_w - 4, slot_y + 42, 6, 6, false);
        
        draw_set_halign(fa_left); draw_set_valign(fa_middle);
        draw_set_color(is_occupied ? c_black : make_color_rgb(140, 160, 180));
        ui_text_scaled(sx + 16, slot_y + 23, "OPERATIVE 0" + string(s + 1), 1.1);
        
        draw_set_halign(fa_right);
        if (s == 0) {
            draw_set_color(is_occupied ? c_black : make_color_rgb(140, 160, 180));
            draw_text(sx + slot_w - 16, slot_y + 23, "[HOST COMMANDER]");
        } else if (is_me) {
            draw_set_color(c_black);
            draw_text(sx + slot_w - 16, slot_y + 23, "[YOU]");
        }
        
        if (is_occupied) {
            // Player Name / Callsign Plate
            var nb_y = slot_y + 54;
            ui_box(sx + 16, nb_y, sx + slot_w - 16, nb_y + 48, make_color_rgb(14, 18, 28), is_me ? C_AMBER : make_color_rgb(60, 85, 120), 6);
            
            draw_set_halign(fa_center); draw_set_valign(fa_middle);
            draw_set_color(c_white);
            ui_text_scaled(sx + slot_w * 0.5, nb_y + 24, pl.name, 1.25);
            
            // Match Class
            var c_idx = 0;
            for (var ci = 0; ci < num_classes; ci++) {
                if (char_classes[ci].id == pl.character_id) { c_idx = ci; break; }
            }
            var p_class = char_classes[c_idx];
            
            // Class Cycler / Display
            var cyc_y = nb_y + 60;
            var cyc_h = 52;
            
            if (is_me) {
                // Local player can cycle their class!
                var arr_w = 42;
                var px = sx + 16;
                var nx = sx + slot_w - 16 - arr_w;
                var cx_box = px + arr_w + 6;
                var cw_box = nx - cx_box - 6;
                
                var prev_h = ui_draw_button(px, cyc_y, arr_w, cyc_h, "<", true, false, mx, my);
                var next_h = ui_draw_button(nx, cyc_y, arr_w, cyc_h, ">", true, false, mx, my);
                if (prev_h) state.online_lobby_prev_hover = true;
                if (next_h) state.online_lobby_next_hover = true;
                
                ui_box(cx_box, cyc_y, cx_box + cw_box, cyc_y + cyc_h, make_color_rgb(26, 36, 52), C_AMBER, 6);
                
                draw_set_halign(fa_center); draw_set_valign(fa_middle);
                draw_set_color(C_AMBER);
                ui_text_scaled(cx_box + cw_box * 0.5, cyc_y + 18, p_class.name, 1.15);
                draw_set_color(make_color_rgb(100, 181, 246));
                draw_text(cx_box + cw_box * 0.5, cyc_y + 38, "// " + p_class.role + " //");
            } else {
                // Other connected players: read-only class plate
                ui_box(sx + 16, cyc_y, sx + slot_w - 16, cyc_y + cyc_h, make_color_rgb(24, 32, 46), make_color_rgb(52, 73, 94), 6);
                
                draw_set_halign(fa_center); draw_set_valign(fa_middle);
                draw_set_color(c_white);
                ui_text_scaled(sx + slot_w * 0.5, cyc_y + 18, p_class.name, 1.15);
                draw_set_color(make_color_rgb(140, 180, 215));
                draw_text(sx + slot_w * 0.5, cyc_y + 38, "// " + p_class.role + " //");
            }
            
            // Class Emblem Box
            var em_y = cyc_y + cyc_h + 14;
            var em_h = 145;
            ui_box(sx + 16, em_y, sx + slot_w - 16, em_y + em_h, make_color_rgb(14, 18, 28), make_color_rgb(40, 56, 80), 8);
            ui_draw_class_emblem(sx + slot_w * 0.5, em_y + em_h * 0.5, p_class.id, p_col, true);
            
            // Tactical Perks Box
            var pk_y = em_y + em_h + 14;
            var pk_h = 240;
            var pk_w = slot_w - 32;
            var pk_x = sx + 16;
            
            ui_box(pk_x, pk_y, pk_x + pk_w, pk_y + pk_h, make_color_rgb(16, 22, 34), make_color_rgb(45, 62, 88), 8);
            
            draw_set_halign(fa_left); draw_set_valign(fa_top);
            draw_set_color(make_color_rgb(0, 229, 255));
            draw_text(pk_x + 14, pk_y + 12, "[TACTICAL SPECIALTY]");
            
            draw_set_color(C_AMBER);
            draw_text(pk_x + 14, pk_y + 38, p_class.perk_tag);
            
            draw_set_color(c_white);
            ui_text_ext(pk_x + 14, pk_y + 68, p_class.desc, 20, pk_w - 28);
            
            // Connected Status Badge
            var stat_y = slot_y + slot_h - 75;
            ui_box(sx + 16, stat_y, sx + slot_w - 16, stat_y + 54, make_color_rgb(26, 44, 34), make_color_rgb(46, 204, 113), 8);
            
            draw_set_halign(fa_center); draw_set_valign(fa_middle);
            draw_set_color(make_color_rgb(46, 204, 113));
            draw_circle(sx + 40, stat_y + 27, 6, false);
            draw_set_color(c_white);
            draw_text(sx + slot_w * 0.5 + 10, stat_y + 27, "READY FOR MISSION");
        } else {
            // Empty Waiting Slot
            draw_set_halign(fa_center); draw_set_valign(fa_middle);
            
            var wait_cy = slot_y + slot_h * 0.5;
            draw_set_color(make_color_rgb(40, 52, 70));
            draw_circle(sx + slot_w * 0.5, wait_cy - 40, 48, true);
            
            draw_set_color(make_color_rgb(80, 105, 140));
            ui_text_scaled(sx + slot_w * 0.5, wait_cy - 40, "?", 2.2);
            
            draw_set_color(make_color_rgb(120, 150, 185));
            ui_text_scaled(sx + slot_w * 0.5, wait_cy + 40, "WAITING FOR ALLY...", 1.15);
            
            draw_set_color(make_color_rgb(80, 100, 130));
            draw_text(sx + slot_w * 0.5, wait_cy + 75, "Open slot for player on\nsame Wi-Fi network.");
        }
    }
    
    // -----------------------------------------------------------------
    // BOTTOM MISSION LAUNCH CONTROLS
    // -----------------------------------------------------------------
    var bottom_y = con_y + con_h - 75;
    
    // Leave Room Button
    state.online_lobby_leave_hover = ui_draw_button(con_x + 30, bottom_y, 220, 54, "< LEAVE ROOM", true, false, mx, my);
    
    // Launch Mission Requirement: Host can start ONCE 1 other player has joined (2-4 players)
    var can_start = state.is_host && (num_joined >= 2);
    var start_w = 680;
    var start_x = con_x + con_w - 30 - start_w;
    var start_h = 56;
    
    var s_btn_hov = ui_point_in_rect(mx, my, start_x, bottom_y, start_w, start_h);
    state.online_lobby_start_hover = can_start && s_btn_hov;
    
    if (state.is_host) {
        if (num_joined < 2) {
            // Disabled: waiting for at least 1 other player
            ui_box(start_x, bottom_y, start_x + start_w, bottom_y + start_h, make_color_rgb(40, 45, 55), make_color_rgb(80, 85, 95), 10);
            
            draw_set_halign(fa_center); draw_set_valign(fa_middle);
            draw_set_color(make_color_rgb(170, 175, 185));
            ui_text_scaled(start_x + start_w * 0.5, bottom_y + start_h * 0.5, "WAITING FOR OPERATIVES (Need 2-4 Players to Launch)", 1.1);
        } else {
            // Active: Host can launch!
            ui_box(start_x, bottom_y, start_x + start_w, bottom_y + start_h, s_btn_hov ? make_color_rgb(46, 204, 113) : make_color_rgb(39, 174, 96), s_btn_hov ? C_AMBER : c_white, 10);
            draw_roundrect_ext(start_x + 1, bottom_y + 1, start_x + start_w - 1, bottom_y + start_h - 1, 10, 10, true);
            
            draw_set_halign(fa_center); draw_set_valign(fa_middle);
            draw_set_color(s_btn_hov ? c_black : c_white);
            ui_text_scaled(start_x + start_w * 0.5, bottom_y + start_h * 0.5, "LAUNCH MISSION  -  " + string(num_joined) + " OPERATIVES   [ENTER]", 1.15);
        }
    } else {
        // Non-host Client view
        ui_box(start_x, bottom_y, start_x + start_w, bottom_y + start_h, make_color_rgb(26, 38, 56), make_color_rgb(0, 180, 216), 10);
        
        draw_set_halign(fa_center); draw_set_valign(fa_middle);
        draw_set_color(c_white);
        var client_msg = (num_joined < 2) ? "WAITING FOR ANOTHER ALLY TO JOIN (1/4)..." : "WAITING FOR HOST TO LAUNCH MISSION (" + string(num_joined) + "/4 Ready)...";
        ui_text_scaled(start_x + start_w * 0.5, bottom_y + start_h * 0.5, client_msg, 1.15);
    }
}




