static bool burst_invulnerable(const Fighter& fighter) {
    return fighter.burst_time > 0 && fighter.age < BURST_STARTUP;
}

bool Simulation::seals_burst(int character, int move) const {
    if(move < 0) return false;
    const auto& m = moves[character][move];
    return is_super(m) || m.v[Category] == Throw || m.v[ActionType] == GrapplerGrab
        || (m.v[ActionType] == 4 && m.v[GrabFrames] > 0)
        || (character_extensions[character].v[CPolicy] == 1
            && extensions[character][move].v[XContactKind] != StrikeContact);
}

bool Simulation::burst_locked() const {
    if(world.super_time || world.pair.kind || world.wall_break_time) return true;
    for(const auto& f : world.players) {
        if(f.reaction == WallSplat || f.reaction == Captured || f.reaction == Reeled
            || f.grab_time || f.pair_recovery || f.line_pull_hold || f.burst_contact_lock
            || (f.move >= 0 && (f.variant == 2 || seals_burst(f.character, f.move)))) return true;
    }
    // Utility supers can still be attacking after their caster recovers.
    for(const auto& q : world.projectiles)
        if(q.life && is_super(moves[q.character][q.move])) return true;
    return false;
}

int Simulation::burst_request(const Fighter& f) const {
    if(f.burst_charge < BURST_MAX || f.burst_time || f.health <= 0) return NoBurst;
    if(f.reaction == AirReel || f.reaction == Crumpled || (f.reaction == Free && f.stun > 0))
        return BlueBurst;
    if(f.reaction == Free && f.move < 0 && !f.prejump_time && !f.landing_time && !f.dash)
        return GoldBurst;
    return NoBurst;
}

void Simulation::clear_for_burst(Fighter& f) {
    const int air_action = f.air_action, air_dash_used = f.air_dash_used, air_jump_used = f.air_jump_used;
    clear_pair_motion(f);
    f.reaction = Free;
    f.reversal_ready = 0;
    f.air_action = air_action;
    f.air_dash_used = air_dash_used;
    f.air_jump_used = air_jump_used;
}

void Simulation::start_bursts(const int requests[2]) {
    if((!requests[0] && !requests[1]) || burst_locked()) return;
    for(int p = 0; p < 2; ++p) {
        if(!requests[p]) continue;
        auto& f = world.players[p];
        clear_for_burst(f);
        f.burst_charge = 0;
        f.burst_kind = requests[p];
        f.burst_time = BURST_DURATION;
        for(auto& input : f.history) input.consumed = INPUT_MASK;
        if(requests[p] == BlueBurst) {
            auto& attacker = world.players[1-p];
            attacker.combo = attacker.combo_display = attacker.combo_age = attacker.combo_time = 0;
        }
        emit_cue(BurstCue, p, -1, f.x, f.y+8000, requests[p]);
    }
}

void Simulation::burst_pulse(int p) {
    auto& f = world.players[p];
    auto& target = world.players[1-p];
    if(burst_locked() || burst_invulnerable(target) || target.reaction == Downed || target.reaction == Waking) return;
    const int dx = (target.x - f.x) / 100, dy = (target.y - f.y) / 100;
    if(abs(dx) > 210 || abs(dy) > 210 || dx*dx + dy*dy > 210*210) return;
    const int side = target.x == f.x ? f.facing : target.x > f.x ? 1 : -1;
    const int away = side > 0 ? Right : Left;
    const bool holding_back = (target.raw & (Left|Right)) == away;
    const bool blocking = target.reaction == Free && target.move < 0 && !target.burst_time
        && !target.stance && !target.landing_time && !target.prejump_time
        && (!target.stun || target.guarding)
        && (holding_back || (rules.block_carryover && target.guarding && !target.guard_break));
    if(!blocking) clear_owned_status(1-p);
    clear_for_burst(target);
    target.stun = blocking ? BURST_BLOCKSTUN : 28;
    target.guarding = blocking;
    target.block_reaction = blocking ? StableBlock : NoBlock;
    target.burst_push = side * (blocking ? 500 : 21000);
    if(blocking) {
        f.burst_air_blocked = f.y > 0;
        if(f.burst_air_blocked) {
            // Hold this clock through descent. Touchdown consumes the extra tick.
            f.burst_time = BURST_AIR_LANDING + 1;
        } else {
            f.burst_time = BURST_BLOCK_RECOVERY + 1;
            target.block_advantage = BURST_BLOCKSTUN - BURST_BLOCK_RECOVERY;
        }
    } else {
        target.stance = 0;
        if(f.burst_kind == GoldBurst) f.momentum = MOMENTUM_MAX;
    }
    world.hitstop = max(world.hitstop, blocking ? 5 : 8);
    emit_cue(blocking ? BlockCue : HitCue, p, -1, target.x, target.y+8000, 3, CueChest);
}

void Simulation::tick_burst_push(int player) {
    auto& target = world.players[player];
    if(!target.burst_push) return;
    auto& source = world.players[1-player];
    const int step = clamp(target.burst_push, -3500, 3500);
    // At the wall the unused displacement pushes the burster back. No wall damage.
    place_pair(1-player, source.x, target.x + step, source.y, target.y);
    target.burst_push -= step;
}
