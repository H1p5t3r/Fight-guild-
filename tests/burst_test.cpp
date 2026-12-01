#include "../core/fight.h"
#include <cstdio>
#include <cstdlib>
#include <initializer_list>

using namespace fight;
static Simulation sim;
static int checks;
static constexpr int chord = D | P;

static void check(bool value, const char* message) {
    if(!value) {
        std::fprintf(stderr, "Burst: %s (frame %d, characters %d/%d, moves %d/%d)\n",
                     message, sim.world.frame, sim.world.players[0].character, sim.world.players[1].character,
                     sim.world.players[0].move, sim.world.players[1].move);
        std::exit(1);
    }
    ++checks;
}

static void reset(int character=4) {
    sim.reset(character, character, 0, 0);
    sim.world.players[0].x = 44000;
    sim.world.players[1].x = 54000;
}

static void tick(int owner, int input=0, int opponent=0) {
    if(owner == 0) sim.step(input, opponent);
    else sim.step(opponent, input);
}

static void gold(int owner, bool block, bool miss) {
    reset();
    auto& source = sim.world.players[owner];
    auto& target = sim.world.players[1-owner];
    const int away = owner == 0 ? Right : Left;
    if(miss) target.x = owner == 0 ? 91000 : 9000;
    source.momentum = 1250;
    tick(owner, chord, block ? away : 0);
    check(source.burst_kind == GoldBurst && source.burst_charge == 0, "neutral spends one full gauge");
    check(sim.cue_count == 1 && sim.cues[0].v[1] == BurstCue && sim.cues[0].v[9] == GoldBurst,
          "activation emits the Gold cue once");
    const State saved = sim.world;
    unsigned hash = 0;
    for(int replay=0; replay<2; ++replay) {
        sim.world = saved;
        for(int i=1; i<BURST_STARTUP; ++i) {
            check(source.momentum == 1250 && !target.stun, "no early reward or contact");
            tick(owner, chord, block ? away : 0);
        }
        check(source.momentum == (miss || block ? 1250 : MOMENTUM_MAX), "only clean Gold fills Momentum");
        check(target.health == 1000 && source.health == 1000, "pulse deals zero damage");
        check((target.stun > 0) == !miss && bool(target.guarding) == block, "block, hit and whiff resolve distinctly");
        if(!miss) check(sim.cue_count && sim.cues[0].v[1] == (block ? BlockCue : HitCue), "contact cue matches the result");
        for(int i=0; i<60; ++i) tick(owner, chord);
        check(source.burst_kind == NoBurst && source.burst_charge > 0 && source.burst_charge < 60, "one spend per held chord");
        if(!miss && !block)
            check(std::abs(target.x-source.x) >= 30000, "clean contact creates space on both sides");
        if(replay) check(sim.checksum() == hash, "rollback reproduces the pulse, push, recharge and reward");
        hash = sim.checksum();
    }
}

static void defensive(int owner, bool guard, bool airborne) {
    reset();
    auto& source = sim.world.players[owner];
    auto& attacker = sim.world.players[1-owner];
    source.stun = 12;
    source.guarding = guard;
    if(airborne) {
        source.reaction = AirReel;
        source.y = 4500;
        source.air_dash_used = source.air_jump_used = 1;
    }
    attacker.combo = attacker.combo_display = 4;
    sim.world.hitstop = 3;
    tick(owner, D|Hs);
    check(source.burst_kind == BlueBurst && !source.stun && !source.guarding && source.reaction == Free,
          "Blue escapes hitstun, air reel and blockstun during ordinary hitstop");
    check(source.burst_time == BURST_DURATION && attacker.combo_display == 0, "startup freezes and combo clears");
    if(airborne) check(source.air_dash_used && source.air_jump_used, "airborne Burst preserves spent air actions");
    for(int i=0; i<BURST_STARTUP+2; ++i) tick(owner);
    check(attacker.stun > 0 && source.momentum == 0, "defensive pulse pushes without a Gold reward");
}

static void reject(const char* message) {
    check(sim.get(-1,31) == 1, message);
    sim.world.hitstop = 2;
    sim.step(chord, chord);
    for(const auto& f : sim.world.players)
        check(f.burst_charge == BURST_MAX && !f.burst_time, message);
}

static void lockouts() {
    for(int owner : {0,1}) {
        for(int c=0; c<CHARACTER_COUNT; ++c) {
            for(int move : {BACK_THROW, FORWARD_THROW, AIR_BACK_THROW, AIR_FORWARD_THROW, SUPER_SLOTS[c][0], SUPER_SLOTS[c][1]}) {
                reset(c);
                if(!sim.moves[c][move].v[Enabled]) continue;
                sim.world.players[owner].move = move;
                reject("ground throw, air throw or either super locks both players");
            }
        }
        reset(3); sim.world.players[owner].move = STANCE_THROW; reject("Tapper's command grab locks both players");
        reset(5); sim.world.players[owner].move = VAULT_CASHOUT; reject("Fillet's Wound Capture locks both players");
        reset(); sim.world.players[owner].move = 1; sim.world.players[owner].variant = 2; reject("legacy throw variant");
        reset(); sim.world.players[owner].grab_time = 4; reject("legacy ongoing grab");
        reset(); sim.world.players[owner].reaction = WallSplat; reject("wall stick");
        reset(); sim.world.players[owner].burst_contact_lock = 1; reject("super or grab contact recovery");
        reset(); sim.world.players[owner].reaction = Reeled; reject("reeled victim");
    }
    for(int kind : {NormalCapture, CommandCapture, WoundCapture, LegacyCapture, GrapplerCapture, AntiAirCapture, SuperCapture}) {
        reset(); sim.world.pair.kind = kind; reject("synchronized grab or super");
    }
    reset(); sim.world.super_time = 3; reject("super flash");
    reset(2);
    auto& effect = sim.world.projectiles[0];
    effect.character = 2; effect.move = SUPER_SLOTS[2][1]; effect.life = 10;
    reject("detached super field remains locked after the caster recovers");
    reset(); sim.world.wall_break_time = 1; reject("wall-break travel");
    for(int i=0; i<8; ++i) sim.step(chord,chord);
    for(const auto& f : sim.world.players) check(!f.burst_time && f.move < 0, "holding through lock neither spends nor buffers an attack");
    sim.step(0,0); sim.step(chord,chord);
    check(sim.world.players[0].burst_kind == GoldBurst && sim.world.players[1].burst_kind == GoldBurst, "fresh press after lock works for both");
}

static void gauge_and_priority() {
    reset();
    auto& a = sim.world.players[0]; auto& b = sim.world.players[1];
    a.burst_charge = BURST_MAX-1;
    sim.step(chord,0);
    check(a.burst_kind == NoBurst && a.burst_charge == BURST_MAX && a.move < 0, "partial gauge denies input even one tick before full");
    for(int i=0; i<4; ++i) sim.step(chord,0);
    check(!a.burst_time, "filling under a held chord does not fire");
    reset(); a.burst_charge = 170; b.burst_charge = 2875;
    sim.reset(4,4,0,0,true);
    check(a.burst_charge == 170 && b.burst_charge == 2875, "Scrums preserve individual gauge values");
    sim.world.wall_break_time = sim.rules.wall_break_frames/3 + 1;
    sim.step(0,0);
    check(a.burst_charge == 170 && b.burst_charge == 2875, "wall travel preserves both gauges");
    reset();
    check(a.burst_charge == BURST_MAX && b.burst_charge == BURST_MAX, "new match starts both gauges full");
    sim.step(chord, Left|P|K);
    check(b.move == FORWARD_THROW && a.burst_charge == BURST_MAX && !a.burst_time, "same-tick grab takes priority");
    reset(); a.burst_charge = 0; b.burst_charge = 0;
    sim.preview_begin(0,0);
    for(int i=0; i<32 && b.health==1000; ++i) sim.step(0,0);
    check(b.health < 1000 && b.burst_charge-a.burst_charge == (1000-b.health)*2, "taking damage recharges only the receiver");
    reset(); sim.world.winner = 0; a.burst_charge = 17;
    sim.step(chord,0); check(a.burst_charge == 17 && !a.burst_time, "round end freezes the gauge");
}

static void punish_and_corner() {
    reset();
    auto& a = sim.world.players[0]; auto& b = sim.world.players[1];
    a.momentum = 2200;
    sim.step(Left|D|S|Hs,0);
    check(a.burst_kind == GoldBurst && !a.faultless && a.momentum == 2200,
          "Burst chord takes priority over overlapping Faultless Defense buttons");
    reset();
    a.x = 48000; b.x = 54000;
    sim.preview_begin(1,0);
    b.age = sim.moves[b.character][0].v[Startup]-1;
    sim.step(chord,0);
    check(a.burst_time && a.health==1000 && !b.contact, "startup is invulnerable to an overlapping strike");
    reset();
    a.x = 12000; b.x = 92000;
    sim.step(chord,0);
    for(int i=1;i<BURST_STARTUP;++i) sim.step(0,0);
    a.x = 48000; b.x = 54000;
    sim.preview_begin(1,0);
    b.age = sim.moves[b.character][0].v[Startup]-1;
    sim.step(Left,0);
    check(a.health < 1000 && !a.burst_time && !a.guarding, "whiff recovery can be punished through held guard");
    reset();
    a.x = 86000; b.x = 95000;
    const int wall = sim.world.wall_health[1];
    sim.step(chord,0);
    for(int i=0;i<30;++i) sim.step(0,0);
    check(a.x < 80000 && b.x-a.x >= 29500, "corner transfers excess push to the Burst user");
    check(sim.world.wall_health[1] == wall && !sim.world.wall_break_time, "Burst push cannot damage or break the wall");
}

// Try a fresh normal on each successive tick from the same contact state.
// Restoring the probe keeps buffering or a prior probe's attack from changing the measured frame.
static int first_normal(const State& contact, int player) {
    sim.world = contact;
    for(int frame=1; frame<=150; ++frame) {
        const State idle = sim.world;
        tick(player,P);
        if(sim.world.players[player].move>=0) return frame;
        sim.world = idle;
        sim.step(0,0);
    }
    return -1;
}

static void blocked_timing(int character, int owner, bool blue, int height, bool corner) {
    reset(character);
    auto& source = sim.world.players[owner];
    auto& defender = sim.world.players[1-owner];
    const int direction = owner==0 ? 1 : -1;
    const int back = owner==0 ? Left : Right;
    const int block = Down | (owner==0 ? Right : Left);
    source.x = corner ? (owner==0 ? 88600 : 11400) : 49000;
    defender.x = source.x + direction*6100;
    source.stun = blue ? 12 : 0;
    source.y = height;
    for(int frame=1; frame<=8; ++frame) {
        tick(owner,frame==1 ? chord : 0,block);
        check(source.age==frame && source.burst_kind==(blue ? BlueBurst : GoldBurst), "shared startup clock");
        check(bool(defender.guarding)==(frame==8), "one first contact on action frame 8");
    }
    check(defender.stun==6 && sim.world.hitstop==5, "six frames of blockstun and five shared freeze frames");
    const State contact = sim.world;
    const int defense_ready = first_normal(contact,1-owner);
    const int source_ready = first_normal(contact,owner);
    check(defense_ready==12 && source_ready>defense_ready, "defender has the first real action after block");
    sim.world = contact;
    if(height==0) {
        check(!source.burst_air_blocked && source.burst_time==51 && defender.block_advantage==-45, "ground block carries the universal recovery");
        check(source_ready-defense_ready==45, "grounded Burst is exactly minus 45 between first legal attacks");
    } else {
        check(source.burst_air_blocked && source.y>0, "air penalty selected on the contact frame");
        int landing = 0;
        while(source.y>0 && landing<120) {
            tick(owner,back|Faultless|Dash,0);
            ++landing;
            check(!source.faultless && !source.dash && source.move<0 && source.burst_time>0, "descent stays punishable");
        }
        check(source.y==0 && source.burst_time==30 && !source.landing_time, "landing begins 30 full frames of Burst recovery");
        check(source_ready==landing+31, "first fresh attack is the tick after all 30 landing frames");
        const State landed = sim.world;
        for(int i=0;i<30;++i) {
            tick(owner,back|Faultless|Dash,0);
            check(!source.faultless && !source.dash && !source.guarding && source.move<0, "landing penalty forbids guard, dash and cancels");
        }
        check(!source.burst_air_blocked && source.burst_kind==NoBurst, "air penalty clears on the last recovery tick");
        const auto resolved_hash=sim.checksum();
        sim.world=landed;
        for(int i=0;i<30;++i) tick(owner,back|Faultless|Dash,0);
        check(sim.checksum()==resolved_hash, "mid-landing replay restores the same result");
    }
    // Press an actual heavy, after waiting long enough to recognize the bait.
    sim.world=contact;
    if(height) while(source.y>0) tick(owner,back,0);
    else for(int i=1;i<defense_ready+5;++i) tick(owner,back,0);
    while(defender.stun || sim.world.hitstop) tick(owner,back,0);
    tick(owner,back,Hs);
    check(defender.move>=0, "punisher's heavy was accepted");
    for(int i=0;i<35 && source.health==1000;++i) tick(owner,back);
    check(source.health<1000 && defender.event==PunishHit && !source.burst_time && !source.burst_air_blocked,
        "a real heavy punishes Burst through held back and clears its recovery");
}

static void airborne_boundaries() {
    reset(4);
    auto& source=sim.world.players[0];
    auto& target=sim.world.players[1];
    source.y=100;
    tick(0,chord,Down|Right);
    for(int i=1;i<BURST_STARTUP;++i) tick(0,0,Down|Right);
    check(source.y==0 && !source.burst_air_blocked && target.block_advantage==-45,
        "touching down before contact selects the grounded penalty");
    reset(4);
    source.y=target.y=180000;
    tick(0,chord,Right);
    for(int i=1;i<BURST_STARTUP;++i) tick(0,0,Right);
    check(source.burst_air_blocked && target.guarding,"air-to-air block starts descent recovery");
    while(sim.world.hitstop) tick(0);
    for(int i=0;source.y>0 && i<240;++i) {
        check(source.burst_time==31 && source.burst_air_blocked,"high-altitude recovery cannot expire in flight");
        tick(0,Dash|Up);
    }
    check(!source.y && source.burst_time==30 && !source.prejump_time && !source.landing_time,"high fall grants exactly one landing penalty");
    const State saved=sim.world;
    check(first_normal(saved,0)==31,"high air block still allows the first action on landing tick 31");
    reset(3);
    source.stance=1;
    tick(0,chord,Down|Right);
    for(int i=1;i<BURST_STARTUP;++i) tick(0,0,Down|Right);
    check(source.burst_time==51 && target.block_advantage==-45,"Tapper's stance uses the same block timing");
}

int main() {
    sim.defaults();
    for(int owner : {0,1}) {
        gold(owner,false,false); gold(owner,true,false); gold(owner,false,true);
        defensive(owner,false,false); defensive(owner,true,false); defensive(owner,false,true);
    }
    lockouts();
    gauge_and_priority();
    punish_and_corner();
    for(int character=0;character<CHARACTER_COUNT;++character)
        for(int owner : {0,1}) for(bool blue : {false,true})
            for(int height : {0, 5200, 17500}) for(bool corner : {false,true})
                blocked_timing(character,owner,blue,height,corner);
    airborne_boundaries();
    std::printf("Burst: %d checks passed\n",checks);
}
