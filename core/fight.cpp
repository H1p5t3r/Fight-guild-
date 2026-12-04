#include "fight.h"
#include "combat_data.h"

namespace fight {
static_assert(sizeof(int)==4, "The snapshot ABI requires 32-bit int");
Simulation default_simulation{};
State& world=default_simulation.world;
Move (&moves)[CHARACTER_COUNT][MOVE_COUNT]=default_simulation.moves;
Rules& rules=default_simulation.rules;
static int min(int a,int b) { return a<b?a:b; }
static int max(int a,int b) { return a>b?a:b; }
static int clamp(int v,int lo,int hi) { return max(lo,min(v,hi)); }
static int abs(int v) { return v<0?-v:v; }
static int button_bit(int b) { return P<<b; }

static bool burst_chord(int raw) {
    return (raw & D) && (raw & (P|K|S|Hs));
}

#include "feedback.inc"

void Simulation::defaults() {
    rules=Rules{};
    for(int c=0;c<CHARACTER_COUNT;++c) for(int i=0;i<MOVE_COUNT;++i) {
        moves[c][i]=STARTER_MOVES[c][i];
        move_hit[c][i]=STARTER_HITS[c][i];
        extensions[c][i]=STARTER_EXTENSIONS[c][i];
        for(int p=0;p<HURT_PHASES;++p) move_hurt[c][i][p]=STARTER_HURT[c][i][p];
    }
    for(int c=0;c<CHARACTER_COUNT;++c) { mobility[c]=STARTER_MOBILITY[c]; character_extensions[c]=STARTER_CHARACTER_EXTENSIONS[c]; }
}

void Simulation::reset(int c0,int c1,int,int,bool carry_burst,int pitch) {
    const int charge[2]={world.players[0].burst_charge,world.players[1].burst_charge};
    cue_count=0;
    world=State{};
    world.remaining=99*60;
    world.winner=-1;
    world.wall_break_actor=-1;
    world.stage=clamp(pitch,0,PITCH_COUNT-1)*AREAS_PER_PITCH;
    world.wall_break_source=world.stage;
    world.wall_health[0]=world.wall_health[1]=rules.wall_threshold;
    for(int p=0;p<2;++p) {
        Fighter& f=world.players[p];
        f.character=clamp(p?c1:c0,0,CHARACTER_COUNT-1);
        f.simple=0; // Reserved snapshot slot; simplified controls have been retired.
        f.x=ROUND_CENTER_X+(p?ROUND_HALF_SPACING:-ROUND_HALF_SPACING);
        f.facing=p?-1:1;
        f.health=1000;
        if(carry_burst) f.burst_charge=charge[p];
        f.move=f.last_move=-1;
        f.pull_owner=f.grab_owner=-1;
        f.combo_proration=f.combo_scale=f.damage_scale=100; f.input_age=-1;
        clear_combo_physics(f);
        for(auto& h:f.history) { h.frame=-1000; h.direction=5; }
    }
}

bool cancel_allowed(const Move& from,const Move& to,bool same,bool contact) {
    if(!from.v[Enabled]||!to.v[Enabled]||to.v[FollowFrom]>=0||to.v[FollowFrom2]>=0) return false;
    // Universal throws start from neutral, never as an unblockable gatling.
    if(to.v[Category]==Throw) return false;
    if((!contact&&!from.v[WhiffCancel])||(same&&!from.v[SelfCancel])) return false;
    // The universal same-button exception applies to ALL attack categories.
    if(to.v[Category]==Command && from.v[Button]==to.v[Button]) return true;
    if(to.v[Category]==Special||to.v[Category]==Drive) return from.v[SpecialCancel]!=0;
    const bool normal=from.v[Category]==Normal||from.v[Category]==Command;
    if(to.v[Category]==Command) {
        int mask=from.v[CommandRoutes];
        return mask>=0 ? (mask&(1<<to.v[Button]))!=0
            : normal&&(from.v[Button]==1||from.v[Button]==2||from.v[Button]==3);
    }
    int mask=from.v[NormalRoutes];
    if(mask>=0) return (mask&(1<<to.v[Button]))!=0;
    return normal&&((from.v[Button]==0&&(to.v[Button]==0||to.v[Button]==1))
                 ||(from.v[Button]==2&&to.v[Button]==3));
}

static int direction(int raw,int facing) {
    int x=((raw&Right)!=0)-((raw&Left)!=0);
    int y=((raw&Up)!=0)-((raw&Down)!=0);
    return 5+x*facing+y*3; // SOCD: opposite directions neutralize.
}
bool Simulation::faultless_requested(const Fighter& f) const {
    if(burst_chord(f.raw)) return false;
    int horizontal=((f.raw&Right)!=0)-((f.raw&Left)!=0);
    if(horizontal*f.facing!=-1) return false;
    int buttons=f.raw&(P|K|S|Hs);
    // Grounded 4P+K belongs to back throw. FD remains on the macro or other pairs.
    if((f.y==0||moves[f.character][AIR_BACK_THROW].v[Enabled])&&direction(f.raw,f.facing)==4&&buttons==(P|K)&&!(f.raw&Faultless)) return false;
    return (f.raw&Faultless)||(buttons&&(buttons&(buttons-1)));
}
void Simulation::gain_momentum(Fighter& f,int amount) {
    if(f.faultless||amount<=0) return;
    if(f.positive_time>0) amount=amount*rules.positive_gain_percent/100;
    f.momentum=min(MOMENTUM_MAX,f.momentum+amount);
}
// An immediate retreat travels during its five committed ticks. Positive
// workshop pauses keep the original stationary-windup behavior.
int Simulation::air_backdash_lock(const Fighter& f) const {
    return f.dash && f.dash_air && f.dash_backwards && f.dash_kind==StepDash
        && mobility[f.character].v[AirBackdashPauseFrames]==0 ? 5 : 0;
}
void Simulation::update_faultless(Fighter& f) {
    bool request=!world.pair.kind&&faultless_requested(f);
    f.faultless=request&&!f.burst_time&&!f.stance&&mobility[f.character].v[FdEnabled]&&f.momentum>0&&f.move<0&&f.reaction==Free&&!f.landing_time&&!f.pair_recovery&&!f.prejump_time&&!(f.dash&&f.dash_pause)&&f.dash_age>=air_backdash_lock(f)&&!(extended(f)&&f.dash&&!f.dash_air&&f.dash_backwards&&f.dash_age<character_extensions[f.character].v[CBackdashLock])&&(f.stun==0||f.guarding);
    // Reserve the chord even with an empty meter: it falls back to ordinary guard.
    // It cannot become a buffered attack, dash or jump when the shield is released.
    if(request) f.history[world.frame%HISTORY].consumed|=P|K|S|Hs|D|Dash;
}
void Simulation::pay_faultless(Fighter& f) {
    if(f.faultless) f.momentum=max(0,f.momentum-mobility_or(f,f.y>0?FdAirDrain:FdDrain,f.y>0?rules.fd_air_drain:rules.fd_drain));
}
static Sample* sample(Fighter& f,int frame) {
    if(frame<0) return nullptr;
    Sample& h=f.history[frame%HISTORY];
    return h.frame==frame?&h:nullptr;
}
static const Sample* sample(const Fighter& f,int frame) {
    if(frame<0) return nullptr;
    const Sample& h=f.history[frame%HISTORY];
    return h.frame==frame?&h:nullptr;
}

bool Simulation::stance_allowed(const Fighter& f,const Move& m) const {
    return !m.v[StanceRequired]||(m.v[StanceRequired]==1?!f.stance:f.stance!=0);
}
bool Simulation::semi_airborne(const Fighter& f) const {
    if(extended(f)&&f.move>=0){const int* x=extension(f);int tick=f.age+1;if(x[XLowStart]&&tick>=x[XLowStart]&&tick<=x[XLowEnd])return true;}
    if(f.move<0) return false;
    const auto& m=moves[f.character][f.move]; int tick=f.age+1;
    return m.v[SemiAirStart]>0&&tick>=m.v[SemiAirStart]&&tick<=m.v[SemiAirEnd];
}
bool Simulation::guard_point(const Fighter& f,const Move& incoming) const {
    if(f.stance||f.move<0||f.stun||f.reaction!=Free) return false;
    const auto& m=moves[f.character][f.move];
    return m.v[ActionType]==1&&f.age+1>=m.v[Startup]&&f.age<m.v[Startup]-1+m.v[Active]
        &&incoming.v[Category]!=Throw&&incoming.v[HitLevel]!=1;
}
bool Simulation::motion_matches(const Fighter& f,int at,int motion) const {
    if(!motion) return true;
    if(motion==46) {
        // Charge must immediately precede a forward release (up to four ticks
        // of button leniency, and up to three neutral ticks before the release).
        int n=at,release=-1;
        while(n>=0&&at-n<5) {
            const auto* h=sample(f,n);if(!h)return false;
            if(h->direction%3==0)release=n;
            else if(release>=0)break;
            else if(h->direction!=5)return false;
            --n;
        }
        if(release<0)return false;
        n=release-1;int count=0,neutral=0;
        for(;n>=max(0,at-HISTORY+1);--n) {
            const auto* h=sample(f,n);if(!h)break;
            if(h->direction%3==1){if(++count>=30)return true;}
            else if(!count&&h->direction==5&&neutral++<3)continue;
            else break;
        }
        return false;
    }
    int sequence[6]={},count=0;
    for(int v=motion;v&&count<6;v/=10)sequence[count++]=v%10;
    int next=0,last=at;
    const int window=rules.motion_window+(count==6?SUPER_MOTION_BONUS:0);
    for(int n=at;n>=0&&at-n<window;--n) {
        const auto* h=sample(f,n);
        if(!h||last-n>rules.motion_gap)break;
        if(h->direction==sequence[next]) {
            last=n;
            if(++next==count)return true;
        }
    }
    // Allow omitted diagonals, but require all three cardinals. 214 cannot
    // substitute for a half-circle back; 624 can.
    if(motion==63214)return motion_matches(f,at,624);
    return false;
}

static bool dir_matches(int want,int got) {
    if(want==2) return got>=1&&got<=3;
    if(want==6) return got==6||got==3||got==9;
    return want==got;
}
int Simulation::requested(Fighter& f,Sample& h) const {
    const int presses=h.pressed&~h.consumed;
    const bool throw_chord=!f.stance&&(h.held&(P|K|S|Hs|D))==(P|K)
        &&(presses&(P|K))&&!(h.consumed&(P|K))&&!(h.held&Faultless)
        &&(h.direction==4||h.direction==6);
    if(extended(f)&&(presses&D)&&f.y==0&&(motion_matches(f,h.frame,236)||motion_matches(f,h.frame,214))) {
        int cash=motion_matches(f,h.frame,214)?SKIM_CASHOUT:VAULT_CASHOUT;
        if(!has_bleed(f)||!moves[f.character][cash].v[Enabled]) { h.consumed|=h.pressed;return -1; }
    }
    if(throw_chord&&!extended(f)) {
        int slot=f.y>0?(h.direction==4?AIR_BACK_THROW:AIR_FORWARD_THROW):(h.direction==4?BACK_THROW:FORWARD_THROW);
        return moves[f.character][slot].v[Enabled]&&stance_allowed(f,moves[f.character][slot])?slot:-1;
    }
    int best=-1,best_priority=-1;
    for(int i=0;i<MOVE_COUNT;++i) {
        const Move& m=moves[f.character][i];
        if(!m.v[Enabled]||(is_super(m)&&f.momentum<SUPER_COST)||(m.v[Mechanic]==5&&(f.drive_used||f.y>0))||!stance_allowed(f,m)||m.v[ActionType]==1||(m.v[Category]==Throw&&!m.v[Motion])) continue;
        if(i==CLOSE_SLASH||i==GUARD_ATTACK||i==CHARGED_HS||i==CHARGED_D) continue;
        const bool super_confirm=f.move>=0&&f.special_hit&&is_super(m)&&moves[f.character][f.move].v[Category]==Special;
        if(m.v[Air]!=(f.y>0)&&!super_confirm) continue;
        int priority=0;
        if(m.v[FollowFrom]>=0||m.v[FollowFrom2]>=0) {
            if(f.move<0||(f.move!=m.v[FollowFrom]&&f.move!=m.v[FollowFrom2])) continue;
            if(!(presses&button_bit(m.v[Button]))) continue;
            if(m.v[Direction]!=5&&!((m.v[Direction]==2&&dir_matches(2,h.direction))||h.direction==m.v[Direction])) continue;
            if(m.v[FollowHit]&&(!f.contact||f.event==Blocked)) continue;
            priority=1000+(m.v[Direction]==2?10:0);
        } else {
            if(!(presses&button_bit(m.v[Button]))) continue;
            if((i==SWEEP||i==SLASH_SWEEP||m.v[ActionType]==2)&&dir_matches(2,h.direction)) priority=45;
            else if(i==SWEEP||i==SLASH_SWEEP||m.v[ActionType]==2) continue;
            else if(m.v[Motion]) {
                if(!motion_matches(f,h.frame,m.v[Motion])) continue;
                priority=is_super(m)?80:m.v[Motion]==63214?60:m.v[Motion]==623?40:m.v[Motion]==46?35:30;
            } else if(m.v[Category]==Command||(m.v[Category]==Drive&&m.v[Direction]!=5)) {
                if(!dir_matches(m.v[Direction],h.direction)) continue;
                priority=20;
            } else if(m.v[Direction]==2) {
                if(!dir_matches(2,h.direction)) continue;
                priority=10;
            } else priority=1;
            priority=priority*8+m.v[Button];
            if(super_confirm) priority+=1000; // A completed super motion beats a single-button follow-up.
        }
        if(priority>best_priority) { best=i; best_priority=priority; }
    }
    if(extended(f)&&throw_chord&&(best<0||best_priority<240)) {
        int slot=f.y>0?(h.direction==4?AIR_BACK_THROW:AIR_FORWARD_THROW):(h.direction==4?BACK_THROW:FORWARD_THROW);
        return moves[f.character][slot].v[Enabled]?slot:-1;
    }
    if(extended(f)&&best==13&&has_bleed(f)) {h.consumed|=h.pressed;return -1;}
    if(best>=0) {
        const auto& m=moves[f.character][best]; int close=m.v[ProximityMove];
        const auto& other=world.players[1-(&f-world.players)];
        // A second standing S chains c.S into f.S even while still close.
        // Resolve distance at execution (also for buffered input), not at press time.
        const bool close_to_far=best==FAR_SLASH&&f.move==CLOSE_SLASH;
        if(!close_to_far&&close>=0&&close<MOVE_COUNT&&moves[f.character][close].v[Enabled]
           &&moves[f.character][close].v[Air]==m.v[Air]
           &&stance_allowed(f,moves[f.character][close])&&abs(other.x-f.x)<=m.v[ProximityRange]) best=close;
    }
    return best;
}
Move Simulation::effective_move(const Fighter& f) const {
    Move m=moves[f.character][f.move];
    // Charge anticipation stays vulnerable and has no active box before release.
    // The elapsed integer age is also the charge timer, so rollback needs no clock.
    if(m.v[ActionType]==5&&f.guard_button) m.v[Startup]=max(m.v[Startup],f.age+2);
    if(!f.variant) return m;
    m.v[Startup]=m.v[VariantStartup]; m.v[Active]=m.v[VariantActive]; m.v[Recovery]=m.v[VariantRecovery];
    m.v[Category]=f.variant==2?Throw:Drive;
    m.v[Damage]=f.variant==2?m.v[VariantDamage]:0;
    m.v[Hitstun]=m.v[VariantHitstun]; m.v[ThrowRange]=m.v[VariantRange];
    m.v[Knockdown]=m.v[VariantKnockdown];
    m.v[Launch]=m.v[AirLaunch]=0;
    m.v[SpecialCancel]=m.v[JumpCancel]=m.v[WhiffCancel]=m.v[SelfCancel]=0;
    m.v[NormalRoutes]=m.v[CommandRoutes]=0;
    m.v[ProjectileKind]=m.v[HitAngle]=m.v[PullFrames]=m.v[TravelSpeed]=m.v[GuardBreak]=0;
    m.v[Direction]=5; // A cash-out never inherits back-throw side switching.
    return m;
}
void Simulation::clear_owned_status(int owner) {
    auto& target=world.players[1-owner];
    target.tether_source=target.tether_used=target.tether_time=0;
    target.line_pull_time=target.line_pull_gap=target.line_pull_side=target.line_pull_hold=0;
    target.bleed_source=target.bleed_time=target.bleed_clock=target.grey_life=0;
}
void Simulation::tick_statuses() {
    for(int p=0;p<2;++p) {
        auto& target=world.players[p];
        if(target.tether_source&&target.tether_time>0) {
            const auto& owner=world.players[1-p];
            const auto& source=moves[owner.character][target.tether_source-1];
            if(--target.tether_time<=0||abs(target.x-owner.x)>source.v[TetherRange]
               ||abs(target.y-owner.y)>source.v[TetherRange])
                target.tether_source=target.tether_used=target.tether_time=0;
        }
        const auto& pulling_owner=world.players[1-p];
        if(target.line_pull_time&&(pulling_owner.reaction!=Free||(pulling_owner.stun&&!pulling_owner.guarding)
           ||(target.reaction!=Free&&target.reaction!=AirReel)||world.pair.kind))
            target.line_pull_time=target.line_pull_gap=target.line_pull_side=target.line_pull_hold=0;
        if(!target.bleed_source) continue;
        const auto& m=moves[world.players[1-p].character][target.bleed_source-1];
        if(--target.bleed_time<=0) {
            target.bleed_source=target.bleed_time=target.bleed_clock=target.grey_life=0;
            continue;
        }
        const auto& owner=world.players[1-p];const int* cx=character_extensions[owner.character].v;
        if(++target.bleed_clock>=(extended(owner)?cx[CBleedInterval]:m.v[BleedTickFrames])) {
            target.bleed_clock=0;
            target.grey_life=min(min(extended(owner)?cx[CBleedCap]:m.v[BleedCap],max(0,target.health-1)),target.grey_life+(extended(owner)?cx[CBleedGrowth]:m.v[BleedTickDamage]));
        }
    }
}
void Simulation::trigger_tether(Fighter& f) {
    if(f.variant!=1||f.hit_done||!active(f)) return;
    f.hit_done=1;
    int p=&f-world.players;
    auto& target=world.players[1-p];
    if(!target.tether_source||target.tether_used) return;
    const auto& m=moves[f.character][f.move];
    target.tether_used=1;
    // Aim once toward the owner's current position, using deterministic integer math.
    int dx=f.x-target.x,dy=f.y-target.y,den=max(1,max(abs(dx),abs(dy)));
    target.vx=m.v[TetherSpeed]*dx/den;
    target.vy=m.v[TetherSpeed]*dy/den;
    target.knockback_left=abs(target.vx)*m.v[TetherFrames];
    target.stun=m.v[TetherFrames];
    if(target.vy>0) target.y=max(1,target.y);
    target.reaction=target.y>0?AirReel:Free;
    target.move=-1; target.dash=target.dash_pause=target.running=target.guarding=target.faultless=0;
    target.guard_break=target.block_reaction=target.throw_grace=target.prejump_time=target.landing_time=0;
    target.knockdown=target.down_frames=target.wakeup_frames=target.recovery_time=0;
    target.pull_time=0; target.pull_owner=-1;
    target.carry_vx=target.carry_time=0;
}
static bool dempsey_step(const Fighter& f) {
    return f.character==3 && f.stance && !f.dash_air && !f.dash_backwards && f.dash_kind==StepDash;
}
static int dempsey_distance(const Fighter& f,const Mobility& profile) {
    // Three quarters of a regular step, in centipixels at the sampled launch speed.
    return (f.dash_speed*profile.v[StepFrames]*3+2)/4;
}
static int dempsey_travel(int distance,int age,int duration) {
    // Authored cumulative positions: push off, cover ground early, brake, plant for two ticks.
    static constexpr int position[]={0,6,13,21,29,37,45,53,61,69,77,84,90,95,99,102,105,107,108,108,108};
    constexpr int last=int(sizeof(position)/sizeof(position[0]))-1;
    if(age>=duration) return distance;
    const int phase=age*last, index=phase/duration;
    const int weight=position[index]*duration+(position[index+1]-position[index])*(phase%duration);
    return int(static_cast<long long>(distance)*weight/(position[last]*duration));
}
static void plant_crossed_step(Fighter& f) {
    if(f.facing!=f.dash_direction) f.vx=f.carry_vx=f.carry_time=0;
}

void Simulation::begin(Fighter& f,int move) {
    const auto& target=world.players[1-(&f-world.players)];
    const auto& incoming=moves[f.character][move];
    if(is_super(incoming)) {
        if(f.momentum<SUPER_COST)return;
        f.momentum-=SUPER_COST;
        if(world.super_time==0)world.super_actor=int(&f-world.players);
        world.super_time=world.super_duration=SUPER_FREEZE_TICKS;
    }
    const bool shield_cancel=f.move>=0&&moves[f.character][f.move].v[ActionType]==ShieldStance
        &&active(f)&&(incoming.v[Category]==Special||incoming.v[ActionType]==GrapplerGrab||incoming.v[ActionType]==AntiAirSuper);
    const int transfer=shield_cancel?min(1,f.armor_left):0;
    const bool boost=drive_window(f)&&(incoming.v[Category]==Normal||incoming.v[Category]==Command);
    const int bonus=boost?moves[f.character][f.move].v[DrivePlus]:0;
    const int velocity=boost?f.facing*f.drive_speed:0;
    f.drive_bonus=bonus;
    int mechanic=incoming.v[Mechanic];
    f.variant=extended(f)?0:mechanic==1&&target.tether_source?1:mechanic==2&&target.bleed_source?2:0;
    f.tether_chase=0;
    f.capture_failed=target.y>0||target.prejump_time>0;f.contact_ticks=0;
    f.cancel_freeze_start=f.cancel_freeze_end=-1;
    f.coast_pending=f.coast_mode=0;f.root_y=0;
    f.move=f.last_move=move;
    f.armor_left=moves[f.character][move].v[ArmorHits];f.carried_armor=transfer;
    if(moves[f.character][move].v[StanceChange]==2) f.stance=0;
    f.guard_button=0;
    if(moves[f.character][move].v[ActionType]==1) f.guard_button=button_bit(moves[f.character][move].v[HoldButton]);
    if(moves[f.character][move].v[ActionType]==5) f.guard_button=button_bit(moves[f.character][move].v[Button]);
    if(f.dash>0&&dempsey_step(f)) plant_crossed_step(f);
    f.age=f.contact=f.special_hit=f.hit_done=f.dash=f.dash_pause=0;
    f.projectile_spawned=0; f.attack_serial=(f.attack_serial+1)%100000000;
    f.hit_groups=0;
    f.running=0;
    if(moves[f.character][move].v[Air]) f.air_action=1;
    // Briefly retain run/step momentum while directions form a motion command.
    // Consume it once; later gatlings carry the attack's remaining velocity.
    if(f.carry_time>0&&abs(f.carry_vx)>abs(f.vx)) f.vx=f.carry_vx;
    f.carry_vx=f.carry_time=0;
    f.vx=clamp(f.vx*moves[f.character][move].v[InertiaPercent]/100,-4000,4000);
    if(incoming.v[ActionType]==ShieldDive||incoming.v[ActionType]==ShieldStance||incoming.v[ActionType]==RushBrake)f.vx=f.vy=0;
    if(moves[f.character][move].v[ActionType]==6) { f.vx/=3; f.vy=0; }
    if(!f.variant&&mechanic!=5) f.x+=moves[f.character][move].v[Advance]*f.facing;
    if(f.variant==2&&moves[f.character][move].v[VariantLift]>0) {
        f.y=max(1,f.y); f.vy=moves[f.character][move].v[VariantLift];
    }
    int kind=moves[f.character][move].v[Category];
    if(boost) f.vx=velocity; // Drive carry is exactly 100%, regardless of the normal's inertia setting.
    if(mechanic==5) {
        f.drive_used=1;f.drive_neutral=0;f.drive_source=move+1;
        f.drive_distance=drive_distance(f,move);
        f.drive_speed=(f.drive_distance+incoming.v[Active]-1)/incoming.v[Active];
        f.vx=f.vy=0;
    }
    if((kind==Special||kind==Drive)&&incoming.v[ActionType]!=ShieldStance&&incoming.v[ActionType]!=RushBrake&&!is_super(incoming)&&mechanic!=5&&!(extended(f)&&extension(f)[XContactKind]==WoundCapture)) gain_momentum(f,rules.special_gain);
}
bool Simulation::active(const Fighter& f) const {
    if(f.move<0) return false;
    const Move& m=effective_move(f);
    return f.age+1>=m.v[Startup]&&((m.v[ActionType]==3&&f.y>0)||f.age+1<m.v[Startup]+m.v[Active]);
}
static int dash_input_direction(const Fighter& f,const Sample& h) {
    // Directional taps buffered during a cross-through belong to the side where the next step starts.
    return f.character==3 && f.stance && f.y==0 ? direction(h.held,f.facing) : h.direction;
}
bool Simulation::double_forward(const Fighter& f,const Sample& h,int want) const {
    const int forward=(f.facing==1)==(want==6)?Right:Left;
    if(dash_input_direction(f,h)!=want||!(h.pressed&forward)||(h.consumed&forward)) return false;
    for(int n=h.frame-1;n>=max(0,h.frame-10);--n) {
        const Sample* old=sample(f,n);
        if(old&&dash_input_direction(f,*old)==want&&(old->pressed&forward)&&!(old->consumed&forward)) return true;
    }
    return false;
}
bool Simulation::air_normal_contact(const Fighter& f) const {
    if(f.move<0||f.y<=0||!f.contact||f.variant) return false;
    const auto& m=moves[f.character][f.move];
    return m.v[Air]&&(m.v[Category]==Normal||m.v[Category]==Command);
}
bool Simulation::can_start_dash(const Fighter& f,bool backwards) const {
    if(f.dash) return false;
    if(f.y==0) return f.move<0;
    const auto& profile=mobility[f.character];
    if(!profile.v[backwards?AirBackdashEnabled:AirDashEnabled]||f.air_dash_used>=profile.v[AirDashUses]) return false;
    // The first three rising jump displacements precede an instant air dash.
    const int min_height=3*profile.v[JumpSpeed]-3*profile.v[Gravity];
    if(f.vy>0&&f.y<min_height) return false;
    return f.move<0||air_normal_contact(f)||(f.contact&&effective_move(f).v[JumpCancel]&&cancel_window(f,2));
}
void Simulation::control(Fighter& f,bool& rolled) {
    if(f.pair_recovery>0) {
        if(--f.pair_recovery==0) {f.throw_grace=f.pair_grace_pending;f.pair_grace_pending=0;}
        f.vx=f.running=f.dash=f.dash_pause=f.faultless=0;return;
    }
    if(f.coast_pending||(extended(f)&&f.coast_mode)) {
        int cap=extended(f)?voluntary_speed(f,character_extensions[f.character].v[CCoastCap],true)
            :mobility[f.character].v[f.dash_backwards?JumpBackSpeed:JumpForwardSpeed];
        f.vx=clamp(f.vx,-cap,cap);f.carry_vx=clamp(f.carry_vx,-cap,cap);
        f.coast_pending=0;f.coast_mode=extended(f)?1:0;
    }
    if(extended(f)&&f.dash&&!f.dash_air&&f.dash_backwards&&f.dash_age<character_extensions[f.character].v[CBackdashLock]) { tick_dash(f);return; }

    if(f.grab_time>0||f.reaction==Captured) { f.vx=f.running=f.dash=f.dash_pause=0; return; }
    if(f.reaction==Crumpled) {
        f.vx=0; f.y=500; f.vy=0;
        if(--f.crumple_time<=0) { f.reaction=Free; f.y=f.stun=0; f.throw_grace=rules.throw_grace_frames; }
        return;
    }
    if(f.move>=0&&f.reaction==Free&&!f.stun) {
        const auto& m=moves[f.character][f.move];
        if(m.v[ActionType]==CarvingArc) {
            auto& input=f.history[world.frame%HISTORY];
            const int pressed=input.pressed & ~input.consumed & (P|K);
            // Latch the first fresh choice, including its direction at press time.
            // The existing guard-button latch is saved and cleared by begin().
            if(f.age>=5 && pressed) {
                if(!f.guard_button) f.guard_button=(pressed&P)?P:(f.raw&Down)?(Down|K):K;
                input.consumed|=pressed;
            }
            if(f.age>=m.v[Startup]) {
                int target=ARC_LOW;
                if(f.guard_button==P) target=ARC_FEINT;
                else if(f.guard_button==(Down|K)) target=ARC_OVERHEAD;
                else if(f.guard_button==K) target=ARC_DIVE;
                auto linked=[&](int slot) {
                    const auto& branch=moves[f.character][slot];
                    return branch.v[Enabled]&&branch.v[FollowFrom]==f.move&&branch.v[Category]==Special;
                };
                if(!linked(target)) target=ARC_LOW;
                if(linked(target)) {
                    const int momentum=f.momentum;
                    begin(f,target);
                    f.momentum=momentum;
                }
            }
            return;
        }
        if(m.v[ActionType]==5&&f.guard_button) {
            const int target=m.v[HoldFollow];
            const bool full=f.age+1>=max(m.v[Startup],m.v[HoldFrame]);
            if(!(f.raw&f.guard_button)||full) {
                if(full&&(f.raw&f.guard_button)&&target>=0&&target!=f.move&&moves[f.character][target].v[Enabled]&&stance_allowed(f,moves[f.character][target])) {
                    const int momentum=f.momentum;
                    begin(f,target);
                    f.momentum=momentum; // One held input is one move, not two meter-gain events.
                    f.age=moves[f.character][target].v[Startup]-1;
                } else f.age=min(f.age,m.v[Startup]-1);
                f.guard_button=0;
            }
        }
        else if(m.v[ActionType]!=5&&m.v[HoldFollow]>=0&&moves[f.character][m.v[HoldFollow]].v[Enabled]&&stance_allowed(f,moves[f.character][m.v[HoldFollow]])&&m.v[HoldFrame]>0&&f.age+1>=m.v[HoldFrame]&&(f.raw&button_bit(m.v[Button]))) {
            int held=button_bit(m.v[Button]); begin(f,m.v[HoldFollow]); f.guard_button=held;
        }
        const auto& current=moves[f.character][f.move];
        if(current.v[ActionType]==1) {
            f.vx=0;
            if(f.age<current.v[Startup]-1+current.v[Active]) {
                const int opposite=f.guard_button==S?Hs:S;
                auto& h=f.history[world.frame%HISTORY];
                if(f.age>=current.v[Startup]-1&&(h.pressed&opposite)&&current.v[GuardFollow]>=0&&moves[f.character][current.v[GuardFollow]].v[Enabled]&&stance_allowed(f,moves[f.character][current.v[GuardFollow]])) { begin(f,current.v[GuardFollow]); h.consumed|=opposite; }
                else if(!(f.raw&f.guard_button)) f.age=current.v[Startup]-1+current.v[Active];
                else if(f.age>=current.v[Startup]-1) f.age=current.v[Startup]-1;
            }
            return;
        }
    }
    if(f.landing_time>0) {
        --f.landing_time; f.vx=f.running=f.dash=f.dash_pause=0;
        f.carry_vx=f.carry_time=0;
        return;
    }
    if(f.reaction!=Free) {
        if(f.reaction!=AirReel) f.vx=f.knockback_left=0;
        f.running=f.dash=f.dash_pause=0;
        f.carry_vx=f.carry_time=0;
        f.reversal_ready=1;
        if(!(f.line_pull_time&&f.line_pull_hold)) f.stun=max(0,f.stun-1);
        if(f.reaction==WallSplat) {
            if(--f.wall_time<=0) {
                f.reaction=AirReel; f.knockdown=SoftKnockdown;
                f.down_frames=6; f.wakeup_frames=8; f.vy=0;
                // Wall health belongs to the wall and stays depleted after a missed follow-up.
            }
        } else if(f.reaction==Downed||f.reaction==Waking) {
            if(--f.recovery_time<=0) {
                if(f.reaction==Downed&&f.wakeup_frames>0) {
                    f.reaction=Waking; f.recovery_time=f.wakeup_frames;
                } else {
                    f.reaction=Free; f.knockdown=f.stun=f.combo_received=0;
                    f.recovery_time=0;
                    f.throw_grace=rules.throw_grace_frames;
                }
            }
        }
        return;
    }
    if(f.stun>0) {
        if(f.guarding) f.vx=f.knockback_left=0;
        f.running=f.dash=f.dash_pause=0;
        f.carry_vx=f.carry_time=0;
        f.reversal_ready=1;
        if(f.guarding) ++f.block_age;
        if(!(f.line_pull_time&&f.line_pull_hold)) --f.stun;
        if(f.stun==0&&!f.guard_break) f.throw_grace=rules.throw_grace_frames;
        return;
    }
    if(f.knockback_left>0) f.vx=f.knockback_left=0;
    if(f.prejump_time>0) {
        if(--f.prejump_time>0) return;
        f.vy=mobility[f.character].v[JumpSpeed]; f.y=max(1,f.y);
        // FD can begin on takeoff, at the airborne rate; it cannot guard prejump.
        update_faultless(f);
    }
    // This opportunity exists for exactly the first actionable tick after stun.
    // The ordinary input buffer supplies execution leniency; it grants no invulnerability.
    bool reversal=f.reversal_ready!=0;
    f.reversal_ready=0;
    f.guarding=f.block_reaction=f.block_age=f.block_advantage=f.guard_break=0;
    if(f.dash>0&&(f.dash_pause>0||f.dash_age<air_backdash_lock(f))) { tick_dash(f); return; }
    // The burst starts after the entire pause. A buffered attack receives this
    // new velocity through its usual inertia rule, never the pre-dash velocity.
    if(f.dash>0&&f.dash_air&&f.dash_age==0&&f.dash_kind!=Teleport)
        f.vx=f.dash_direction*(extended(f)?f.dash_speed:mobility[f.character].v[f.dash_backwards?AirBackdashSpeed:AirDashSpeed]);
    for(int n=world.frame;n>=max(0,world.frame-rules.buffer+1);--n) {
        Sample* h=sample(f,n);if(!h)continue;
        if((h->pressed&Up)&&!(h->consumed&Up)&&(f.y==0||f.air_jump_used<mobility[f.character].v[AirJumps])) {
            bool can=f.move<0;
            if(!can) {
                const Move& m=effective_move(f);
                can=m.v[JumpCancel]&&(f.contact||m.v[WhiffCancel])&&cancel_window(f,2);
            }
            if(can) {
                f.move=-1; f.contact=f.hit_done=f.dash=f.dash_pause=f.running=0;
                h->consumed|=Up;f.faultless=f.guarding=0;f.coast_pending=f.coast_mode=0;
                f.stance=0;
                bool airborne=f.y>0;
                if(airborne) ++f.air_jump_used;
                f.prejump_time=airborne?0:mobility_or(f,MovePrejumpFrames,rules.prejump_frames);
                int horizontal=((h->held&Right)!=0)-((h->held&Left)!=0);
                if(horizontal&&f.vx*horizontal<=0) f.vx=horizontal*mobility[f.character].v[horizontal*f.facing>0?JumpForwardSpeed:JumpBackSpeed];
                if(f.prejump_time>0) {
                    int horizontal=((h->held&Right)!=0)-((h->held&Left)!=0);
                    if(horizontal&&f.vx*horizontal<=0) f.vx=horizontal*mobility[f.character].v[horizontal*f.facing>0?JumpForwardSpeed:JumpBackSpeed];
                    return;
                }
                f.vy=mobility[f.character].v[JumpSpeed]; f.y=max(1,f.y);
                return;
            }
        }
    }
    if(!f.stance&&faultless_requested(f)&&f.move<0) {
        f.dash=f.dash_pause=f.running=f.coast_pending=f.coast_mode=0;
        f.carry_vx=f.carry_time=0;
        if(f.y==0) f.vx=0;
        return;
    }
    if(f.dash>0&&f.dash_kind==Teleport) { tick_dash(f); return; }
    const int ordinary_start=max(0,world.frame-rules.buffer+1);
    // Freeze presses can only cancel the confirmed attack that was on screen.
    // The normal buffer begins aging them when action resumes.
    const bool retain_cancel=f.move>=0&&f.contact&&f.cancel_freeze_start>=0
        &&world.frame-f.cancel_freeze_end<rules.buffer;
    const int oldest=retain_cancel?max(world.frame-HISTORY+1,min(ordinary_start,f.cancel_freeze_start)):ordinary_start;
    const bool normal_dash_cancel=air_normal_contact(f);
    for(int n=world.frame;n>=oldest;--n) {
        const bool ordinary=n>=ordinary_start;
        if(!ordinary&&n>f.cancel_freeze_end) continue;
        Sample* h=sample(f,n);
        if(!h) continue;
        const int target=requested(f,*h);
        bool chain=target>=0&&(moves[f.character][target].v[FollowFrom]>=0||moves[f.character][target].v[FollowFrom2]>=0);
        bool brake=target>=0&&f.move>=0&&moves[f.character][target].v[ActionType]==RushBrake&&effective_move(f).v[ActionType]==ArmoredRush;
        bool chain_window=brake||!chain||(f.move>=0&&(f.contact||f.age>=effective_move(f).v[Startup]-1+effective_move(f).v[Active]));
        int group=extended(f)&&target>=0&&extensions[f.character][target].v[XContactKind]==CommandCapture?4:chain?3:target>=0&&(moves[f.character][target].v[Category]==Special||moves[f.character][target].v[Category]==Drive||moves[f.character][target].v[ActionType]==GrapplerGrab||moves[f.character][target].v[ActionType]==AntiAirSuper)?1:0;
        // Wound is an authored knockdown confirm, never a way to cancel unsafe
        // block recovery. Wait for the landing before consuming the buffered D.
        const auto& other=world.players[1-(&f-world.players)];
        bool wound_cancel=f.move>=0&&extended(f)&&target>=0&&extensions[f.character][target].v[XContactKind]==WoundCapture;
        bool wound_confirm=!wound_cancel||(f.contact&&f.event!=Blocked&&other.reaction==Downed&&other.recovery_time>0);
        bool step_cancel=false,step_route=false;
        if(target>=0&&f.move>=0&&!f.variant) {
            const auto& source=effective_move(f);const auto& next=moves[f.character][target];
            step_route=source.v[Mechanic]==5||(next.v[Mechanic]==5&&source.v[Category]==Special);
            step_cancel=(source.v[Mechanic]==5&&drive_window(f)&&(next.v[Category]==Normal||next.v[Category]==Command)&&!next.v[Air])
                ||(next.v[Mechanic]==5&&!f.drive_used&&f.y==0&&source.v[Category]==Special&&f.age>=source.v[Startup]);
        }
        const bool special_to_super=f.move>=0&&target>=0&&moves[f.character][f.move].v[Category]==Special&&is_super(moves[f.character][target]);
        const int contact=special_to_super?(f.special_hit?NormalHit:NoContact):f.contact;
        const bool cancel=f.move>=0&&!step_route&&!f.variant&&can_cancel(f.character,f.move,target,contact)
            &&(special_to_super||cancel_window(f,group));
        if(target>=0&&!(moves[f.character][target].v[Mechanic]==5&&f.drive_used)&&chain_window&&wound_confirm&&(f.move<0||step_cancel||cancel)) {
            if(reversal&&f.move<0&&moves[f.character][target].v[ReversalEligible]) {
                f.reversal_time=NOTICE_TICKS;
                f.reversal_input_age=world.frame-h->frame;
            }
            begin(f,target);
            f.input_age=world.frame-h->frame;
            h->consumed|=h->pressed; // A chord cannot become multiple buffered attacks.
            // Older attacks must not fire after the newly chosen command.
            for(auto& old:f.history) if(old.frame<n) old.consumed|=old.pressed;
            return;
        }
        if(!ordinary&&!normal_dash_cancel) continue;
        bool macro=(h->pressed&Dash)&&!(h->consumed&Dash);
        bool backwards=(macro&&dash_input_direction(f,*h)%3==1)||double_forward(f,*h,4);
        bool dash_request=macro||double_forward(f,*h)||backwards;
        if(dash_request&&can_start_dash(f,backwards)) {
            f.move=-1; f.contact=f.hit_done=0;
            if(normal_dash_cancel) f.input_age=world.frame-h->frame;
            start_dash(f,backwards,normal_dash_cancel);
            h->consumed|=Dash|Left|Right;
            for(auto& old:f.history) if(old.frame<h->frame) old.consumed|=Left|Right;
            break;
        }
    }
    if(f.move>=0&&effective_move(f).v[ActionType]==ShieldStance) {
        const auto& m=effective_move(f);
        f.vx=0;
        if(active(f)) {
            if(!(f.raw&D)) {f.age=m.v[Startup]-1+m.v[Active];f.armor_left=0;}
            else {
                f.age=m.v[Startup]-1;
                const int forward=f.facing>0?Right:Left,back=f.facing>0?Left:Right;
                if((f.raw&forward)&&!(f.raw&(back|Down)))f.vx=f.facing*m.v[TravelSpeed];
            }
        }
        return;
    }
    if(f.move<0) {
        int horizontal=((f.raw&Right)!=0)-((f.raw&Left)!=0);
        const auto& profile=mobility[f.character];
        if(f.dash>0) {
            rolled=dempsey_step(f);
            tick_dash(f);
        } else if(f.y>0) {
            // A run/step jump retains horizontal speed; steering can redirect to walking speed.
            if(horizontal&&(f.vx*horizontal<=0)) f.vx=horizontal*profile.v[horizontal*f.facing>0?JumpForwardSpeed:JumpBackSpeed];
        } else if(f.running&&(f.raw&Down)==0&&(horizontal==f.dash_direction||((f.raw&Dash)&&horizontal!=-f.dash_direction))) {
            int speed=max(0,f.vx*f.dash_direction);
            f.vx=f.dash_direction*min(voluntary_speed(f,profile.v[f.dash_direction==f.facing?RunSpeed:BackRunSpeed]),speed+voluntary_speed(f,profile.v[RunAcceleration]));
        } else {
            f.running=0;
            f.vx=(f.raw&Down)?0:horizontal*voluntary_speed(f,profile.v[horizontal*f.facing<0?BackWalkSpeed:WalkSpeed]);
        }
    }
}
void Simulation::collide_wall(Fighter& f,int velocity,bool in_hitstun) {
    int side=velocity<0?0:1;
    if(world.winner<0&&in_hitstun&&!f.guarding&&f.reaction!=WallSplat&&f.reaction!=Downed&&f.reaction!=Waking) {
        emit_cue(WallCue,int(&f-world.players),-1,side?100000:0,f.y+8000,world.wall_health[side]==0?4:2);
        // Test health BEFORE this impact. Depleting a healthy wall cannot also splat.
        if(world.wall_health[side]==0) {
            f.reaction=WallSplat; f.wall_time=rules.wall_splat_frames;
            f.wall_side=side==0?-1:1;
            f.y=max(2000,f.y); f.vy=0; // A high airborne impact keeps its actual height.
            // The wall caught this launch. Its queued floor/wall bounces must
            // not survive and relaunch the victim after the splat times out.
            f.bounce_ground=f.bounce_wall=0;
            f.pull_time=0; f.pull_owner=f.grab_owner=-1;
        } else world.wall_health[side]=max(0,world.wall_health[side]-abs(velocity));
    }
    f.vx=f.knockback_left=f.carry_vx=f.carry_time=0;
    if(in_hitstun&&f.reaction!=WallSplat&&f.bounce_wall>0) {
        f.vx=velocity<0?f.bounce_wall:-f.bounce_wall; f.knockback_left=rules.combo_physics?0:abs(f.vx)*HIT_TRAVEL_TICKS;
        f.bounce_wall=0; f.vy=max(f.vy,500); f.y=max(1,f.y); f.reaction=AirReel;
    }
}
void Simulation::move_horizontal(Fighter& f,bool was_hitstunned) {
    if(f.reaction==WallSplat||f.reaction==Downed||f.reaction==Waking||f.reaction==Reeled||f.reaction==Captured||f.reaction==Crumpled||f.guarding||f.grab_time) return;
    if(was_hitstunned||f.reaction==AirReel) {
        // Horizontal hit velocity advances on the defender's clock (including counter slowdown).
        // Hitstop freezes it. Legacy mode retains the authored distance budget.
        int velocity=f.vx;
        if(!velocity) return;
        if(f.knockback_left>0) velocity=(velocity<0?-1:1)*min(abs(velocity),f.knockback_left);
        int proposed=f.x+velocity;
        int edge=clamp_x(f,velocity<0?0:100000);
        f.x=clamp_x(f,proposed);
        if((velocity<0&&proposed<=edge)||(velocity>0&&proposed>=edge)) {
            // Air reel remains an untechable combo until landing, including
            // after its numeric stun timer expires.
            collide_wall(f,velocity,was_hitstunned||(rules.combo_physics&&f.reaction==AirReel));
        } else if(rules.combo_physics) {
            int retained=f.y>0?rules.air_hit_drag:f.hit_crouching?rules.crouch_hit_drag:rules.ground_hit_drag;
            f.vx=f.vx*retained/100;
        } else if(f.knockback_left>0) {
            f.knockback_left-=abs(velocity);
            f.vx=(velocity<0?-1:1)*min(abs(velocity),f.knockback_left);
        }
        return;
    }
    if(f.reaction!=Free||f.stun>0) return;
    if(f.move<0&&(f.running||f.dash)&&(!f.dash_air||f.dash_age>0)) {
        f.carry_vx=f.vx;
        f.carry_time=rules.buffer;
    }
    if(f.grab_time>0) return;
    const int before_drive_x=f.x;
    const bool driving=f.move>=0&&effective_move(f).v[Mechanic]==5;
    if(driving) {
        const auto& m=effective_move(f);const int tick=f.age+1-m.v[Startup];
        f.vx=tick>=0&&tick<m.v[Active]?f.facing*((tick+1)*f.drive_distance/m.v[Active]-tick*f.drive_distance/m.v[Active]):0;
    }
    f.x+=f.vx;
    if(driving||f.drive_bonus>0) {
        const auto& other=world.players[1-(&f-world.players)];
        const Box a=push_box(f),b=push_box(other);
        if(a.top>b.bottom&&a.bottom<b.top) {
            const int gap=(a.right-a.left+b.right-b.left)/2;
            if(f.facing>0&&before_drive_x<=other.x) f.x=max(before_drive_x,min(f.x,other.x-gap));
            if(f.facing<0&&before_drive_x>=other.x) f.x=min(before_drive_x,max(f.x,other.x+gap));
        }
    }
    if(driving)return;
    if(f.move>=0) {
        if(extended(f)) {
            const int* x=extension(f);int tick=f.age+1;int before_root=f.x;bool root_moved=false;
            bool root_stop=false;
            for(int i=0;i<x[XRoot];++i) {const int* k=x+XRoot+1+i*5;if(tick>=k[0]&&tick<=k[1]) { f.x+=f.facing*k[2];f.y+=k[3];root_moved=true;root_stop|=k[4]==2; }}
            if((x[XStopAtBody]||root_stop)&&root_moved) {
                const auto& other=world.players[1-(&f-world.players)];Box a=push_box(f),b=push_box(other);
                int gap=(a.right-a.left+b.right-b.left)/2;
                f.x=f.facing>0?max(before_root,min(f.x,other.x-gap)):min(before_root,max(f.x,other.x+gap));
            }
            if(x[XReface]&&tick==x[XReface]) {const auto& other=world.players[1-(&f-world.players)];if(f.x!=other.x)f.facing=f.x<other.x?1:-1;}
            if(x[XVertical]) {
                const int* a=x+XVertical+1;const int* b=a;
                for(int i=1;i<x[XVertical];++i){b=x+XVertical+1+i*2;if(b[0]>=tick)break;a=b;}
                f.root_y=a==b?a[1]:a[1]+(b[1]-a[1])*(tick-a[0])/max(1,b[0]-a[0]);
                f.y=f.root_y;f.vy=0;
            }
        }
        if(f.variant==2&&f.age+1<effective_move(f).v[Startup]+effective_move(f).v[Active])
            f.x+=f.facing*effective_move(f).v[VariantSpeed];
        else if(effective_move(f).v[ActionType]==ShieldStance) { /* Forward movement is set by control(). */ }
        else if(effective_move(f).v[ActionType]==3) {
            if(active(f)) f.x+=f.facing*effective_move(f).v[DiveSpeedX];
            f.vx=0;
        }
        else if(active(f)) {
            const int before=f.x;
            f.x+=f.facing*effective_move(f).v[TravelSpeed];
            if(effective_move(f).v[ActionType]==ArmoredRush) {
                const auto& other=world.players[1-(&f-world.players)];const Box a=push_box(f),b=push_box(other);
                if(a.top>b.bottom&&a.bottom<b.top) {
                    const int gap=(a.right-a.left+b.right-b.left)/2;
                    f.x=f.facing>0?max(before,min(f.x,other.x-gap)):min(before,max(f.x,other.x+gap));
                }
            }
        }
        else if(f.age+1<effective_move(f).v[Startup]) f.x+=f.facing*effective_move(f).v[StartupTravel];
        int drag=extended(f)?extension(f)[XFriction]:mobility[f.character].v[AttackFriction];
        f.vx=f.vx>0?max(0,f.vx-drag):min(0,f.vx+drag);
    }
}
static bool vertical_overlap(const Box& a,const Box& b) { return a.top>b.bottom&&a.bottom<b.top; }
static bool intersects(const Box& a,const Box& b) {
    return a.right>b.left&&a.left<b.right&&vertical_overlap(a,b);
}
static Box transform(Box b,const Fighter& f) {
    return {f.x+(f.facing==1?b.left:-b.right),f.y+b.bottom,
            f.x+(f.facing==1?b.right:-b.left),f.y+b.top};
}
static int pose_offset(int phase,int index) {
    return POSE_OFFSETS[phase]+index;
}
#include "fillet_v1.inc"
#include "step_drive.inc"
#include "supers.inc"

Pose Simulation::pose(const Fighter& f,int tick_offset) const {
    if(extended(f)&&f.move<0&&f.display_move>=0&&f.reaction==Free&&!f.stun&&f.display_tick==world.frame-1&&tick_offset==0) {
        Fighter displayed=f;displayed.move=f.display_move;displayed.age=f.display_age;displayed.display_move=-1;return pose(displayed,0);
    }
    // Presentation and anatomical boxes share the saved action clock. No render
    // timer can advance the pose during hitstop or after a rollback restore.
    const auto& idle_ticks=IDLE_FRAME_TICKS[f.character];
    int idle_key=0,idle_elapsed=max(0,f.idle_time+tick_offset)%(idle_ticks[0]+idle_ticks[1]+idle_ticks[2]+idle_ticks[3]);
    while(idle_key<3&&idle_elapsed>=idle_ticks[idle_key]) idle_elapsed-=idle_ticks[idle_key++];
    const Pose ready=f.stance&&f.character==3?Pose{8,((f.idle_time+tick_offset)/7)%4}:POSE_COUNTS[f.character][11]?Pose{11,idle_key}:Pose{LOCOMOTION_POSES[f.character]?5:0,0};
    const Pose crouch=POSE_COUNTS[f.character][12]?Pose{12,((f.idle_time+tick_offset)/20)%4}:Pose{0,11};
    if(f.pair_recovery>0&&f.last_move>=0&&f.reaction==Free&&!f.stun&&f.contact
       &&(moves[f.character][f.last_move].v[ActionType]==SuperStrike
          ||(f.character==0&&(moves[0][f.last_move].v[ActionType]==GrapplerGrab||moves[0][f.last_move].v[ActionType]==AntiAirSuper)))) {
        // Keep the connected slam through release hitstop and its real recovery
        // lock. Missed grabs never enter this saved-state path. Capture clears
        // contact on both sides; only the owner gets it back at the slam. Use
        // that saved marker so pose queries on collision copies agree too.
        const auto& clip=CONTACT_ANIMATIONS[f.character][f.last_move];
        const int duration=moves[f.character][f.last_move].v[ActionType]==SuperStrike?24:max(1,extensions[f.character][f.last_move].v[XOwnerRecovery]);
        const int percent=clamp(duration-f.pair_recovery+tick_offset,0,duration-1)*100/duration;
        for(int key=clip.counts[2]-1;key>=0;--key) {
            const auto& frame=clip.keys[2][key];
            if(percent>=frame.start)return {frame.phase,frame.pose};
        }
    }
    // Successful captures use the saved paired clock, not the cleared move age.
    // This is presentation only: capture timing, roots, damage and immunity are
    // still owned by the existing pair contract and rollback state.
    if(world.pair.kind&&f.reaction==Captured) {
        if(&f==&world.players[world.pair.owner]&&PAIRED_ANIMATIONS[f.character][world.pair.move].count) {
            const auto& animation=PAIRED_ANIMATIONS[f.character][world.pair.move];
            for(int key=animation.count-1;key>=0;--key) {
                const auto& frame=animation.keys[key];
                if(world.pair.clock+tick_offset>=frame.start) return {frame.phase,frame.pose};
            }
        } else if(world.pair.kind==WoundCapture) {
            const int phase=world.pair.down_pose==HardKnockdown?9:10;
            const int age=world.pair.clock+tick_offset;
            if(age<9) return {phase,0};
            if(age<17) return {phase,1+min(4,(age-9)/2)};
            return ready;
        }
    }
    const int recovery_phase=f.knockdown==HardKnockdown?9:10;
    if(f.reaction==Downed) return {recovery_phase,0};
    if(f.reaction==Waking) {
        const int elapsed=clamp(f.wakeup_frames-f.recovery_time+tick_offset,0,max(0,f.wakeup_frames-1));
        return {recovery_phase,f.wakeup_frames<=1?5:1+elapsed*4/(f.wakeup_frames-1)};
    }
    if(f.reaction==AirReel||f.reaction==WallSplat||f.reaction==Reeled||f.reaction==Captured||f.reaction==Crumpled) return {0,9};
    if(f.guarding&&f.block_reaction>0) return {2,(f.block_reaction-1)*2+(f.block_age>=4)};
    if(f.stun) return {0,9};
    if(f.prejump_time) return {0,11};
    if(f.faultless) return {2,1};
    if(f.move>=0) {
        const auto& m=effective_move(f);
        int age=f.age+tick_offset;
        if(f.character==0&&m.v[ActionType]==ShieldStance&&age>=m.v[Startup]-1&&age<m.v[Startup]+m.v[Active]-1&&POSE_COUNTS[0][8]) {
            // Held stance age stops advancing. Saved travel drives the guarded
            // shuffle, so it freezes/replays with physics rather than rendering.
            const int stride=max(1,m.v[TravelSpeed])*5;
            const int distance=f.x*f.facing;
            const int step=distance>=0?distance/stride:-((-distance+stride-1)/stride);
            const int forward=f.facing>0?Right:Left,back=f.facing>0?Left:Right;
            const bool advancing=(f.raw&D)&&(f.raw&forward)&&!(f.raw&(back|Down));
            return {8,advancing?(step%4+4)%4:0};
        }
        if(f.grab_time>0) {
            int art=m.v[FinishArtPose]>0&&m.v[GrabFrames]-f.grab_time>=m.v[FinishArtFrame]?m.v[FinishArtPose]:m.v[ArtPose];
            return art>0?Pose{4,art-1}:Pose{0,1+m.v[Button]};
        }
        // Animation keys divide the authored phase; they never add startup,
        // active or recovery ticks. Saved age keeps drawing and anatomy in sync
        // during hitstop, counter slowdown, edited timing and rollback.
        const auto& connected=CONTACT_ANIMATIONS[f.character][f.move];
        const auto& animation=f.contact&&connected.art_pose==m.v[ArtPose]?connected:ATTACK_ANIMATIONS[f.character][f.move];
        if(animation.art_pose==m.v[ArtPose]&&(!animation.requires_extended||extended(f))) {
            const int stage=age<m.v[Startup]?0:age<m.v[Startup]+m.v[Active]?1:2;
            const int duration=max(1,stage==0?m.v[Startup]-1:stage==1?m.v[Active]:m.v[Recovery]);
            const int elapsed=stage==0?age-1:stage==1?age-m.v[Startup]:age-m.v[Startup]-m.v[Active];
            const int percent=clamp(elapsed,0,duration-1)*100/duration;
            for(int key=animation.counts[stage]-1;key>=0;--key) {
                const auto& frame=animation.keys[stage][key];
                if(percent>=frame.start) return {frame.phase,frame.pose};
            }
        }
        if(m.v[FinishArtPose]>0&&m.v[FinishArtFrame]>0&&age>=m.v[Startup]+m.v[FinishArtFrame]-1&&age<m.v[Startup]+m.v[Active]) return {4,m.v[FinishArtPose]-1};
        if(m.v[ArtPose]>0&&age<m.v[Startup]+m.v[Active]+(m.v[HitAngle]?8:0))
            return {age<m.v[Startup]?3:4,m.v[ArtPose]-1};
        if(age<m.v[Startup]) return {1,1+m.v[Button]};
        if(age<m.v[Startup]+m.v[Active]) return {0,1+m.v[Button]};
        if(f.y>0) return {0,8};
        return (f.raw&Down)?crouch:ready;
    }
    if(f.y>0) return {0,8};
    if(f.stance) return ready;
    if(f.raw&Down) return crouch;
    if(LOCOMOTION_POSES[f.character]) {
        // Dedicated grounded backdash keys use the saved dash age. They do not
        // turn the visual hop into a jump, alter its speed, or grant invulnerability.
        const int backdash_keys=POSE_COUNTS[f.character][15];
        if(backdash_keys&&f.dash>0&&!f.dash_air&&f.dash_backwards&&f.dash_kind==StepDash)
            return {15,min(backdash_keys-1,max(0,f.dash_age-1+tick_offset)*(backdash_keys-1)/max(1,mobility[f.character].v[BackFrames]-2))};
        // Distance-driven gait needs no render clock or extra rollback state.
        // It freezes during hitstop and follows acceleration. Dedicated backward
        // cycles advance chronologically with retreat, rather than playing in reverse.
        if(f.dash>0&&(f.character==3||(f.character==0&&!f.dash_air&&f.dash_kind==StepDash))) return {7,min(7,f.dash_age*8/max(1,mobility[f.character].v[f.dash_direction==f.facing?StepFrames:BackFrames]))};
        if(!f.vx) return ready;
        const int phase=f.running?7:POSE_COUNTS[f.character][13]&&f.vx*f.facing<0?13:6;
        const auto& profile=mobility[f.character];
        const int cadence=f.character==2?(f.running?5:10):(f.running?3:5);
        const int stride=max(1,profile.v[f.running?RunSpeed:WalkSpeed])*cadence;
        const int distance=(f.facing==1?f.x:-f.x)*(phase==13?-1:1);
        const int step=distance>=0?distance/stride:-((-distance+stride-1)/stride);
        return {phase,(step%8+8)%8};
    }
    int horizontal=f.raw&(Left|Right);
    if(horizontal==Left||horizontal==Right||(f.raw&Dash)) return {0,6+((world.frame+tick_offset)/(f.running?4:8))%2};
    return ready;
}
int Simulation::pose_box_count(int c,int phase,int index) {
    if(c<0||c>=CHARACTER_COUNT||phase<0||phase>=POSE_PHASE_COUNT||index<0) return 0;
    if(index>=POSE_COUNTS[c][phase]) return 0;
    return HURT_POSES[c][pose_offset(phase,index)].count;
}
Box Simulation::pose_box(int c,int phase,int index,int n) {
    if(n<0||n>=pose_box_count(c,phase,index)) return {};
    return HURT_POSES[c][pose_offset(phase,index)].boxes[n];
}
// The existing peer fingerprint includes this signature. Reject older rule
// implementations even when their imported move JSON and pose geometry match.
unsigned Simulation::collision_hash() { return COLLISION_HASH ^ (RULES_REVISION * 0x9e3779b9u); }
const MoveHurt* Simulation::hurt_override(const Fighter& f,int tick_offset) const {
    if(f.move<0||f.reaction!=Free||f.stun||f.prejump_time||f.faultless
        ||(f.guarding&&f.block_reaction>0)) return nullptr;
    const auto& m=effective_move(f);
    int age=f.age+tick_offset;
    int phase=age<m.v[Startup]?0:age<m.v[Startup]+m.v[Active]?1:2;
    const auto& profile=move_hurt[f.character][f.move][phase];
    return profile.count?&profile:nullptr;
}
int Simulation::hurt_count(const Fighter& f,int tick_offset) const {
    if(world.pair.kind)return 0;
    if(const int* body=extended_body(f,tick_offset)) {int count=0,mask=body[0]&hurt_mask(f,tick_offset);for(int i=0;i<4;++i)if(mask&(1<<i))++count;return count;}
    Pose art=pose(f,tick_offset);
    const auto* profile=hurt_override(f,tick_offset);
    int count=profile?profile->count:pose_box_count(f.character,art.phase,art.index);
    int enabled=0,mask=hurt_mask(f,tick_offset);
    for(int i=0;i<count;++i) if(mask&(1<<i)) ++enabled;
    return enabled;
}
int Simulation::hurt_mask(const Fighter& f,int tick_offset) const {
    if(f.move<0||f.reaction!=Free||f.stun||f.prejump_time||f.faultless
        ||(f.guarding&&f.block_reaction>0)) return 15;
    const auto& m=effective_move(f);
    int age=f.age+tick_offset;
    int mask=m.v[age<m.v[Startup]?HurtMaskWindup:age<m.v[Startup]+m.v[Active]?HurtMaskActive:HurtMaskRecovery];
    if(m.v[HurtWindowStart]>0&&age>=m.v[HurtWindowStart]&&age<=m.v[HurtWindowEnd]) mask&=m.v[HurtWindowMask];
    return mask;
}
int Simulation::hurt_region(const Fighter& f,int index,int tick_offset) const {
    if(index<0) return MAX_HURTBOXES;
    const int* body=extended_body(f,tick_offset);
    int mask=hurt_mask(f,tick_offset)&(body?body[0]:15),region=0;
    for(;region<MAX_HURTBOXES;++region) if((mask&(1<<region))&&index--==0) break;
    return region;
}
Box Simulation::hurt_box(const Fighter& f,int index,int tick_offset) const {
    const int region=hurt_region(f,index,tick_offset);
    if(region==MAX_HURTBOXES) return {};
    const int* body=extended_body(f,tick_offset);
    if(body) {const int* b=body+1+region*4;return transform({b[0],b[1],b[2],b[3]},f);}
    if(const auto* profile=hurt_override(f,tick_offset)) return transform(profile->boxes[region],f);
    Pose art=pose(f,tick_offset);
    return transform(pose_box(f.character,art.phase,art.index,region),f);
}
Box Simulation::push_box(const Fighter& f,int tick_offset) const {
    if(extended(f)) {
        const int* c=character_extensions[f.character].v;
        Box b={-c[CHalfWidth],f.y>0?c[CAirBottom]:0,c[CHalfWidth],f.y>0?c[CAirTop]:(f.raw&Down)?c[CCrouching]:c[CStanding]};
        if(f.move>=0&&f.reaction==Free&&!f.stun) {
            const int* x=extension(f);const int* p=x+(f.y>0&&!x[XGroundedLift]?XAirLeft:XGroundLeft);
            for(int i=0;i<x[XPush]&&x[XPush+1+i*5]<=max(1,f.age+tick_offset);++i)p=x+XPush+2+i*5;
            b={p[0],p[1],p[2],p[3]};
        }
        return transform(b,f);
    }
    const auto& profile=PUSH_PROFILES[f.character];
    Pose art=pose(f);
    int height=f.y>0?profile.air:art.phase==0&&art.index==11?profile.crouching:profile.standing;
    int bottom=f.y+(f.y>0?profile.air_bottom:0);
    return {f.x-profile.half_width,bottom,f.x+profile.half_width,bottom+height};
}
Box Simulation::weapon_span(const Fighter& f,int tick_offset) const {
    if(f.move<0) return {};
    const auto& m=effective_move(f);
    int age=f.age+tick_offset-m.v[Startup];
    if(!m.v[HitAngle]||age<0||age>=m.v[Active]+8) return {};
    int length=min(8000,abs(m.v[Reach]-m.v[HitboxBack]));
    int travel=max(0,m.v[Reach]-m.v[HitboxBack]-length);
    int extension=age<m.v[Active]?travel*age/max(1,m.v[Active]-1)
        :travel*(7-(age-m.v[Active]))/8;
    int back=m.v[HitboxBack]+extension, tip=back+length;
    // Endpoints, not an axis-aligned rectangle: shared by collision and rendering.
    return {f.x+f.facing*back,f.y+m.v[Bottom]+m.v[HitAngle]*extension,
        f.x+f.facing*tip,f.y+m.v[Bottom]+m.v[HitAngle]*(extension+length)};
}
const HitKey* Simulation::hit_key(const Fighter& f,int tick_offset) const {
    if(f.move<0||f.variant||effective_move(f).v[Category]==Throw) return nullptr;
    if(effective_move(f).v[Mechanic]>=4)return nullptr;
    int frame=f.age+tick_offset-effective_move(f).v[Startup]+1;
    const auto& track=move_hit[f.character][f.move];
    const HitKey* result=nullptr;
    for(int i=0;i<track.count&&track.keys[i].frame<=frame;++i) result=&track.keys[i];
    return result;
}
unsigned Simulation::hit_bit(const Fighter& f,int tick_offset) const {
    const auto* key=hit_key(f,tick_offset);
    return 1u<<(key?key->group-1:0);
}
int Simulation::attack_count(const Fighter& f,const Fighter&,int tick_offset) const {
    if(f.variant==1) return 0;
    const auto& m=effective_move(f);
    if(m.v[Mechanic]==4||m.v[Mechanic]==5)return 0; // Pulling is movement, never a strike.
    const auto* key=hit_key(f,tick_offset);
    return key&&key->count>=0?key->count:effective_move(f).v[HitAngle]?8:1;
}
Box Simulation::attack_box(const Fighter& f,const Fighter&,int segment,int tick_offset) const {
    const auto& m=effective_move(f);
    if(m.v[Mechanic]==4||m.v[Mechanic]==5)return {};
    if(m.v[ActionType]==AntiAirSuper)return transform({m.v[HitboxBack],m.v[Bottom],m.v[Reach],m.v[Bottom]+m.v[Height]},f);
    if(m.v[Category]==Throw) return transform({0,0,
        PUSH_PROFILES[f.character].half_width+m.v[ThrowRange],PUSH_PROFILES[f.character].standing},f);
    const auto* key=hit_key(f,tick_offset);
    if(key&&key->count>=0) return segment<key->count?transform(key->boxes[segment],f):Box{};
    if(m.v[HitAngle]) {
        Box span=weapon_span(f,tick_offset);
        int left=span.left+(span.right-span.left)*segment/8;
        int right=span.left+(span.right-span.left)*(segment+1)/8;
        int bottom=span.bottom+(span.top-span.bottom)*segment/8;
        int top=span.bottom+(span.top-span.bottom)*(segment+1)/8;
        return {min(left,right),min(bottom,top)-m.v[Height]/2,
            max(left,right),max(bottom,top)+(m.v[Height]+1)/2};
    }
    return transform({min(m.v[HitboxBack],m.v[Reach]),m.v[Bottom],
                      max(m.v[HitboxBack],m.v[Reach]),m.v[Bottom]+m.v[Height]},f);
}
// The extra lifetime tick retains the last rendered crest until the next update.
static int tidebreak_age(const Projectile& q,const Move& m) {
    return m.v[ProjectileLife]+1-q.life;
}

// Called after the step decrements life. A committed tell has no drawable or debug box.
static bool projectile_visible(const Projectile& q,const Move& m) {
    return q.life>0 && (m.v[ActionType]!=Tidebreak || tidebreak_age(q,m)>0);
}

int Simulation::box_count(int player,int kind) const {
    if(player<0) return kind==WallBox?2:0;
    if(player>1) return 0;
    Fighter shown=world.players[player];
    if(extended(shown)&&shown.move<0&&shown.display_move>=0&&shown.reaction==Free&&!shown.stun&&shown.display_tick==world.frame-1){shown.move=shown.display_move;shown.age=shown.display_age;}
    const auto& f=shown;
    if(kind==ProjectileBox) { int count=0; for(const auto& q:world.projectiles) if(q.life&&q.owner==player&&projectile_visible(q,moves[q.character][q.move])) ++count; return count; }
    if(kind==HurtBox) return hurt_count(f);
    if(kind==PushBox) return world.pair.kind?0:1;
    if(kind==HitBox&&f.move>=0) {
        if(extended(f)&&(extension(f)[XContactKind]==NormalCapture||extension(f)[XContactKind]==CommandCapture))return 0;
        const auto& m=effective_move(f);
        if(m.v[ProjectileKind]&&!m.v[ProjectileMelee]) return 0;
        return f.age>=m.v[Startup]&&f.age<m.v[Startup]+m.v[Active]?attack_count(f,world.players[1-player]):0;
    }
    return 0;
}
Box Simulation::box(int player,int kind,int index) const {
    if(index<0||index>=box_count(player,kind)) return {};
    if(kind==WallBox) return index==0?Box{-1000000,-1000000,0,1000000}:Box{100000,-1000000,1100000,1000000};
    if(kind==ProjectileBox) {
        for(const auto& q:world.projectiles) if(q.life&&q.owner==player&&projectile_visible(q,moves[q.character][q.move])&&index--==0) {
            const auto& m=moves[q.character][q.move];
            return {q.x-m.v[ProjectileWidth]/2,q.y-m.v[ProjectileHeight]/2,q.x+(m.v[ProjectileWidth]+1)/2,q.y+(m.v[ProjectileHeight]+1)/2};
        }
    }
    Fighter shown=world.players[player];
    if(extended(shown)&&shown.move<0&&shown.display_move>=0&&shown.reaction==Free&&!shown.stun&&shown.display_tick==world.frame-1){shown.move=shown.display_move;shown.age=shown.display_age;}
    const auto& f=shown;
    return kind==HurtBox?hurt_box(f,index):kind==PushBox?push_box(f,0):attack_box(f,world.players[1-player],index);
}
int Simulation::clamp_x(const Fighter& f,int x) const {
    int half=extended(f)?character_extensions[f.character].v[CHalfWidth]:PUSH_PROFILES[f.character].half_width;
    return clamp(x,half,100000-half);
}
int Simulation::dempsey_endpoint(const Fighter& f) const {
    const int distance=dempsey_distance(f,mobility[f.character]);
    const int remaining=distance-dempsey_travel(distance,f.dash_age,f.dash_age+f.dash);
    return clamp_x(f,f.x+f.dash_direction*remaining);
}

void Simulation::make_dempsey_room(Fighter& f,Fighter& other) {
    // Keep the 108 px step on its path. Spread the space needed at its far end
    // over the overlapping ticks so the opponent doesn't pop sideways on exit.
    const Box body=push_box(f), target=push_box(other);
    if(!intersects(body,target)) return;
    const int clearance=(dempsey_endpoint(f)-other.x)*f.dash_direction;
    const int gap=(body.right-body.left+target.right-target.left)/2;
    if(clearance<=0||clearance>=gap) return;
    const int shift=(gap-clearance+f.dash)/(f.dash+1);
    other.x=clamp_x(other,other.x-f.dash_direction*shift);
}

void Simulation::resolve_push(int previous_order,bool preserve_order) {
    auto& a=world.players[0]; auto& b=world.players[1];
    if(world.pair.kind||passing(a)||passing(b)) return;
    Box pa=push_box(a),pb=push_box(b);
    if(!vertical_overlap(pa,pb)) return;
    // Keep the previous order across a movement sweep. A large dash/advance cannot
    // teleport through a grounded opponent. An airborne crossing can change order.
    bool completed_pass=(extended(a)&&a.move>=0&&extension(a)[XPassEnd]&&a.age==extension(a)[XPassEnd])||(extended(b)&&b.move>=0&&extension(b)[XPassEnd]&&b.age==extension(b)[XPassEnd]);
    int sign=preserve_order&&!completed_pass?previous_order:(a.x==b.x?previous_order:a.x<b.x?1:-1);
    int separation=(pa.right-pa.left+pb.right-pb.left)/2;
    int overlap=separation-(b.x-a.x)*sign;
    if(overlap<=0) return;
    a.x=clamp_x(a,a.x-sign*((overlap+1)/2));
    b.x=clamp_x(b,b.x+sign*(overlap/2));
    overlap=separation-(b.x-a.x)*sign;
    if(overlap>0) {
        // Transfer whatever a wall blocked to the fighter with space available.
        int old=a.x;
        a.x=clamp_x(a,a.x-sign*overlap);
        overlap-=abs(a.x-old);
        b.x=clamp_x(b,b.x+sign*overlap);
    }
}
bool Simulation::overlaps(const Fighter& a,const Fighter& b) const {
    // Hits are evaluated before age increments. Use the pose that this tick shows.
    int count=attack_count(a,b,1);
    for(int segment=0;segment<count;++segment) for(int i=0;i<hurt_count(b,1);++i)
        if(intersects(attack_box(a,b,segment,1),hurt_box(b,i,1))) return true;
    return false;
}
bool Simulation::blocks(const Fighter& attacker,const Fighter& defender,bool was_stunned,bool was_landing) const {
    if(defender.burst_time||(defender.dash&&defender.dash_air&&defender.dash_age<=air_backdash_lock(defender))||(extended(defender)&&defender.dash&&!defender.dash_air&&defender.dash_backwards&&defender.dash_age<=character_extensions[defender.character].v[CBackdashLock])||defender.pair_recovery||defender.stance||defender.reaction!=Free||effective_move(attacker).v[Category]==Throw) return false;
    if(guard_point(defender,effective_move(attacker))) return true;
    if(defender.move>=0||defender.prejump_time||defender.landing_time||was_landing||((defender.stun||was_stunned)&&!defender.guarding)) return false;
    int away=attacker.x<defender.x?Right:Left;
    int toward=away==Left?Right:Left;
    bool carry=rules.block_carryover&&was_stunned&&defender.guarding&&!defender.guard_break;
    if(!carry&&(!(defender.raw&away)||(defender.raw&toward))) return false;
    if(defender.y>0) return true; // Air guard has no high/low distinction.
    int level=effective_move(attacker).v[HitLevel];
    bool crouch=(defender.raw&Down)!=0;
    return level==0||(level==1?crouch:!crouch);
}

int Simulation::gravity_percent(const Fighter& f) const {
    if(rules.combo_physics) {
        if(f.reaction!=AirReel) return 100;
        return min(rules.gravity_cap,100+max(0,f.combo_decay-rules.decay_gravity_after)*rules.decay_gravity_step+f.repeat_gravity);
    }
    if(f.reaction!=AirReel||f.combo_received<=rules.gravity_after) return 100;
    return min(rules.gravity_cap,100+(f.combo_received-rules.gravity_after)*rules.gravity_step+f.repeat_gravity);
}
void Simulation::clear_combo_physics(Fighter& f) {
    f.combo_decay=f.hit_crouching=0;
    f.launch_percent=f.push_percent=100;
    for(auto& entry:f.combo_attacks) entry={};
}
int Simulation::combo_decay_basis(int player,int move,const Move& m,int serial,bool prior_combo) {
    auto& target=world.players[1-player];
    if(!prior_combo) {
        clear_combo_physics(target);
        target.repeat_gravity=0;
        for(auto& uses:target.move_uses)uses=0;
        target.combo_decay=m.v[StarterDecay];
    }
    // A multi-hit body, its projectile and later projectile contacts all share
    // one attack identity. Retain identities while their projectile is alive.
    for(const auto& entry:target.combo_attacks)if(entry.serial==serial+1)return entry.decay;
    int slot=0;
    for(int i=0;i<COMBO_ATTACK_SLOTS;++i) {
        const int saved=target.combo_attacks[i].serial-1;
        bool alive=saved==world.players[player].attack_serial;
        for(const auto& q:world.projectiles)if(q.life&&q.owner==player&&q.serial==saved)alive=true;
        if(saved<0||!alive){slot=i;break;}
    }
    int basis=target.combo_decay;
    target.combo_attacks[slot]={serial+1,basis};
    target.combo_decay=min(300,target.combo_decay+m.v[ComboDecay]);
    int uses=target.move_uses[move]=min(1000,target.move_uses[move]+1);
    if(rules.repeat_after>0&&uses>=rules.repeat_after)
        target.repeat_gravity=min(300,target.repeat_gravity+rules.repeat_gravity_step);
    return basis;
}
bool Simulation::throw_invulnerable(const Fighter& f) const {
    return f.pair_recovery>0||f.landing_time>0||f.y>0||semi_airborne(f)||f.prejump_time>0||f.reaction!=Free||(!f.guard_break&&f.throw_grace>0)||(f.guarding&&!f.guard_break)||(f.stun>0&&!f.guarding);
}
void Simulation::land(Fighter& f) {
    if(f.y!=0||f.reaction==AirReel)emit_cue(LandCue,int(&f-world.players),-1,f.x,0,f.reaction==AirReel?3:0);
    if(f.reaction==AirReel&&f.bounce_ground>0) {
        f.y=1; f.vy=f.bounce_ground; f.bounce_ground=0; f.stun=max(f.stun,12); return;
    }
    if(f.move>=0&&(effective_move(f).v[ActionType]==3||effective_move(f).v[ActionType]==ShieldDive)&&f.reaction==Free) {
        f.y=f.vy=f.vx=0; f.age=effective_move(f).v[Startup]-1+effective_move(f).v[Active];
        f.landing_time=f.air_action=f.air_dash_used=f.air_jump_used=0; return;
    }
    if(f.reaction==Free&&!f.burst_time)
        f.landing_time=f.air_action?(f.move>=0?(extended(f)?max(rules.air_landing_frames,effective_move(f).v[LandingRecovery]):effective_move(f).v[LandingRecovery]):rules.air_landing_frames):rules.empty_landing_frames;
    f.coast_pending=f.coast_mode=0;
    f.air_action=f.air_dash_used=f.air_jump_used=f.dash=f.dash_pause=f.running=0;
    f.y=f.vy=0;
    const bool landing_super=f.move>=0&&f.reaction==Free&&is_super(moves[f.character][f.move])&&!moves[f.character][f.move].v[Air];
    if(!landing_super&&(f.move<0||f.variant!=2)) { f.move=-1; f.contact=f.hit_done=0; }
    else f.landing_time=0;
    if(f.reaction==AirReel) {
        f.vx=f.knockback_left=0;
        f.reaction=Downed; f.recovery_time=max(1,f.down_frames);
        f.stun=0; f.guarding=f.guard_break=f.block_reaction=0;
    }
}
void Simulation::reel_targets(const bool advances[2]) {
    for(int p=0;p<2;++p) {
        auto& f=world.players[p];
        if(f.reaction!=Reeled||!advances[p]) continue;
        auto& owner=world.players[1-p];
        if(f.pull_time<=0||f.pull_owner!=1-p||owner.reaction!=Free||(owner.stun>0&&!owner.guarding)) {
            f.pull_time=0; f.pull_owner=f.grab_owner=-1;
            f.reaction=f.y>0?AirReel:Free;
            continue;
        }
        int space=PUSH_PROFILES[f.character].half_width+PUSH_PROFILES[owner.character].half_width+f.pull_gap;
        int target_x=clamp_x(f,owner.x+owner.facing*space);
        f.x+=(target_x-f.x)/f.pull_time;
        f.y+=(owner.y-f.y)/f.pull_time;
        f.vy=0;
        if(--f.pull_time==0) {
            f.pull_owner=f.grab_owner=-1;
            f.reaction=f.y>0?AirReel:Free;
            f.vy=f.y>0?owner.vy:0;
            f.stun=max(f.stun,12);
        }
    }
}
void Simulation::trigger_line_pull(int p,int prior_stun,int prior_grace,bool new_contact) {
    auto& owner=world.players[p];auto& target=world.players[1-p];
    if(owner.move<0||owner.reaction!=Free||owner.stun||owner.hit_done) return;
    const auto& m=effective_move(owner);
    if(m.v[Mechanic]!=4||owner.age+1!=m.v[Startup]) return;
    owner.hit_done=1;
    const bool attached=target.tether_source&&target.tether_time>0;
    target.tether_source=target.tether_used=target.tether_time=0;
    if(!attached||world.pair.kind||(target.reaction!=Free&&target.reaction!=AirReel)
       ||target.grab_time||target.pair_recovery||abs(target.x-owner.x)>m.v[TetherRange]
       ||abs(target.y-owner.y)>m.v[TetherRange]) return;
    target.line_pull_time=m.v[TetherFrames];target.line_pull_gap=m.v[TetherGap];
    target.line_pull_side=target.x>=owner.x?1:-1;
    // Control already ticked this frame. Restore that one existing stun tick
    // before counting the first pull tick, including the last tick of blockstun.
    // A newly resolved projectile contact owns its own replacement stun value.
    if(prior_stun>0&&!new_contact) {target.stun=prior_stun;target.throw_grace=prior_grace;}
    target.line_pull_hold=target.stun>0||target.reaction==AirReel;
}
void Simulation::tick_line_pulls(const bool advances[2]) {
    for(int p=0;p<2;++p) {
        auto& target=world.players[p];const auto& owner=world.players[1-p];
        if(!target.line_pull_time)continue;
        if(owner.reaction!=Free||(owner.stun&&!owner.guarding)||world.pair.kind
           ||(target.reaction!=Free&&target.reaction!=AirReel)) {
            target.line_pull_time=target.line_pull_gap=target.line_pull_side=target.line_pull_hold=0;continue;
        }
        if(!advances[p])continue;
        const int space=max(target.line_pull_gap,PUSH_PROFILES[target.character].half_width+PUSH_PROFILES[owner.character].half_width);
        const int distance=max(0,(target.x-owner.x)*target.line_pull_side-space);
        target.x=clamp_x(target,target.x-target.line_pull_side*((distance+target.line_pull_time-1)/target.line_pull_time));
        // Add only displacement: keep inputs, attacks, dash/jump velocity, guard,
        // hit/block reaction and resource state. There is no release stun.
        if(--target.line_pull_time==0)target.line_pull_gap=target.line_pull_side=target.line_pull_hold=0;
    }
}
void Simulation::start_wall_break(int player,int move,int side) {
    if(world.wall_break_time) return;
    auto& victim=world.players[1-player];
    emit_cue(WallBreakCue,player,move,side<0?0:100000,victim.y+8000,4);
    victim.health=max(0,victim.health-rules.wall_break_damage);
    world.foreground_player=world.wall_break_actor=player;
    world.wall_break_side=side;
    world.wall_break_source=world.stage;
    world.wall_break_time=rules.wall_break_frames;
    for(int i=0;i<2;++i) {
        world.wall_break_x[i]=world.players[i].x;
        world.wall_break_y[i]=world.players[i].y;
    }
    victim.wall_side=side;
    victim.wall_time=victim.vx=victim.knockback_left=0;
}

bool Simulation::wall_finisher_running() const {
    const int kind=world.pair.kind;
    if(kind==SuperCapture||kind==AntiAirCapture||kind==GrapplerCapture||kind==CommandCapture) return true;
    for(const auto& f:world.players)
        if(f.grab_time>0&&f.move>=0&&moves[f.character][f.move].v[Category]==Throw&&moves[f.character][f.move].v[Motion]) return true;
    return false;
}

void Simulation::finish_near_wall(int player,int move) {
    const auto& victim=world.players[1-player];
    const int side=victim.x<ROUND_CENTER_X?-1:1;
    const int edge=clamp_x(victim,side<0?0:100000);
    if(abs(victim.x-edge)<=FINISHER_WALL_RANGE) start_wall_break(player,move,side);
}

void Simulation::finish_wall_break() {
    int actor=world.wall_break_actor, side=world.wall_break_side;
    for(int p=0;p<2;++p) {
        Fighter saved=world.players[p];
        Fighter& f=world.players[p];
        f=Fighter{};
        f.character=saved.character; f.simple=saved.simple;
        f.health=saved.health; f.momentum=saved.momentum; f.burst_charge=saved.burst_charge;
        f.positive_time=p==actor?rules.positive_frames:saved.positive_time;
        f.x=wall_restart_x(side,p==actor);
        f.facing=p==actor?side:-side;
        f.move=f.last_move=-1;
        f.pull_owner=f.grab_owner=-1;
        f.combo_proration=f.combo_scale=f.damage_scale=100; f.input_age=-1;
        clear_combo_physics(f);
        f.previous=f.raw=saved.raw; // A held transition input cannot become a fresh press.
        f.combo_display=saved.combo_display; f.combo_time=saved.combo_time;
        for(auto& h:f.history) { h.frame=-1000; h.direction=5; }
    }
    world.hitstop=0;
    world.stage=wall_destination(world.wall_break_source,side);
    world.wall_health[0]=world.wall_health[1]=rules.wall_threshold;
}

#include "burst.inc"

void Simulation::advance_vertical(Fighter& f) {
    bool dive=f.move>=0&&(effective_move(f).v[ActionType]==3||effective_move(f).v[ActionType]==ShieldDive)&&f.y>0&&f.reaction==Free;
    if(dive) f.vy=active(f)?effective_move(f).v[DiveSpeedY]:0;
    bool air_charge=f.move>=0&&effective_move(f).v[ActionType]==6&&!f.projectile_spawned&&f.reaction==Free;
    if(air_charge) f.vy=0;
    if(f.y>0&&!(f.line_pull_time&&f.line_pull_hold)&&!lifted_action(f)&&f.reaction!=WallSplat&&f.reaction!=Reeled&&f.reaction!=Captured&&f.reaction!=Crumpled&&!f.grab_time) {
        f.y+=f.vy;
        if(!dive&&!air_charge&&!(f.dash>0&&(f.dash_kind==HoverDash||f.dash_air))) f.vy-=mobility[f.character].v[Gravity]*gravity_percent(f)/100;
        if(f.y<=0) land(f);
    }
    else if(f.y<=0&&f.reaction==AirReel) land(f);
}

void Simulation::advance_attack(Fighter& f,const Move& m) {
    f.display_move=f.move;f.display_age=f.age+1;f.display_tick=world.frame;
    if(++f.age>=m.v[Startup]-1+m.v[Active]+m.v[Recovery]) {
        f.move=-1; f.contact=f.hit_done=f.carried_armor=f.armor_left=0;
    }
}

bool Simulation::knockout_holds_motion() const {
    return world.knockout_time>0 && !world.hitstop &&
        (KNOCKOUT_TICKS-world.knockout_time)%KNOCKOUT_STRIDE!=0;
}

void Simulation::knockout_followthrough() {
    // The result is settled. Only the move, recoil and landing already in progress advance.
    if(world.impact_time>0) --world.impact_time;
    if(world.hitstop>0) { --world.hitstop; return; }
    const int previous_order=world.players[0].x<=world.players[1].x?1:-1;
    for(auto& f:world.players) {
        f.raw &= Down;
        f.slow_held=0;
        f.display_move=-1;
        if(f.pair_recovery>0) --f.pair_recovery;
        if(f.stun>1) --f.stun;
        if(f.move<0 && f.reaction==Free && !f.stun && !f.y) {
            f.vx=0;
            ++f.idle_time;
        }
        move_horizontal(f,f.stun>0 && !f.guarding);
        advance_vertical(f);
        f.x=clamp_x(f,f.x);
        if(f.move>=0) advance_attack(f,effective_move(f));
    }
    resolve_push(previous_order,true);
    update_projectiles();
}

// Runs only after the finishing hit, its slow motion, and any paired/wall ending.
void Simulation::advance_victory() {
    Fighter& winner=world.players[world.winner];
    Fighter& loser=world.players[1-world.winner];
    if(world.victory_phase==BeforeVictory) {
        world.victory_phase=DefeatFall;
        world.foreground_player=world.winner;
        for(auto& f:world.players) {
            f.raw=f.previous=f.stun=f.guarding=f.faultless=f.block_reaction=0;
            f.grab_time=f.burst_time=f.dash=f.dash_pause=f.running=f.pair_recovery=0;
            f.display_move=f.move=-1;
            f.display_tick=-1;
            f.recovery_time=f.prejump_time=f.landing_time=0;
        }
        world.hitstop=world.impact_time=0;
        for(auto& q:world.projectiles) q.life=0;
        winner.reaction=Free;
        winner.facing=winner.x<=loser.x?1:-1;
        loser.facing=-winner.facing;
        if(loser.reaction!=Downed) {
            loser.reaction=AirReel;
            if(!loser.y) { loser.y=1; loser.vy=420; }
            loser.vx=winner.facing*clamp(abs(loser.vx),180,500);
        }
        if(loser.knockdown==NoKnockdown) loser.knockdown=SoftKnockdown;
    }
    if(world.victory_phase==DefeatFall) {
        for(auto& f:world.players) {
            if(f.y<=0) continue;
            f.x=clamp_x(f,f.x+clamp(f.vx,-650,650));
            f.y+=f.vy;
            f.vy-=max(32,mobility[f.character].v[Gravity]);
            if(f.y<=0) {
                f.y=f.vy=f.vx=0;
                if(&f==&loser) {
                    f.reaction=Downed;
                    emit_cue(LandCue,1-world.winner,-1,f.x,0,3);
                }
            }
        }
        ++world.victory_tick;
        if(!winner.y && !loser.y) {
            loser.reaction=Downed;
            world.victory_phase=DefeatHold;
            world.victory_tick=0;
        }
    } else if(world.victory_phase==DefeatHold && ++world.victory_tick>=DEFEAT_HOLD_TICKS) {
        world.victory_phase=VictoryAct;
        world.victory_tick=0;
    } else if(world.victory_phase==VictoryAct && ++world.victory_tick>=VICTORY_TICKS) {
        world.victory_phase=VictoryComplete;
    }
}

void Simulation::step(int raw0,int raw1,bool training) {
    const bool both_alive=world.players[0].health>0 && world.players[1].health>0;
    if(world.knockout_time>0) {
        cue_count=0;
        const bool hold=knockout_holds_motion();
        --world.knockout_time;
        // A display pose from the immediately preceding tick also spans its held frames.
        for(auto& f:world.players)
            if(f.display_tick==world.frame-1 && (hold||world.hitstop>0)) f.display_tick=world.frame;
        if(hold) { ++world.frame; return; }
        if(world.winner>=0) { knockout_followthrough(); ++world.frame; return; }
        // A lethal super or wall break still owns its authored ending.
        raw0=raw1=0;
    }
    if(world.winner>=0) {
        cue_count=0;
        if(world.winner<2) advance_victory();
        ++world.frame;
        return;
    }
    step_combat(raw0,raw1,training);
    if(!training && both_alive && (!world.players[0].health || !world.players[1].health)) {
        world.knockout_time=KNOCKOUT_TICKS;
        world.hitstop=min(world.hitstop,6);
    }
}

void Simulation::step_combat(int raw0,int raw1,bool training) {
    cue_count=0;
    // Cinematic presentation follows real simulation ticks, including the impact freeze.
    if(world.impact_time>0&&!world.super_time) --world.impact_time;
    int raw[2]={raw0&INPUT_MASK&~Simple,raw1&INPUT_MASK&~Simple};
    int bursts[2]={NoBurst,NoBurst};
    for(int p=0;p<2;++p) {
        Fighter& f=world.players[p];
        if(f.move<0&&!world.pair.kind&&(!extended(f)||(f.y==0&&!f.dash&&!f.prejump_time&&!f.pair_recovery&&f.reaction==Free&&!f.stun))) f.facing=f.x<=world.players[1-p].x?1:-1;
        f.raw=raw[p];
        Sample& h=f.history[world.frame%HISTORY];
        h={world.frame,direction(raw[p],f.facing),raw[p]&~f.previous,raw[p],0};
        if(burst_chord(f.raw)) {
            h.consumed |= P|K|S|Hs|D;
            if(!burst_chord(f.previous)) bursts[p]=burst_request(f);
        }
        // A backdash pressed during guard break cannot escape through the input buffer.
        if(f.guard_break&&f.stun>0&&h.direction%3==1) h.consumed|=Dash|Left|Right;
        f.previous=raw[p];
    }
    if((bursts[0]||bursts[1])&&burst_locked()) bursts[0]=bursts[1]=NoBurst;
    if(world.super_time>0) {
        if(--world.super_time==0)world.super_actor=-1;
        ++world.frame;return;
    }
    if(world.wall_break_time>0) {
        for(auto& q:world.projectiles) q.life=0;
        for(auto& f:world.players) f.history[world.frame%HISTORY].consumed=INPUT_MASK;
        // Reset combat during travel; the presentation retains captured departure positions until landing.
        if(--world.wall_break_time==rules.wall_break_frames/3) finish_wall_break();
        if(world.wall_break_time==0) {
            const auto& a=world.players[0]; const auto& b=world.players[1];
            if(!training&&(world.remaining<=0||a.health==0||b.health==0))
                world.winner=a.health==b.health?2:a.health>b.health?0:1;
            // The receiver already landed during the wall flight.
            const int receiver=1-world.wall_break_actor;
            if(world.winner==world.wall_break_actor) {
                world.players[receiver].reaction=Downed;
                world.players[receiver].knockdown=SoftKnockdown;
            }
        }
        ++world.frame;
        return;
    }
    for(auto& f:world.players) update_faultless(f);
    if(world.hitstop>0) {
        start_bursts(bursts);
        for(auto& f:world.players) {
            pay_faultless(f);
            if(f.move<0&&f.display_move>=0) f.display_tick=world.frame;
            if(!world.pair.kind&&f.move>=0&&f.contact&&f.reaction==Free&&!f.stun) {
                if(f.cancel_freeze_start<0||f.cancel_freeze_end!=world.frame-1) f.cancel_freeze_start=world.frame;
                f.cancel_freeze_end=world.frame;
            }
        }
        --world.hitstop;
        ++world.frame;
        return;
    }
    const bool locked_super=world.pair.kind==SuperCapture||world.pair.kind==AntiAirCapture;
    if(!locked_super)tick_statuses();
    if(world.pair.kind) {
        if(locked_super)for(auto& f:world.players)f.history[world.frame%HISTORY].consumed=INPUT_MASK;
        else update_projectiles();
        tick_pair();
        if(!training&&!locked_super)world.remaining=max(0,world.remaining-1);
        if(!training&&!wall_finisher_running()&&!world.wall_break_time&&(world.remaining<=0||world.players[0].health==0||world.players[1].health==0)) {
            world.winner=world.players[0].health==world.players[1].health?2:world.players[0].health>world.players[1].health?0:1;
            clear_owned_status(0);clear_owned_status(1);world.pair={};
        }
        ++world.frame;return;
    }
    bool advances[2]={true,true};
    for(int p=0;p<2;++p) {
        auto& f=world.players[p];
        f.slow_held=0;
        if(f.slow_time>0) {
            advances[p]=f.slow_phase!=0;
            f.slow_held=!advances[p];
            f.slow_phase^=1;
            if(--f.slow_time==0) f.slow_phase=0;
        }
    }
    const int prior_stun[2]={world.players[0].stun,world.players[1].stun};
    const int prior_guard[2]={world.players[0].guarding,world.players[1].guarding};
    const int prior_reaction[2]={world.players[0].reaction,world.players[1].reaction};
    const int prior_landing[2]={world.players[0].landing_time,world.players[1].landing_time};
    const int prior_pair_lock[2]={world.players[0].pair_recovery,world.players[1].pair_recovery};
    const int prior_contacts[2]={world.players[0].contact_count,world.players[1].contact_count};
    const int prior_grace[2]={world.players[0].throw_grace,world.players[1].throw_grace};
    const bool prior_combo[2]={
        (prior_stun[0]>0&&!prior_guard[0])||world.players[0].reaction==AirReel||world.players[0].reaction==WallSplat||world.players[0].reaction==Reeled||world.players[0].reaction==Crumpled,
        (prior_stun[1]>0&&!prior_guard[1])||world.players[1].reaction==AirReel||world.players[1].reaction==WallSplat||world.players[1].reaction==Reeled||world.players[1].reaction==Crumpled};
    const int prior_x[2]={world.players[0].x,world.players[1].x};
    const int previous_order=prior_x[0]<=prior_x[1]?1:-1;
    const bool prior_overlap=vertical_overlap(push_box(world.players[0]),push_box(world.players[1]));
    int moved[2]={0,0};
    bool rolled[2]={false,false};
    for(int p=0;p<2;++p) {
        auto& f=world.players[p];
        // Feedback clocks are fixed-tick state: pause, hitstop and rollback all agree.
        if(f.hit_notice_time>0) --f.hit_notice_time;
        if(f.reversal_time>0) --f.reversal_time;
        if(f.combo_display>0) f.combo_age=min(1000,f.combo_age+1);
        if(prior_combo[1-p]) {
            if(f.combo>=2) f.combo_time=COMBO_HOLD;
        }
        else {
            f.combo=0;
            if(f.combo_time>0) --f.combo_time;
        }
        // Inputs still sample at 60 Hz; only this fighter's action/reaction clock slows.
        if(!advances[p]) {pay_faultless(f);if(f.move<0&&f.display_move>=0)f.display_tick=world.frame;continue;}
        if(!prior_combo[p]&&f.reaction==Free&&!f.grab_time) {
            f.combo_received=f.repeat_gravity=0;
            clear_combo_physics(f);
            f.combo_proration=f.combo_scale=100;
            for(auto& uses:f.move_uses) uses=0;
        }
        if(f.positive_time>0) {
            // Passive bonus is a fixed amount, not multiplied by its own gain multiplier.
            if(!f.faultless) f.momentum=min(MOMENTUM_MAX,f.momentum+rules.positive_regen);
        }
        if(f.carry_time>0) --f.carry_time;
        f.teleported=0;
        f.display_move=-1;
        if(!f.burst_time&&!bursts[p]) control(f,rolled[p]);
        pay_faultless(f);
        if(f.move>=0&&f.age+1==effective_move(f).v[Startup]) {
            const auto m=effective_move(f);
            if(m.v[Category]!=Throw&&m.v[ActionType]!=1&&m.v[ActionType]!=ShieldStance&&m.v[ActionType]!=RushBrake&&m.v[Mechanic]!=4&&m.v[Mechanic]!=5)
                emit_cue(SwingCue,p,f.move,f.x,f.y+8000,m.v[AttackLevel]);
        }
        if(f.move<0&&!f.stun&&f.reaction==Free) f.idle_time=(f.idle_time+1)%1000000;
        spawn_projectile(f);
        move_horizontal(f,prior_stun[p]>0&&!prior_guard[p]);
        if(f.move<0&&!f.teleported&&!prior_stun[p]&&f.reaction==Free&&!faultless_requested(f)) moved[p]=max(0,(f.x-prior_x[p])*f.facing);
        advance_vertical(f);
        f.x=clamp_x(f,f.x);
    }
    for(int p=0;p<2;++p) {
        auto& f=world.players[p];const auto& other=world.players[1-p];
        if(extended(f)&&f.move>=0&&extension(f)[XContactKind]==CommandCapture&&(other.y>0||other.prejump_time))f.capture_failed=1;
    }
    // Both opponents have selected their commands. A same-tick super or grab owns its lockout.
    start_bursts(bursts);
    for(int p=0;p<2;++p) {
        auto& f=world.players[p];
        if(f.burst_time && f.age+1==BURST_STARTUP) burst_pulse(p);
    }
    for(int p=0;p<2;++p) tick_burst_push(p);
    tick_grabs(advances);
    Fighter& a=world.players[0]; Fighter& b=world.players[1];
    for(int p=0;p<2;++p) if(advances[p]&&world.players[p].move>=0) trigger_tether(world.players[p]);
    reel_targets(advances);
    const bool preserve_order=prior_overlap&&!rolled[0]&&!rolled[1];
    if(a.reaction!=Captured&&b.reaction!=Captured) {
        if(rolled[0]!=rolled[1]&&!world.pair.kind) {
            const int p=rolled[1]?1:0;
            auto& f=world.players[p];
            if(f.stance&&!f.stun&&f.reaction==Free) make_dempsey_room(f,world.players[1-p]);
        }
        resolve_push(previous_order,preserve_order&&!a.teleported&&!b.teleported);
    }
    // Only actual voluntary approach earns movement meter: no wall/pushbox or knockback farming.
    for(int p=0;p<2;++p) {
        auto& f=world.players[p];
        int distance=min(moved[p],max(0,(f.x-prior_x[p])*f.facing));
        if(distance>0) {
            int amount=distance*rules.move_gain+f.movement_remainder;
            gain_momentum(f,amount/100);
            f.movement_remainder=amount%100;
        }
        // A blocked run cannot bank speed against a wall or another body.
        if(advances[p]&&!prior_stun[p]&&!f.stun&&f.reaction==Free&&f.move<0&&f.y==0&&f.vx&&(f.x-prior_x[p])*f.vx<=0) f.vx=f.carry_vx=f.carry_time=0;
    }
    int captures[2]={0,0};Move capture_payload[2]{};
    int hits[2]={-1,-1}, contacts[2]={NoContact,NoContact};
    bool blocked[2]={false,false};
    for(int p=0;p<2;++p) {
        Fighter& f=world.players[p]; Fighter& other=world.players[1-p];
        if(burst_invulnerable(other)) continue;
        if(f.move>=0&&(effective_move(f).v[Mechanic]==4||effective_move(f).v[Mechanic]==5)) continue;
        if(advances[p]&&active(f)&&!f.hit_done&&!prior_pair_lock[p]) {
            const auto m=effective_move(f);
            int kind=extended(f)?extension(f)[XContactKind]:0;
            if(m.v[ActionType]==GrapplerGrab)kind=GrapplerCapture;
            if(m.v[ActionType]==AntiAirSuper)kind=AntiAirCapture;
            if(!kind&&m.v[Category]==Throw&&!m.v[Air])kind=(m.v[Motion]||f.variant==2||m.v[StanceRequired]==2)?5:LegacyCapture;
            if(kind&&capture_eligible(f,other,kind)&&
               (kind==WoundCapture||kind==AntiAirCapture||((!prior_stun[1-p]||(kind!=CommandCapture&&other.guard_break&&other.guarding))&&!prior_landing[1-p]&&!prior_pair_lock[1-p]&&(!prior_grace[1-p]||other.guard_break)))) {
                captures[p]=kind;capture_payload[p]=m;
            }
            if(kind)continue;
        }
        if(prior_pair_lock[p]||f.grab_time||f.reaction==Captured||other.grab_time||other.reaction==Captured||other.reaction==Downed||other.reaction==Waking
            ||prior_reaction[1-p]==Downed||prior_reaction[1-p]==Waking) continue;
        bool throwing=f.move>=0&&effective_move(f).v[Category]==Throw;
        bool connects=false;
        bool spent=f.move>=0&&(move_hit[f.character][f.move].multi
            ? (f.hit_groups&hit_bit(f,1))!=0 : f.hit_done!=0);
        if(advances[p]&&active(f)&&!spent&&f.variant!=1) {
            if(throwing) {
                int separation=PUSH_PROFILES[f.character].half_width+PUSH_PROFILES[other.character].half_width;
                const auto& tm=effective_move(f);
                if(tm.v[Air]&&f.y>0) connects=other.y>0&&other.reaction==Free&&!other.stun&&!other.throw_grace
                    &&abs(other.y-f.y)<7000&&abs(other.x-f.x)<=separation+tm.v[ThrowRange];
                else connects=(f.y==0||(f.variant==2&&f.y<=8000))&&!throw_invulnerable(other)&&!(prior_stun[1-p]>0&&!prior_guard[1-p])
                    &&(other.x-f.x)*f.facing>=0&&abs(other.x-f.x)<=separation+tm.v[ThrowRange];
            } else if(!effective_move(f).v[ProjectileKind]||effective_move(f).v[ProjectileMelee]) connects=overlaps(f,other);
        }
        // Shark's upward hook is an aerial catch, even when its near spear
        // segments overlap a tall grounded body. Prejump/landing also whiff.
        if(connects&&f.character==4&&f.move==HOOK_GROUND&&other.y<=0) connects=false;
        if(connects&&semi_airborne(other)&&effective_move(f).v[HitLevel]==1) connects=false;
        if(connects) {
            hits[p]=f.move; blocked[p]=blocks(f,other,prior_stun[1-p]>0,prior_landing[1-p]>0||prior_pair_lock[1-p]>0);
            contacts[p]=blocked[p]?Blocked:NormalHit;
            if(!blocked[p]&&other.move>=0&&prior_stun[1-p]==0) {
                const Move interrupted=effective_move(other);
                int tick=other.age+(advances[1-p]?1:0);
                int phase=tick<interrupted.v[Startup]?1:tick<interrupted.v[Startup]+interrupted.v[Active]?2:4;
                contacts[p]=throwing?PunishHit:(interrupted.v[CounterVulnerable]&phase)?CounterHit:phase==4?PunishHit:NormalHit;
            }
            else if(!blocked[p]&&(other.burst_time||other.landing_time||prior_landing[1-p])) contacts[p]=PunishHit;
        }
    }
    // Simultaneous throws clash. A simultaneous strike beats a throw; no player-index bias.
    if(hits[0]>=0&&hits[1]>=0) {
        bool t0=effective_move(a).v[Category]==Throw;
        bool t1=effective_move(b).v[Category]==Throw;
        if(t0) { hits[0]=-1; a.hit_done=1; }
        if(t1) { hits[1]=-1; b.hit_done=1; }
    }
    Move contact_moves[2]{};
    Fighter contact_fighters[2]={a,b};
    for(int p=0;p<2;++p) if(hits[p]>=0) contact_moves[p]=effective_move(world.players[p]);
    // Detect both hits AND their classifications before changing either fighter.
    // Clear interrupted combo displays before applying either side of a trade.
    for(int p=0;p<2;++p) if(hits[p]>=0&&!blocked[p]) {
        auto& defender=world.players[1-p];
        defender.combo=defender.combo_display=defender.combo_time=defender.combo_age=0;
    }
    // A confirmed cinematic takes ownership before any simultaneous ordinary
    // strike. Two cinematic strikes clash symmetrically instead of P1 winning.
    if(hits[0]>=0&&hits[1]>=0&&!blocked[0]&&!blocked[1]
       &&contact_moves[0].v[ActionType]==SuperStrike&&contact_moves[1].v[ActionType]==SuperStrike) {
        a.hit_done=b.hit_done=1;hits[0]=hits[1]=-1;
        world.hitstop=max(world.hitstop,12);
        emit_cue(ClashCue,0,a.move,(a.x+b.x)/2,8000,4);
    }
    int first=hits[1]>=0&&!blocked[1]&&contact_moves[1].v[ActionType]==SuperStrike?1:0;
    for(int turn=0;turn<2;++turn) { const int p=(first+turn)%2;if(hits[p]<0)continue;
        Fighter& f=world.players[p];
        Move m=contact_moves[p];
        // Copy before applying a trade: interruptions may replace the opponent's move.
        Fighter contact_fighter=contact_fighters[p];
        const auto* key=hit_key(contact_fighter,1);
        if(key) {
            if(key->damage>=0) m.v[Damage]=key->damage;
            if(key->hitstun>=0) m.v[Hitstun]=key->hitstun;
            if(key->blockstun>=0) m.v[Blockstun]=key->blockstun;
            if(key->hitstop>=0) m.v[Hitstop]=key->hitstop;
        }
        f.hit_groups|=hit_bit(contact_fighter,1);
        f.hit_done=f.contact=1;
        const ContactSample visual=contact_sample(contact_fighter,contact_fighters[1-p],m);
        apply_contact(p,hits[p],m,contacts[p],prior_combo[1-p],prior_reaction[1-p],f.facing,false,-1,-1,-1,&visual);
    }
    update_projectiles();
    // A line pull resolves after simultaneous strikes, so hitting its owner
    // stops it regardless of player index. It creates no strike/counter event.
    for(int p=0;p<2;++p) if(advances[p])
        trigger_line_pull(p,prior_stun[1-p],prior_grace[1-p],world.players[p].contact_count!=prior_contacts[p]);
    tick_line_pulls(advances);
    const bool strike_connected=hits[0]>=0||hits[1]>=0||a.contact_count!=prior_contacts[0]||b.contact_count!=prior_contacts[1];
    if(!strike_connected) {
        if(captures[0]&&captures[1]&&captures[0]!=WoundCapture&&captures[1]!=WoundCapture)tech_pair();
        else for(int p=0;p<2;++p) if(captures[p]) {
            if(captures[p]==5) {auto& f=world.players[p];f.hit_done=f.contact=1;apply_contact(p,f.move,capture_payload[p],NormalHit,false,Free,f.facing,false);}
            else start_pair(p,captures[p],capture_payload[p]);
            break;
        }
    }
    for(int p=0;p<2;++p) if(advances[p]&&prior_grace[p]>0&&world.players[p].throw_grace>0&&!prior_pair_lock[p]&&world.players[p].reaction==Free&&!prior_stun[p]&&!prior_landing[p]) --world.players[p].throw_grace;
    for(int p=0;p<2;++p) if(advances[p]&&world.players[p].move>=0) {
        auto& f=world.players[p];
        const Move& m=effective_move(f);
        if(f.grab_time>0) continue;
        if(m.v[ActionType]==ShieldStance&&(f.raw&D)&&active(f))continue;
        if(m.v[ActionType]==1&&(f.raw&f.guard_button)&&f.age>=m.v[Startup]-1&&f.age<m.v[Startup]-1+m.v[Active]) continue;
        if(m.v[ActionType]==3&&f.y>0&&active(f)) { f.age=m.v[Startup]; continue; }
        if(extended(f)&&f.contact&&f.contact_count==prior_contacts[p])++f.contact_ticks;
        advance_attack(f,m);
    }
    if(a.reaction!=Captured&&b.reaction!=Captured)
        resolve_push(previous_order,preserve_order&&!a.teleported&&!b.teleported&&!(hits[0]==BACK_THROW||hits[1]==BACK_THROW||hits[0]==AIR_BACK_THROW||hits[1]==AIR_BACK_THROW));
    for(int p=0;p<2;++p) {
        auto& f=world.players[p];
        const int other_x=world.players[1-p].x;
        if(rolled[p]&&f.stance&&f.move<0&&f.x!=other_x) {
            f.facing=f.x<other_x?1:-1;
            if(!f.dash) plant_crossed_step(f);
        }
    }
    tick_drive_resources();
    for(int p=0;p<2;++p) if(advances[p]&&world.players[p].positive_time>0) --world.players[p].positive_time;
    for(int p=0;p<2;++p) {
        auto& f=world.players[p];if(!extended(f)||!advances[p]||f.move>=0||f.y>0||f.reaction!=Free||prior_stun[p]||f.dash)continue;
        const int stride=character_extensions[f.character].v[f.running?CRunStride:CWalkStride];
        f.gait_distance+=abs(f.x-prior_x[p]);
        while(f.gait_distance>=stride){f.gait_distance-=stride;f.gait_phase=(f.gait_phase+1)%8;}
    }
    if(!training&&world.pair.kind!=SuperCapture&&world.pair.kind!=AntiAirCapture)world.remaining=max(0,world.remaining-1);
    if(!training&&!wall_finisher_running()&&world.wall_break_time==0&&(world.remaining<=0||a.health==0||b.health==0))
        world.winner=a.health==b.health?2:a.health>b.health?0:1;
    for(auto& f:world.players) {
        if(f.burst_time>0) {
            f.age=min(f.age+1,BURST_STARTUP+BURST_BLOCK_RECOVERY);
            if(!(f.burst_air_blocked && f.y>0) && --f.burst_time==0) {
                f.burst_kind=NoBurst; f.burst_air_blocked=f.age=0;
            }
        } else f.burst_charge=min(BURST_MAX,f.burst_charge+1);
        if((!f.stun&&f.reaction==Free)||f.reaction==Downed||f.reaction==Waking) f.burst_contact_lock=0;
    }
    if(world.winner>=0){clear_owned_status(0);clear_owned_status(1);}
    ++world.frame;
}

int Simulation::mobility_or(const Fighter& f,int field,int fallback) const {
    int value=mobility[f.character].v[field]; return value<0?fallback:value;
}
void Simulation::start_dash(Fighter& f,bool backwards,bool normal_cancel) {
    const auto& m=mobility[f.character];
    f.coast_pending=f.coast_mode=0;
    f.dash_air=f.y>0;
    f.dash_speed=voluntary_speed(f,m.v[f.dash_air?(backwards?AirBackdashSpeed:AirDashSpeed):(backwards?BackSpeed:StepSpeed)],f.dash_air);
    f.dash_backwards=backwards;
    f.dash_pause=f.dash_air?m.v[backwards?AirBackdashPauseFrames:AirDashPauseFrames]:0;
    if(normal_cancel) f.dash_pause=(f.dash_pause+1)/2;
    f.dash_kind=m.v[f.dash_air?(backwards?AirBackdashStyle:AirDashStyle):(backwards?BackStyle:ForwardStyle)];
    f.dash_direction=f.facing*(backwards?-1:1); f.dash_age=0;
    f.running=!f.dash_air&&f.dash_kind==ForwardRun;
    f.dash=f.running?0:m.v[f.dash_air?(backwards?AirBackdashFrames:AirDashFrames):(backwards?BackFrames:StepFrames)];
    if(dempsey_step(f)) f.dash+=(f.dash+3)/4;
    if(f.dash_kind==Teleport) f.dash=max(f.dash,f.dash_air?2:m.v[TeleportStartup]+1);
    if(f.dash_air) {
        ++f.air_dash_used; f.air_action=1;
        f.vx=f.vy=f.carry_vx=f.carry_time=f.knockback_left=0;
        if(!f.dash_pause&&f.dash_kind!=Teleport) f.vx=f.dash_direction*f.dash_speed;
        return;
    }
    if(f.dash_kind==HoverDash&&!f.dash_air) { f.y=1; f.vy=0; }
    if(f.dash_kind==Teleport) f.vx=f.carry_vx=f.carry_time=0;
    else if(!f.running) f.vx=f.dash_direction*f.dash_speed;
}
void Simulation::tick_dash(Fighter& f) {
    const auto& m=mobility[f.character];
    if(f.dash_pause>0) {
        --f.dash_pause;
        f.vx=f.vy=f.carry_vx=f.carry_time=0;
        return; // The burst's duration and age do not advance during the pause.
    }
    ++f.dash_age;
    if(f.dash_kind==Teleport) {
        f.vx=0; f.vy=0;
        if(f.dash_age==(f.dash_air?1:m.v[TeleportStartup])) {
            bool backwards=f.dash_air?f.dash_backwards:f.dash_direction!=f.facing;
            f.x=clamp_x(f,f.x+f.dash_direction*m.v[backwards?BackTeleportDistance:TeleportDistance]);
            f.teleported=1;
        }
    } else if(dempsey_step(f)) {
        const int duration=f.dash_age-1+f.dash;
        const int distance=dempsey_distance(f,m);
        f.vx=f.dash_direction*(dempsey_travel(distance,f.dash_age,duration)-dempsey_travel(distance,f.dash_age-1,duration));
    } else if(f.dash_kind==HoverDash) {
        f.vy=0;
        if(!f.dash_air) f.y=min(m.v[HoverHeight],f.y+m.v[HoverRiseSpeed]);
    } else if(f.dash_air) f.vy=0;
    --f.dash;
    if(f.dash_air&&!f.dash) f.coast_pending=1;
}
void Simulation::spawn_projectile(Fighter& f) {
    if(f.move<0||f.projectile_spawned||f.stun||f.reaction!=Free) return;
    const auto& m=effective_move(f);
    int at=max(startup_minimum(m),m.v[ProjectileSpawnFrame]?m.v[ProjectileSpawnFrame]:m.v[Startup]);
    if(!m.v[ProjectileKind]||m.v[Mechanic]==4||m.v[Mechanic]==5||m.v[Category]==Throw||f.age+1!=at) return;
    f.projectile_spawned=1;
    if(m.v[ActionType]==6) { f.vx=f.facing*m.v[DiveSpeedX]; f.vy=m.v[DiveSpeedY]; }
    int owner=&f==&world.players[0]?0:1,owned=0;
    for(const auto& q:world.projectiles) if(q.life&&q.owner==owner) ++owned;
    if(owned>=MAX_PROJECTILES/2) return; // Fixed, symmetric budget; no allocation in rollback.
    for(auto& q:world.projectiles) if(!q.life) {
        int offset=m.v[ProjectileOffsetX];
        if(m.v[ActionType]==SuperField) {
            const int forward=f.facing>0?Right:Left,back=f.facing>0?Left:Right;
            offset=(f.raw&back)&&!(f.raw&forward)?15000:(f.raw&forward)&&!(f.raw&back)?35000:25000;
        }
        // Commit the wave on frame seven. Its lifetime includes the harmless tell.
        const int delay=m.v[ActionType]==Tidebreak?max(0,m.v[Startup]-at):0;
        q={m.v[ProjectileLife]+delay+(m.v[ActionType]==Tidebreak),owner,f.character,f.move,f.attack_serial,
           f.x+f.facing*offset,f.y+m.v[ProjectileOffsetY],
           m.v[ProjectileKind]==1?f.facing*m.v[ProjectileSpeedX]:0,
           m.v[ProjectileKind]==1?m.v[ProjectileSpeedY]:0,f.facing,
           m.v[ProjectileHits],m.v[ActionType]==SuperWave?18:0,m.v[ProjectileDurability]};
        break;
    }
}
// Swept AABB in fixed-point time. Fast/thin shots cannot tunnel through a body
// or one another; relative motion also keeps diagonal clashes honest.
static bool swept_point(int x0,int y0,int x1,int y1,const Box& b,long long* contact_time=nullptr) {
    long long enter=0,leave=1000000;
    const int starts[]={x0,y0},deltas[]={x1-x0,y1-y0},lo[]={b.left,b.bottom},hi[]={b.right,b.top};
    for(int axis=0;axis<2;++axis) {
        if(!deltas[axis]) { if(starts[axis]<lo[axis]||starts[axis]>hi[axis]) return false; continue; }
        long long a=static_cast<long long>(lo[axis]-starts[axis])*1000000;
        long long z=static_cast<long long>(hi[axis]-starts[axis])*1000000,d=deltas[axis];
        if(d<0) { long long t=a; a=-z; z=-t; d=-d; }
        long long first=a/d+(a>0&&a%d?1:0),last=z/d-(z<0&&z%d?1:0);
        if(first>enter) enter=first;
        if(last<leave) leave=last;
        if(enter>leave) return false;
    }
    if(contact_time)*contact_time=enter;
    return enter<=leave;
}
void Simulation::update_projectiles() {
    if(world.wall_break_time) return;
    int old_x[MAX_PROJECTILES],old_y[MAX_PROJECTILES];
    for(int i=0;i<MAX_PROJECTILES;++i) { old_x[i]=world.projectiles[i].x; old_y[i]=world.projectiles[i].y; }
    // Projectiles run on the world clock, freezing with hitstop. Stationary traps
    // ignore velocity and gravity even when those fields retain previous edits.
    for(int i=0;i<MAX_PROJECTILES;++i) {
        auto& q=world.projectiles[i];
        if(!q.life) continue;
        const auto& m=moves[q.character][q.move]; const auto& owner=world.players[q.owner];
        if((!m.v[ProjectilePersist]&&((owner.stun&&!owner.guarding)||(owner.reaction!=Free&&owner.reaction!=Captured&&!world.pair.kind)))||world.wall_break_time) { q.life=0; continue; }
        if(q.cooldown) --q.cooldown;
        if(m.v[ActionType]==Tidebreak) {
            const int age=tidebreak_age(q,m);
            if(age>=m.v[ProjectileLife]) { q.life=0; continue; }
            if(age>0 && age%WAVE_PHASE_TICKS==0) {
                q.x+=q.vx*WAVE_PHASE_TICKS;
                old_x[i]=q.x; // Discrete crests have no hitbox between centers.
            }
        } else if(m.v[ProjectileKind]==1) { q.x+=q.vx; q.y+=q.vy; q.vy=clamp(q.vy-m.v[ProjectileGravity],-10000,10000); }
        if(q.x< -30000||q.x>130000||q.y< -30000||q.y>100000) q.life=0;
    }
    if(world.winner>=0) {
        // Already airborne effects finish their travel without scoring another contact.
        for(auto& q:world.projectiles) if(q.life>0) --q.life;
        return;
    }
    // Opposing projectiles exchange durability simultaneously on each collision.
    for(int i=0;i<MAX_PROJECTILES;++i) for(int j=i+1;j<MAX_PROJECTILES;++j) {
        auto& a=world.projectiles[i]; auto& b=world.projectiles[j];
        if(!a.life||!b.life||a.owner==b.owner) continue;
        const auto& ma=moves[a.character][a.move]; const auto& mb=moves[b.character][b.move];
        if((ma.v[ActionType]==Tidebreak&&tidebreak_age(a,ma)<0)||
           (mb.v[ActionType]==Tidebreak&&tidebreak_age(b,mb)<0)) continue;
        int width=(ma.v[ProjectileWidth]+mb.v[ProjectileWidth])/2-1,height=(ma.v[ProjectileHeight]+mb.v[ProjectileHeight])/2-1;
        if(swept_point(old_x[i]-old_x[j],old_y[i]-old_y[j],a.x-b.x,a.y-b.y,{-width,-height,width,height})) {
            emit_cue(ClashCue,a.owner,a.move,(a.x+b.x)/2,(a.y+b.y)/2,2,1,a.serial);
            int da=a.durability,db=b.durability;
            a.durability=max(0,da-db); b.durability=max(0,db-da);
            if(!a.durability) a.life=0;
            if(!b.durability) b.life=0;
        }
    }
    int contacts[MAX_PROJECTILES]={}; bool combos[MAX_PROJECTILES]={}; int reactions[MAX_PROJECTILES]={};
    ContactSample visuals[MAX_PROJECTILES]={};
    for(int i=0;i<MAX_PROJECTILES;++i) {
        auto& q=world.projectiles[i]; if(!q.life||q.cooldown) continue;
        auto& defender=world.players[1-q.owner]; const auto& m=moves[q.character][q.move];
        if(m.v[ActionType]==Tidebreak&&tidebreak_age(q,m)<0) continue;
        if(burst_invulnerable(defender)||defender.reaction==Downed||defender.reaction==Waking||defender.reaction==Captured||defender.grab_time
            ||(semi_airborne(defender)&&m.v[HitLevel]==1)) continue;
        bool hit=false;
        long long first=1000001;int nearest=2147483647;
        for(int b=0;b<hurt_count(defender,defender.slow_held?0:1);++b) {
            Box target=hurt_box(defender,b,defender.slow_held?0:1);
            const Box body=target;
            target.left-=(m.v[ProjectileWidth]+1)/2-1; target.right+=m.v[ProjectileWidth]/2-1;
            target.bottom-=(m.v[ProjectileHeight]+1)/2-1; target.top+=m.v[ProjectileHeight]/2-1;
            long long arrival=0;
            if(swept_point(old_x[i],old_y[i],q.x,q.y,target,&arrival)) {
                hit=true;
                const int x=old_x[i]+static_cast<int>((q.x-old_x[i])*arrival/1000000);
                const int y=old_y[i]+static_cast<int>((q.y-old_y[i])*arrival/1000000);
                const int cy=clamp(y,body.bottom,body.top),distance=abs(cy-y);
                const bool legs=arrival<first?hurt_region(defender,b,defender.slow_held?0:1)==LegsHurt
                    :visuals[i].legs||(arrival==first&&hurt_region(defender,b,defender.slow_held?0:1)==LegsHurt);
                visuals[i].legs=legs;
                if(arrival<first||(arrival==first&&distance<nearest)) {
                    first=arrival;nearest=distance;
                    visuals[i]={clamp(x,body.left,body.right),cy,CueProjectile|region_flags(hurt_region(defender,b,defender.slow_held?0:1))|(defender.y>0?CueAirborne:0),legs};
                }
            }
        }
        if(!hit) continue;
        Fighter source=world.players[q.owner]; source.move=q.move; source.x=old_x[i]; source.y=q.y; source.facing=q.facing;
        // A cloud can overlap the defender's center. Guard away from its caster,
        // so an equal-X placement never turns a blockable field into a cross-up.
        if(m.v[ActionType]==SuperField)source.x=world.players[q.owner].x;
        bool blocked=blocks(source,defender,defender.stun>0,defender.landing_time>0);
        contacts[i]=blocked?Blocked:NormalHit;
        if(!blocked&&defender.move>=0&&!defender.stun) {
            const auto& target=moves[defender.character][defender.move];
            int tick=defender.age+(defender.slow_held?0:1);
            int phase=tick<target.v[Startup]?1:tick<target.v[Startup]+target.v[Active]?2:4;
            contacts[i]=(target.v[CounterVulnerable]&phase)?CounterHit:phase==4?PunishHit:NormalHit;
        } else if(!blocked&&(defender.burst_time||defender.landing_time)) contacts[i]=PunishHit;
        combos[i]=(defender.stun&&!defender.guarding)||defender.reaction==AirReel||defender.reaction==WallSplat||defender.reaction==Reeled;
        reactions[i]=defender.reaction;
    }
    bool hit_this_tick[2]={false,false};
    for(int i=0;i<MAX_PROJECTILES&&!world.wall_break_time;++i) {
        auto& q=world.projectiles[i]; if(!q.life) continue;
        if(contacts[i]) {
            auto& owner=world.players[q.owner]; auto& defender=world.players[1-q.owner];
            if(contacts[i]!=Blocked) defender.combo=defender.combo_display=defender.combo_time=defender.combo_age=0;
            if(owner.move==q.move&&owner.attack_serial==q.serial) owner.contact=1;
            Move m=moves[q.character][q.move]; m.v[Category]=Special; m.v[PullFrames]=0;
            if(m.v[ActionType]==Tidebreak) {
                const int phase=min(4,tidebreak_age(q,m)/WAVE_PHASE_TICKS);
                m.v[Damage]=m.v[Damage]*(8-phase)/8;
            }
            const bool last_pulse=is_super(m)&&(q.hits==1||q.life<=max(1,m.v[ProjectileRehit]));
            const bool landed=apply_contact(q.owner,q.move,m,contacts[i],combos[i]||hit_this_tick[1-q.owner],reactions[i],q.facing,true,q.serial,q.x,q.y,&visuals[i],last_pulse);
            q.finisher_hit=is_super(m)&&landed;
            if(contacts[i]!=Blocked) hit_this_tick[1-q.owner]=true;
            q.cooldown=m.v[ProjectileRehit];
            if(--q.hits<=0) q.life=0;
        }
        // The gas field can expire with unused pulses. Only a confirmed,
        // naturally completed projectile owns a finish. Clashes and interrupts discard it.
        if(q.life&&--q.life==0&&q.finisher_hit&&!world.pair.kind&&world.players[1-q.owner].reaction!=Captured)
            finish_near_wall(q.owner,q.move);
    }
}

void Simulation::tick_grabs(const bool advances[2]) {
    for(int p=0;p<2;++p) {
        auto& f=world.players[p]; auto& other=world.players[1-p];
        if(other.reaction!=Captured||other.grab_owner!=p) { f.grab_time=f.legacy_throw_gate_paid=0; continue; }
        if(f.move<0||f.stun||f.reaction!=Free) { other.reaction=Free; other.grab_owner=-1; f.grab_time=0; continue; }
        if(!advances[p]) {pay_faultless(f);if(f.move<0&&f.display_move>=0)f.display_tick=world.frame;continue;}
        const auto& m=moves[f.character][f.move];
        other.x=clamp_x(other,f.x+f.facing*6000); other.y=f.y; other.vy=0;
        if(--f.grab_time<=0) {
            int move=f.move; Move finish=m; finish.v[GrabFrames]=0;
            if(f.legacy_throw_gate_paid)finish.v[Hitstop]=0;
            f.legacy_throw_gate_paid=0;
            other.reaction=Free; other.grab_owner=-1;
            apply_contact(p,move,finish,NormalHit,false,Free,f.facing,false);
            f.age=m.v[Startup]-1+m.v[Active]-1;
        }
    }
}
bool Simulation::apply_contact(int p,int move,Move m,int contact,bool prior_combo,int prior_reaction,int facing,bool projectile,int serial,int impact_x,int impact_y,const ContactSample* visual,bool finisher) {
    if(world.pair.kind==SuperCapture||world.pair.kind==AntiAirCapture)return false;
    Fighter& f=world.players[p]; Fighter& other=world.players[1-p];
    world.foreground_player=p;f.contact_ticks=0;
    if(!projectile&&f.move==move&&f.drive_bonus>0&&(m.v[Category]==Normal||m.v[Category]==Command))
        m.v[Blockstun]=min(180,m.v[Blockstun]+f.drive_bonus);
    bool blocked=contact==Blocked;
    bool point=blocked&&guard_point(other,m);
    bool armor=!blocked&&other.move>=0&&other.reaction==Free&&m.v[Category]!=Throw;
    const auto contact_region=visual?*visual:contact_sample(f,other,m);
    const bool upper=m.v[HitLevel]!=1&&!contact_region.legs;
    const bool carried=armor&&upper&&other.carried_armor>0
        &&other.age+1<moves[other.character][other.move].v[Startup]+moves[other.character][other.move].v[Active];
    bool intrinsic=armor&&other.armor_left>0&&other.age+1<=moves[other.character][other.move].v[ArmorFrames];
    if(intrinsic) {
        const int type=moves[other.character][other.move].v[ActionType];
        intrinsic=type==ShieldStance?(upper&&active(other))
            :type==SuperStrike&&other.character==0?upper:(type==ArmoredRush||m.v[HitLevel]!=1);
    }
    armor=carried||intrinsic;
    if(f.move==move&&!f.variant&&m.v[Category]==Special&&!is_super(m)&&(!projectile||serial==f.attack_serial))
        f.special_hit=!blocked&&!armor&&!point;
    if(point||armor) {
        contact_cue(p,move,m,armor?ArmorCue:BlockCue,facing,projectile,serial,impact_x,impact_y,visual);
        if(armor) {if(carried)--other.carried_armor;else --other.armor_left;}
        int damage=point?m.v[ChipDamage]:m.v[Damage]; other.health=max(0,other.health-damage);
        f.event=point?Blocked:NormalHit; f.last_damage=damage; f.last_base_damage=m.v[Damage]; f.damage_scale=100;
        f.contact_count=(f.contact_count+1)%100000000;
        if(armor)clear_owned_status(1-p);
        if(other.bleed_source)other.grey_life=min(other.grey_life,max(0,other.health-1));
        world.hitstop=max(world.hitstop,m.v[Hitstop]); return false;
    }
    if(other.burst_time) other.age=0;
    other.burst_kind=NoBurst; other.burst_time=other.burst_push=other.burst_air_blocked=0;
    if(!blocked&&!finisher&&m.v[ActionType]==SuperStrike) {
        start_super_pair(p,move,m,contact,prior_combo,prior_reaction,facing,serial);
        return true;
    }
    if(!blocked&&!projectile&&m.v[ActionType]==4&&m.v[GrabFrames]>0) {
        f.grab_time=m.v[GrabFrames]; f.vx=f.running=f.dash=f.dash_pause=0; f.event=NormalHit;
        other.grab_owner=p; other.reaction=Captured; other.move=-1; other.stun=0; other.dash=other.dash_pause=0;
        other.vx=other.vy=other.knockback_left=other.faultless=other.stance=0; return true;
    }
    const bool cashout=!projectile&&f.variant==2;
    contact_cue(p,move,m,blocked?(other.faultless?FaultlessCue:m.v[GuardBreak]?GuardBreakCue:BlockCue):contact,facing,projectile,serial,impact_x,impact_y,visual);
    const int cash=(!blocked&&cashout&&other.bleed_source)?other.grey_life:0;
    if(!blocked) {clear_owned_status(1-p);other.pair_recovery=other.pair_grace_pending=0;}
    for(auto& target:world.players) if(target.tether_used) target.tether_source=target.tether_used=target.tether_time=0;
    f.contact_count=(f.contact_count+1)%100000000;
        f.event=contact;
        f.combo=blocked?0:(prior_combo?min(1000,f.combo+1):1);
        f.combo_display=f.combo>=2?f.combo:0;
        f.combo_time=f.combo>=2?COMBO_HOLD:0;
        f.combo_age=0;
        if(contact==CounterHit||contact==PunishHit) {
            f.hit_notice=contact;
            f.hit_notice_time=NOTICE_TICKS;
            f.counter_tier=contact==CounterHit?m.v[CounterTier]:0;
        }
        bool fd=blocked&&other.faultless;
        bool was_airborne=other.y>0;
        bool was_splatted=other.reaction==WallSplat||prior_reaction==WallSplat;
        bool throwing=m.v[Category]==Throw;
        const int incoming_vx=other.vx,incoming_vy=other.vy;
        int decay=0;
        if(!blocked&&rules.combo_physics) {
            decay=combo_decay_basis(p,move,m,serial<0?f.attack_serial:serial,prior_combo);
            other.push_percent=min(rules.decay_push_cap,100+decay*rules.decay_push_step);
            other.launch_percent=max(rules.decay_launch_floor,100-decay*rules.decay_launch_step);
            if(!prior_combo||was_airborne)other.hit_crouching=!was_airborne&&(other.raw&Down);
        }
        if(!blocked&&!prior_combo) {
            other.combo_proration=m.v[StarterProration]; other.combo_scale=100;
        }
        int scale=!prior_combo?100:max(m.v[MinimumDamage],other.combo_proration*other.combo_scale/100);
        int damage=blocked?(fd?0:m.v[ChipDamage]):m.v[Damage]>0?max(1,m.v[Damage]*scale/100):0;
        if(!blocked) damage+=cash;
        if(!blocked) other.burst_charge=min(BURST_MAX,other.burst_charge+2*min(other.health,damage));
        other.burst_contact_lock=throwing||seals_burst(f.character,move);
        f.last_damage=damage; f.damage_scale=blocked?100:scale; f.last_base_damage=m.v[Damage];
        if(!blocked) other.combo_scale=max(0,other.combo_scale-m.v[ComboScaling]);
        other.health=max(0,other.health-damage);
        if(other.bleed_source) {
            const auto& source=moves[f.character][other.bleed_source-1];
            if(extended(f)) {
                const int* c=character_extensions[f.character].v;
                if(blocked&&!fd) {
                    const bool normal=m.v[Category]==Normal||m.v[Category]==Command;
                    const int percent=normal?c[CBleedBlockPercent]:source.v[BleedBlockPercent];
                    other.grey_life+=m.v[Damage]*percent/100;
                }
                other.grey_life=min(min(c[CBleedCap],max(0,other.health-1)),other.grey_life);
            } else {
                if(blocked)other.grey_life+=m.v[Damage]*source.v[BleedBlockPercent]/100;
                else other.bleed_time=source.v[BleedDuration];
                other.grey_life=min(min(source.v[BleedCap],max(0,other.health-1)),other.grey_life);
            }
        }
        if(!blocked&&cashout) other.bleed_source=other.bleed_time=other.bleed_clock=other.grey_life=0;
        // A projectile or simultaneous strike from an interrupted owner cannot
        // reattach a status cleared by that same hit/trade.
        if(!blocked&&!cashout&&!(f.stun>0&&!f.guarding)&&f.reaction==Free) {
            if(m.v[Mechanic]==1) { other.tether_source=move+1; other.tether_used=0; }
            if(m.v[Mechanic]==3) { other.tether_source=move+1;other.tether_used=0;other.tether_time=m.v[TetherDuration]; }
            if(m.v[Mechanic]==2&&!extended(f)) {
                other.bleed_source=move+1; other.bleed_time=m.v[BleedDuration]; other.bleed_clock=0;
                other.grey_life=min(min(m.v[BleedCap],max(0,other.health-1)),other.grey_life+m.v[BleedInitial]*scale/100);
            }
        }
        if(!blocked) { other.faultless=other.stance=other.armor_left=other.carried_armor=other.pair_recovery=other.pair_grace_pending=0;other.coast_pending=other.coast_mode=0; }
        if(!is_super(m))gain_momentum(f,m.v[Damage]*(blocked?rules.block_attack_gain:rules.attack_gain));
        if(!fd) gain_momentum(other,m.v[Damage]*(blocked?rules.guard_gain:rules.damage_gain));
        if(fd) other.momentum=max(0,other.momentum-mobility_or(other,FdBlockCost,rules.fd_block_cost)-m.v[Damage]*rules.fd_damage_cost-max(0,m.v[AttackLevel])*rules.fd_level_cost);
        other.stun=m.v[blocked?Blockstun:Hitstun]+(contact==CounterHit?m.v[CounterHitstun]:0);
        other.guarding=blocked;
        other.block_age=0;
        other.guard_break=blocked&&m.v[GuardBreak]&&other.stun>0;
        other.throw_grace=other.landing_time=other.prejump_time=0;
        // Count the remaining active/recovery ticks AFTER this contact tick.
        int remaining=max(0,m.v[Startup]-1+m.v[Active]+m.v[Recovery]-(f.move==move?f.age+1:m.v[Startup]+m.v[Active]+m.v[Recovery]));
        other.block_advantage=blocked?m.v[Blockstun]-remaining:0;
        other.block_reaction=!blocked?NoBlock:other.guard_break?BrokenGuard:
            other.block_advantage>0?PressureBlock:StableBlock;
        other.move=-1; other.dash=other.dash_pause=other.running=other.vx=other.pull_time=other.knockback_left=0;
        other.carry_vx=other.carry_time=0;
        other.pull_owner=-1;
        int push=m.v[blocked?BlockPushback:was_airborne?AirPushback:Pushback]*(fd?mobility_or(other,FdPushPercent,rules.fd_push_percent):100)/100;
        int old_x=other.x;
        if(blocked||throwing) other.x=clamp_x(other,other.x+facing*push);
        else if(rules.combo_physics) {
            int speed=m.v[was_airborne?AirHitSpeed:GroundHitSpeed]*other.push_percent/100;
            other.vx=clamp(facing*speed+(was_airborne?incoming_vx*rules.launch_carry/100:0),-MAX_HIT_VELOCITY,MAX_HIT_VELOCITY);
        } else {
            other.knockback_left=push;
            other.vx=facing*((push+HIT_TRAVEL_TICKS-1)/HIT_TRAVEL_TICKS);
        }
        // FD still creates space at the corner by transferring blocked displacement to the attacker.
        if(!projectile&&blocked&&(fd||rules.corner_push_transfer)) f.x=clamp_x(f,f.x-facing*(push-abs(other.x-old_x)));
        if(!blocked) {
            if(other.reaction==Reeled||other.reaction==Captured||other.reaction==Crumpled) other.reaction=was_airborne?AirReel:Free;
            other.bounce_ground=was_airborne?m.v[GroundBounce]*(rules.combo_physics?other.launch_percent:100)/100:0;
            other.bounce_wall=was_airborne?m.v[WallBounce]*(rules.combo_physics?other.push_percent:100)/100:0;
            other.grab_owner=-1; other.crumple_time=0;
            other.combo_received=f.combo;
            if(!rules.combo_physics) {
                int uses=other.move_uses[move]=min(1000,other.move_uses[move]+1);
                if(rules.repeat_after>0&&uses>=rules.repeat_after&&f.combo>rules.gravity_after)
                    other.repeat_gravity=min(300,other.repeat_gravity+rules.repeat_gravity_step);
            }
            other.knockdown=was_airborne&&contact==CounterHit&&m.v[AirCounterKnockdown]?m.v[AirCounterKnockdown]:m.v[Knockdown];
            other.down_frames=m.v[KnockdownFrames];
            other.wakeup_frames=m.v[WakeupFrames];
            if(throwing&&m.v[Direction]==4) {
                // Exchange sides at contact, retaining both body widths at stage edges.
                int separation=PUSH_PROFILES[f.character].half_width+PUSH_PROFILES[other.character].half_width;
                f.x=clamp_x(f,old_x);
                other.x=clamp_x(other,f.x-facing*(separation+push));
                f.x=clamp_x(f,other.x+facing*separation);
                f.facing=-facing; other.facing=-f.facing;
                f.teleported=other.teleported=1; // Preserve a delayed throw-finisher side swap through push resolution.
            }
            int lift=m.v[was_airborne?AirLaunch:Launch];
            if(rules.combo_physics&&!throwing) {
                if(lift>0)lift=lift*other.launch_percent/100;
                if(was_airborne)lift=clamp(lift+incoming_vy*rules.launch_carry/100,-5000,5000);
            }
            if(was_airborne||lift>0||other.knockdown!=NoKnockdown) {
                other.reaction=AirReel;
                other.y=max(1,other.y); other.vy=lift;
                if(other.knockdown==NoKnockdown) other.knockdown=SoftKnockdown;
            }
            if(!was_airborne&&m.v[CrumpleFrames]>0) {
                other.reaction=Crumpled; other.crumple_time=m.v[CrumpleFrames]; other.y=500; other.vy=0; other.stun=m.v[CrumpleFrames];
            }
            if(m.v[StanceChange]==1&&!f.stun&&f.reaction==Free) f.stance=1;
            if(m.v[PullFrames]>0) {
                other.reaction=Reeled; other.pull_time=m.v[PullFrames];
                other.pull_owner=p; other.pull_gap=m.v[PullGap]; other.vy=0;
                other.knockdown=SoftKnockdown;
                other.vx=other.knockback_left=0;
            }
            // The final pose owns the wall check, including side-changing throws.
            const bool command_throw=throwing&&(m.v[Motion]!=0||cashout);
            if(finisher||command_throw||(is_super(m)&&other.health==0)) finish_near_wall(p,move);
            else if(was_splatted&&!throwing&&!is_super(m)) start_wall_break(p,move,other.wall_side);
        }
        int stop=m.v[Hitstop]+(contact==CounterHit?m.v[CounterHitstop]:0);
        if(contact==CounterHit) {
            if(m.v[CounterFreezeFrames]>=0) stop=m.v[CounterFreezeFrames];
            if(m.v[CounterSlowFrames]>0) {
                other.slow_time=max(other.slow_time,m.v[CounterSlowFrames]);
                other.slow_phase=0;
            }
            int duration=stop+m.v[CounterSlowFrames]+18;
            if(m.v[CounterTier]>=2&&(world.impact_time==0||m.v[CounterTier]>world.impact_tier)) {
                world.impact_time=world.impact_duration=duration;
                world.impact_actor=p; world.impact_tier=m.v[CounterTier];
                world.impact_x=projectile?other.x:(f.x+other.x)/2; world.impact_y=clamp(other.y+8000,0,200000);
            }
        }
        world.hitstop=max(world.hitstop,stop);
        return !blocked;
}

unsigned Simulation::checksum() const {
    const unsigned char* bytes=reinterpret_cast<const unsigned char*>(&world);
    unsigned hash=2166136261u;
    for(unsigned i=0;i<sizeof(State);++i) hash=(hash^bytes[i])*16777619u;
    return hash;
}
int Simulation::get(int player,int field) const {
    using namespace fight;
    if(player<=-2) {
        int index=-player-2; if(index>=MAX_PROJECTILES) return 0;
        const auto& q=world.projectiles[index]; if(!q.life) return 0;
        const auto& m=moves[q.character][q.move];
        if(!projectile_visible(q,m)) return 0;
        const int values[]={q.life,q.owner,q.x,q.y,m.v[ProjectileWidth],m.v[ProjectileHeight],m.v[ProjectileKind],q.facing,q.move,q.vx,q.vy,m.v[ActionType]==Tidebreak?tidebreak_age(q,m):max(0,m.v[ProjectileLife]-q.life)};
        return field>=0&&field<int(sizeof(values)/sizeof(values[0]))?values[field]:0;
    }
    if(player<0) {
        switch(field) { case 0:return world.frame; case 1:return world.remaining;
        case 2:return world.hitstop; case 3:return world.winner;
        case 4:return world.wall_break_time; case 5:return world.wall_break_actor;
        case 6:return world.wall_break_side; case 7:return world.stage;
        case 8:return rules.wall_break_frames;
        case 9:return world.impact_time; case 10:return world.impact_duration;
        case 11:return world.impact_actor; case 12:return world.impact_tier;
        case 13:return world.impact_x; case 14:return world.impact_y;
        case 15:return world.wall_break_x[0]; case 16:return world.wall_break_x[1];
        case 17:return world.wall_break_y[0]; case 18:return world.wall_break_y[1];
        case 19:return world.wall_health[0]; case 20:return world.wall_health[1];
        case 21:return world.foreground_player;
        case 22:return world.pair.kind;case 23:return world.pair.clock;case 24:return world.pair.owner;case 25:return world.pair.move;
        case 26:return world.pair.ticks;case 27:return world.pair.facing;
        case 28:return world.super_time;case 29:return world.super_duration;case 30:return world.super_actor;
        case 31:return burst_locked();
        case 32:return world.wall_break_time?world.wall_break_source:world.stage;
        case 33:return world.wall_break_time?wall_destination(world.wall_break_source,world.wall_break_side):world.stage;
        case 34:case 35:return wall_restart_x(world.wall_break_side,world.wall_break_actor==field-34);
        case 37:return world.knockout_time;
        case 38:return knockout_holds_motion();
        case 39:return world.victory_phase;
        case 40:return world.victory_tick;
        case 41:return world.winner>=0 && !world.knockout_time && (world.winner==2 || world.victory_phase==VictoryComplete);
        case 42:return world.winner>=0 && world.winner<2 ? (world.players[world.winner].health>500?0:1) : -1;
        case 36:return !world.wall_break_time?0:clamp_x(world.players[1-world.wall_break_actor],world.wall_break_side<0?0:100000);
        default:return 0; }
    }
    if(player>1) return 0;
    const Fighter& f=world.players[player];
    switch(field) {
        case 0:return f.x; case 1:return f.y; case 2:return f.facing;
        case 3:return f.health; case 4:return f.move; case 5:return f.age;
        case 6:return f.stun; case 7:return f.guarding; case 8:return f.contact;
        case 9:return f.combo; case 10:return f.event; case 11:return f.last_move;
        case 12:return f.raw; case 13:return f.character; case 14:return f.simple;
        case 15:return f.momentum; case 16:return f.faultless;
        case 17:return f.block_reaction; case 18:return f.block_age;
        case 19:return f.block_advantage; case 20:return f.guard_break;
        case 21:return throw_invulnerable(f);
        case 22:return f.combo_display; case 23:return f.combo_time; case 24:return f.combo_age;
        case 25:return f.hit_notice; case 26:return f.hit_notice_time;
        case 27:return f.reversal_time; case 28:return f.reversal_input_age;
        case 29:return pose(f).phase; case 30:return pose(f).index;
        case 31:return f.reaction; case 32:return f.knockdown; case 33:return f.recovery_time;
        case 34:return f.combo_received; case 35:return gravity_percent(f);
        case 36:return 0; // Retired per-fighter damage; wall health is world state.
        case 37:return f.wall_time; case 38:return f.positive_time;
        case 39:return f.vx; case 40:return f.running; case 41:return f.dash;
        case 42:return f.pull_time; case 43:return f.pull_owner;
        case 44:return weapon_span(f).left; case 45:return weapon_span(f).bottom;
        case 46:return weapon_span(f).right; case 47:return weapon_span(f).top;
        case 48:return weapon_span(f).left!=weapon_span(f).right;
        case 49:return f.carry_vx; case 50:return f.carry_time;
        case 51:return f.landing_time; case 52:return f.throw_grace;
        case 53: {
            int mask=0;
            for(int group=0;group<4;++group) if(cancel_window(f,group)) mask|=1<<group;
            if(f.move>=0&&f.contact&&f.y>0&&(can_start_dash(f,false)||can_start_dash(f,true))) mask|=1<<4;
            return mask;
        }
        case 54:return f.input_age; case 55:return f.last_damage; case 56:return f.damage_scale;
        case 57:return f.combo_proration; case 58:return f.combo_scale;
        case 59:return f.counter_tier; case 60:return f.repeat_gravity; case 61:return f.last_base_damage;
        case 62:return f.prejump_time;
        case 63:return f.slow_time; case 64:return f.slow_held;
        case 65:return f.knockback_left;
        case 66:return static_cast<int>(f.hit_groups); case 67:return f.vy;
        case 68:return f.dash_kind; case 69:return f.dash_age; case 70:return f.air_dash_used;
        case 71:return f.air_jump_used; case 72:return f.teleported; case 73:return f.contact_count;
        case 74:return f.variant; case 75:return f.tether_source; case 76:return f.tether_used;
        case 100:return f.tether_time;case 101:return 0;
        case 102:return f.line_pull_time;case 103:return f.line_pull_hold;
        case 104:return f.combo_decay;case 105:return f.push_percent;
        case 106:return f.launch_percent;case 107:return f.hit_crouching;
        case 108:return f.drive_used;case 109:return f.drive_neutral;
        case 110:return f.move>=0?f.drive_bonus:0;case 111:return f.drive_distance;
        case 112:return f.drive_speed;
        case 116:return f.dash_direction;
        case 117:return f.burst_charge;case 118:return f.burst_kind;case 119:return f.burst_time;
        case 120:return f.burst_air_blocked;
        case 121:return f.dash_backwards;
        case 114:return f.carried_armor;
        case 115: {
            if(f.move<0||f.reaction!=Free||f.stun)return 0;
            const auto& m=effective_move(f);
            int count=f.age+1<=m.v[ArmorFrames]&&(m.v[ActionType]!=ShieldStance||active(f))?f.armor_left:0;
            return count+(f.age+1<m.v[Startup]+m.v[Active]?f.carried_armor:0);
        }
        case 113: {for(int i=0;i<MOVE_COUNT;++i)if(moves[f.character][i].v[Enabled]&&moves[f.character][i].v[Mechanic]==5)return drive_distance(f,i);return 0;}
        case 77:return f.bleed_source; case 78:return f.bleed_time; case 79:return f.bleed_clock; case 80:return f.grey_life;
        case 81:return f.stance; case 82:return f.guard_button; case 83:return f.armor_left;
        case 84:return f.bounce_ground; case 85:return f.bounce_wall; case 86:return f.crumple_time;
        case 87:return f.grab_time; case 88:return f.grab_owner; case 89:return f.idle_time;
        case 90:return f.dash_pause;
        // Read-only execution identity for preview sequencing, including a
        // self-cancel into the same move. No new simulation or snapshot state.
        case 91:return f.attack_serial;
        case 92:return f.pair_recovery;case 93:return f.capture_failed;case 94:return f.contact_ticks;
        case 95:return f.coast_pending;case 96:return f.coast_mode;case 97:return f.dash_speed;
        case 98:return f.display_move;case 99:return f.display_age;
        default:return 0;
    }
}
#include "extension_tables.inc"

int Simulation::move_get(int c,int m,int f) const {
    if(c<0||c>=CHARACTER_COUNT||m<0||m>=MOVE_COUNT||f<0||f>=FIELD_COUNT) return -999;
    return moves[c][m].v[f];
}
int Simulation::move_set(int c,int m,int f,int v) {
    using namespace fight;
    if(c<0||c>=CHARACTER_COUNT||m<0||m>=MOVE_COUNT||f<0||f>=FIELD_COUNT) return 0;
    int low=0,high=0;
    switch(f) {
        case Mechanic: low=0; high=5; break;
        case DriveDistance: low=0; high=80000; break;
        case DrivePlus: low=0; high=30; break;
        case DriveNeutralFrames: low=1; high=120; break;
        case TetherDuration: low=1; high=1200; break;
        case TetherRange: low=1000; high=100000; break;
        case TetherGap: low=0; high=20000; break;
        case TetherSpeed: low=100; high=4000; break;
        case TetherFrames: low=1; high=60; break;
        case BleedInitial: low=0; high=1000; break;
        case BleedTickDamage: low=0; high=1000; break;
        case BleedTickFrames: low=1; high=600; break;
        case BleedDuration: low=1; high=3600; break;
        case BleedBlockPercent: low=0; high=100; break;
        case BleedCap: low=0; high=1000; break;
        case VariantStartup: low=2; high=120; break;
        case VariantActive: low=1; high=120; break;
        case VariantRecovery: low=0; high=180; break;
        case VariantDamage: low=0; high=1000; break;
        case VariantRange: low=0; high=20000; break;
        case VariantSpeed: low=0; high=2000; break;
        case VariantLift: low=0; high=3000; break;
        case VariantHitstun: low=0; high=180; break;
        case VariantKnockdown: low=0; high=2; break;
        case Button:case SimpleButton: high=4; break;
        case Category: high=4; break;
        case Direction: low=1; high=9; break;
        case SimpleDirection: high=9; break;
        case Motion: if(v!=0&&v!=236&&v!=214&&v!=623&&v!=63214&&v!=46&&v!=236236&&v!=214214) return 0; high=236236; break;
        case Air:case SpecialCancel:case JumpCancel:case WhiffCancel:case SelfCancel:case GuardBreak:case ReversalEligible:
        case Enabled:case FollowHit: high=1; break;
        case ArtPose: high=SIGNATURE_POSES[c]; break;
        case FollowFrom:case FollowFrom2: low=-1; high=MOVE_COUNT-1; break;
        case TravelSpeed: low=-2000; high=2000; break;
        case InertiaPercent: high=200; break;
        case PullFrames: high=60; break;
        case PullGap: high=10000; break;
        case HitAngle: low=-1; high=1; break;
        case NormalCancelStart:case SpecialCancelStart:case JumpCancelStart:case FollowCancelStart: low=1; high=420; break;
        case NormalCancelEnd:case SpecialCancelEnd:case JumpCancelEnd:case FollowCancelEnd: high=420; break;
        case CancelOn:case CounterVulnerable: high=7; break;
        case StarterProration:case ComboScaling:case MinimumDamage: high=100; break;
        case LandingRecovery: high=120; break;
        case AttackLevel: low=-1; high=4; break;
        case CounterTier: low=-1; high=3; break;
        case CounterFreezeFrames: low=-1; high=60; break;
        case CounterSlowFrames: high=120; break;
        case ProjectileKind:case SmearMode: high=2; break;
        case SmearPart: high=3; break;
        case ProjectileSpawnFrame:case SmearFrame1:case SmearFrame2:case SmearFrame3:case SmearFrame4: high=420; break;
        case ProjectileSpeedX:case ProjectileSpeedY: low=-4000; high=4000; break;
        case ProjectileGravity: low=-500; high=500; break;
        case ProjectileLife: low=1; high=600; break;
        case ProjectileOffsetX:case ProjectileOffsetY: low=-50000; high=50000; break;
        case ProjectileWidth:case ProjectileHeight: low=100; high=30000; break;
        case ProjectileHits:case ProjectileDurability: low=1; high=32; break;
        case ProjectileRehit: low=1; high=120; break;
        case ProjectilePersist:case ProjectileMelee: high=1; break;
        case SmearStretch: low=100; high=400; break;
        case Startup: low=2; high=120; break;
        case Active: low=1; high=120; break;
        case Recovery:case Hitstun:case Blockstun: high=180; break;
        case Damage: high=1000; break;
        case Hitstop: high=30; break;
        case CounterHitstun: high=60; break;
        case CounterHitstop: high=30; break;
        case Reach:case Height: low=100; high=50000; break;
        case Pushback:case AirPushback:case BlockPushback:case ThrowRange: high=20000; break;
        case Launch: high=3000; break;
        case AirLaunch: low=-3000; high=3000; break;
        case Knockdown: high=2; break;
        case KnockdownFrames: low=1; high=180; break;
        case WakeupFrames: high=60; break;
        case HurtMaskWindup:case HurtMaskActive:case HurtMaskRecovery: high=15; break;
        case WallDamage: high=5000; break;
        case HitboxBack:case Bottom: low=-50000; high=50000; break;
        case Advance: low=-10000; high=10000; break;
        case NormalRoutes:case CommandRoutes: low=-1; high=31; break;
        case HitLevel: high=2; break;
        case ChipDamage: high=1000; break;
        case StanceRequired: low=0; high=2; break;
        case StanceChange: low=0; high=2; break;
        case ActionType: low=0; high=Tidebreak; break;
        case HoldFollow: low=-1; high=MOVE_COUNT-1; break;
        case HoldFrame: low=0; high=420; break;
        case HoldButton: low=0; high=4; break;
        case GuardFollow: low=-1; high=MOVE_COUNT-1; break;
        case ProximityMove: low=-1; high=MOVE_COUNT-1; break;
        case ProximityRange: low=0; high=20000; break;
        case StartupTravel: low=-2000; high=2000; break;
        case DiveSpeedX: low=-2000; high=2000; break;
        case DiveSpeedY: low=-3000; high=0; break;
        case GroundBounce: low=0; high=3000; break;
        case ComboDecay: case StarterDecay: low=0; high=100; break;
        case GroundHitSpeed: case AirHitSpeed: low=0; high=4000; break;
        case WallBounce: low=0; high=3000; break;
        case CrumpleFrames: low=0; high=180; break;
        case AirCounterKnockdown: low=0; high=2; break;
        case HurtWindowStart: low=0; high=420; break;
        case HurtWindowEnd: low=0; high=420; break;
        case HurtWindowMask: low=0; high=15; break;
        case SemiAirStart: low=0; high=420; break;
        case SemiAirEnd: low=0; high=420; break;
        case ArmorFrames: low=0; high=120; break;
        case ArmorHits: low=0; high=8; break;
        case GrabFrames: low=0; high=120; break;
        case FinishArtPose: low=0; high=SIGNATURE_POSES[c]; break;
        case FinishArtFrame: low=0; high=420; break;
        default:return 0;
    }
    if(v<low||v>high) return 0;
    Move next=moves[c][m]; next.v[f]=v;
    if(next.v[Startup]<startup_minimum(next) || next.v[VariantStartup]<variant_startup_minimum(next)) return 0;
    moves[c][m]=next;
    return 1;
}
int Simulation::hurt_get(int c,int m,int p,int field) const {
    if(c<0||c>=CHARACTER_COUNT||m<0||m>=MOVE_COUNT||p<0||p>=HURT_PHASES||field<0||field>=HURT_FIELDS) return -999;
    const auto& h=move_hurt[c][m][p];
    if(!field) return h.count;
    const auto& b=h.boxes[(field-1)/4];
    int edge=(field-1)%4;
    return edge==0?b.left:edge==1?b.bottom:edge==2?b.right:b.top;
}
int Simulation::hurt_set(int c,int m,int p,int count,const Box* boxes) {
    if(c<0||c>=CHARACTER_COUNT||m<0||m>=MOVE_COUNT||p<0||p>=HURT_PHASES
        ||(count!=0&&count!=3&&count!=4)) return 0;
    MoveHurt next{};
    next.count=count;
    for(int i=0;i<count;++i) {
        const auto& b=boxes[i];
        if(b.left< -50000||b.left>50000||b.bottom< -50000||b.bottom>50000
            ||b.right< -50000||b.right>50000||b.top< -50000||b.top>50000
            ||b.right-b.left<100||b.top-b.bottom<100) return 0;
        next.boxes[i]=b;
    }
    move_hurt[c][m][p]=next;
    return 1;
}
int Simulation::hit_get(int c,int m,int field) const {
    if(c<0||c>=CHARACTER_COUNT||m<0||m>=MOVE_COUNT||field<0||field>=HIT_TRACK_FIELDS) return -999;
    const auto& track=move_hit[c][m];
    if(field<2) return field?track.count:track.multi;
    int index=(field-2)/HIT_KEY_FIELDS,at=(field-2)%HIT_KEY_FIELDS;
    if(index>=track.count) return 0;
    const auto& k=track.keys[index];
    const int meta[]={k.frame,k.group,k.count,k.damage,k.hitstun,k.blockstun,k.hitstop};
    if(at<7) return meta[at];
    const auto& b=k.boxes[(at-7)/4];
    int edge=(at-7)%4;
    return edge==0?b.left:edge==1?b.bottom:edge==2?b.right:b.top;
}
int Simulation::hit_clear(int c,int m,int multi) {
    if(c<0||c>=CHARACTER_COUNT||m<0||m>=MOVE_COUNT||(multi!=0&&multi!=1)) return 0;
    move_hit[c][m]=MoveHit{}; move_hit[c][m].multi=multi; return 1;
}
int Simulation::hit_add(int c,int m,const HitKey& key) {
    if(c<0||c>=CHARACTER_COUNT||m<0||m>=MOVE_COUNT) return 0;
    auto& track=move_hit[c][m];
    if(track.count>=MAX_HIT_KEYS||key.frame<1||key.frame>120||key.group<1||key.group>32
        ||key.count< -1||key.count>MAX_HITBOXES||key.damage< -1||key.damage>1000
        ||key.hitstun< -1||key.hitstun>180||key.blockstun< -1||key.blockstun>180
        ||key.hitstop< -1||key.hitstop>30||(track.count&&key.frame<=track.keys[track.count-1].frame)) return 0;
    HitKey next=key;
    for(int i=0;i<MAX_HITBOXES;++i) {
        auto& b=next.boxes[i];
        if(i>=key.count) { b=Box{}; continue; }
        if(b.left< -50000||b.left>50000||b.right< -50000||b.right>50000
            ||b.bottom< -50000||b.bottom>50000||b.top< -50000||b.top>50000
            ||b.right-b.left<100||b.top-b.bottom<100) return 0;
    }
    track.keys[track.count++]=next; return 1;
}
int Simulation::preview_place(int p,int x,int y,int momentum) {
    if(p<0||p>1||x<0||x>100000||y<0||y>50000||momentum<0||momentum>MOMENTUM_MAX) return 0;
    auto& f=world.players[p]; f.x=clamp_x(f,x); f.y=y; f.vy=0; f.momentum=momentum;
    world.players[0].facing=world.players[0].x<=world.players[1].x?1:-1;
    world.players[1].facing=-world.players[0].facing;
    return 1;
}
int Simulation::preview_status(int p,int status,int value) {
    if(p<0||p>1||world.pair.kind)return 0;
    auto& f=world.players[p];const auto& owner=world.players[1-p];
    if(status==0) {
        if(value<0||value>180)return 0;
        f.reaction=value?Downed:Free;f.recovery_time=value;f.knockdown=HardKnockdown;f.wakeup_frames=8;f.y=f.vy=f.vx=0;
    }else if(status==1) {
        if(!extended(owner)||value<0||value>character_extensions[owner.character].v[CBleedCap])return 0;
        f.bleed_source=value?14:0;f.bleed_time=value?character_extensions[owner.character].v[CBleedDuration]:0;f.bleed_clock=0;f.grey_life=min(value,max(0,f.health-1));
    }else if(status==2) {
        if(value<0||value>MOVE_COUNT)return 0;
        if(value&&moves[owner.character][value-1].v[Mechanic]!=3)return 0;
        f.tether_source=value;f.tether_used=0;f.tether_time=value?moves[owner.character][value-1].v[TetherDuration]:0;
    }else return 0;
    return 1;
}
int Simulation::preview_begin(int p,int m) {
    if(p<0||p>1||m<0||m>=MOVE_COUNT||!moves[world.players[p].character][m].v[Enabled]) return 0;
    auto& f=world.players[p];
    if(is_super(moves[f.character][m])&&f.momentum<SUPER_COST)return 0;
    if(moves[f.character][m].v[Mechanic]==5&&(f.drive_used||f.y>0))return 0;
    if(moves[f.character][m].v[StanceRequired]) f.stance=moves[f.character][m].v[StanceRequired]==2;
    begin(f,m); return 1;
}
int Simulation::rule_get(int f) const {
    const int values[RULE_COUNT]={rules.buffer,rules.motion_window,rules.motion_gap,
        rules.move_gain,rules.attack_gain,rules.block_attack_gain,rules.damage_gain,rules.guard_gain,
        rules.special_gain,rules.fd_drain,rules.fd_block_cost,rules.fd_damage_cost,rules.fd_push_percent,
        rules.gravity_after,rules.gravity_step,rules.gravity_cap,rules.wall_threshold,rules.wall_range,
        rules.wall_decay_delay,rules.wall_decay,rules.wall_splat_frames,rules.wall_break_frames,
        rules.wall_break_damage,rules.positive_frames,rules.positive_gain_percent,rules.positive_regen,
        rules.fd_air_drain,rules.fd_level_cost,rules.corner_push_transfer,rules.wall_mid_cap,rules.grounded_wall_prime,
        rules.block_carryover,rules.throw_grace_frames,rules.air_landing_frames,rules.repeat_after,rules.repeat_gravity_step,
        rules.prejump_frames,rules.empty_landing_frames,rules.combo_physics,rules.decay_push_step,rules.decay_push_cap,rules.decay_launch_step,rules.decay_launch_floor,rules.ground_hit_drag,rules.crouch_hit_drag,rules.air_hit_drag,rules.launch_carry,rules.decay_gravity_after,rules.decay_gravity_step};
    return f>=0&&f<RULE_COUNT?values[f]:-1;
}
int Simulation::rule_set(int f,int v) {
    const int low[RULE_COUNT]={1,3,1,0,0,0,0,0,0,1,0,0,100, 0,0,100,1,0,0,0,1,30,0,0,100,0, 1,0,0,0,0,0,0,0,0,0, 0,0,0,0,100,0,0,0,0,0,0,0,0};
    const int high[RULE_COUNT]={MAX_INPUT_BUFFER,MAX_MOTION_WINDOW,12,100,100,100,100,100,10000,1000,10000,100,1000,
        100,100,400,10000,50000,600,1000,180,300,1000,1800,300,100, 1000,1000,1,100,1,1,30,120,100,100, 30,120,1,20,600,10,100,99,99,100,100,300,20};
    if(f<0||f>=RULE_COUNT||v<low[f]||v>high[f]) return 0;
    int* values[RULE_COUNT]={&rules.buffer,&rules.motion_window,&rules.motion_gap,
        &rules.move_gain,&rules.attack_gain,&rules.block_attack_gain,&rules.damage_gain,&rules.guard_gain,
        &rules.special_gain,&rules.fd_drain,&rules.fd_block_cost,&rules.fd_damage_cost,&rules.fd_push_percent,
        &rules.gravity_after,&rules.gravity_step,&rules.gravity_cap,&rules.wall_threshold,&rules.wall_range,
        &rules.wall_decay_delay,&rules.wall_decay,&rules.wall_splat_frames,&rules.wall_break_frames,
        &rules.wall_break_damage,&rules.positive_frames,&rules.positive_gain_percent,&rules.positive_regen,
        &rules.fd_air_drain,&rules.fd_level_cost,&rules.corner_push_transfer,&rules.wall_mid_cap,&rules.grounded_wall_prime,
        &rules.block_carryover,&rules.throw_grace_frames,&rules.air_landing_frames,&rules.repeat_after,&rules.repeat_gravity_step,
        &rules.prejump_frames,&rules.empty_landing_frames,&rules.combo_physics,&rules.decay_push_step,&rules.decay_push_cap,&rules.decay_launch_step,&rules.decay_launch_floor,&rules.ground_hit_drag,&rules.crouch_hit_drag,&rules.air_hit_drag,&rules.launch_carry,&rules.decay_gravity_after,&rules.decay_gravity_step};
    *values[f]=v;
    return 1;
}
int Simulation::can_cancel(int c,int from,int to,int contact) const {
    using namespace fight;
    if(c<0||c>=CHARACTER_COUNT||from<0||from>=MOVE_COUNT||to<0||to>=MOVE_COUNT) return 0;
    const auto& target=moves[c][to];
    const auto& source=moves[c][from];
    if(is_super(source))return 0;
    if(is_super(target)) {
        if(!source.v[Enabled]||!target.v[Enabled]||source.v[Mechanic]==5)return 0;
        if(source.v[StanceRequired]&&target.v[StanceRequired]&&source.v[StanceRequired]!=target.v[StanceRequired])return 0;
        if(source.v[Category]==Special)return contact==NormalHit||contact==CounterHit||contact==PunishHit;
        if(source.v[Air]!=target.v[Air])return 0;
        if(source.v[ActionType]==ShieldStance)return 1;
        return contact&&(source.v[Category]==Normal||source.v[Category]==Command||source.v[Category]==Drive);
    }
    if(character_extensions[c].v[CPolicy]==2) {
        if(!source.v[Enabled]||!target.v[Enabled]||source.v[Air]!=target.v[Air])return 0;
        if(target.v[ActionType]==RushBrake)return source.v[ActionType]==ArmoredRush;
        if(source.v[ActionType]==ShieldStance)return target.v[Category]==Special||target.v[ActionType]==GrapplerGrab||target.v[ActionType]==AntiAirSuper;
        if(source.v[Category]!=Normal&&source.v[Category]!=Command)return 0;
        return contact&&source.v[SpecialCancel]&&(target.v[Category]==Special||target.v[Category]==Drive
            ||target.v[ActionType]==GrapplerGrab||target.v[ActionType]==AntiAirSuper);
    }
    if(character_extensions[c].v[CPolicy]==1) {
        if(!source.v[Enabled]||!target.v[Enabled]||!contact)return 0;
        const int capture=extensions[c][to].v[XContactKind];
        if(capture==WoundCapture)return source.v[Knockdown]!=NoKnockdown&&named_route(c,from,to,1);
        if(capture==NormalCapture||(target.v[Category]==Throw&&capture!=CommandCapture))return 0;
        for(int r=0;r<4;++r)if(named_route(c,from,to,r))return 1;
        return 0;
    }
    if(source.v[Enabled]&&target.v[Enabled]&&!source.v[Air]&&!target.v[Air]) {
        if(source.v[Mechanic]==5)return target.v[Category]==Normal||target.v[Category]==Command;
        if(target.v[Mechanic]==5&&source.v[Category]==Special)return 1;
    }
    if(source.v[ActionType]==1||source.v[ActionType]==2) return 0;
    if(source.v[StanceRequired]&&target.v[StanceRequired]&&source.v[StanceRequired]!=target.v[StanceRequired]) return 0;
    if(!source.v[Enabled]||!target.v[Enabled]) return 0;
    if(source.v[StanceRequired]==2&&target.v[StanceRequired]==2&&source.v[Category]==Normal) {
        if(from==to&&!source.v[SelfCancel]) return 0;
        return (contact||source.v[WhiffCancel])&&(target.v[Category]==Normal||target.v[ActionType]==2||target.v[ActionType]==4);
    }
    if(target.v[FollowFrom]>=0||target.v[FollowFrom2]>=0)
        return (from==target.v[FollowFrom]||from==target.v[FollowFrom2])&&(!target.v[FollowHit]||contact);
    if(rules.combo_physics) {
        if(target.v[Category]==Throw||(!contact&&!source.v[WhiffCancel])
           ||(from==to&&!source.v[SelfCancel])||source.v[Air]!=target.v[Air])return 0;
        const bool normal=source.v[Category]==Normal;
        const bool command=source.v[Category]==Command;
        if(target.v[Category]==Special||target.v[Category]==Drive)
            return (normal||command)&&source.v[SpecialCancel];
        if(target.v[Category]==Command) {
            if(source.v[CommandRoutes]>=0)return (source.v[CommandRoutes]&(1<<target.v[Button]))!=0;
            return normal&&!source.v[Air]&&(source.v[Button]<=1||from==CLOSE_SLASH);
        }
        if(target.v[Category]!=Normal)return 0;
        if(source.v[NormalRoutes]>=0)return (source.v[NormalRoutes]&(1<<target.v[Button]))!=0;
        if(!normal)return 0;
        const int a=source.v[Button],b=target.v[Button];
        if(source.v[Air])return (a==0&&from==to)||(a==1&&b==4)||(a==2&&(b==3||b==4))||(a==3&&b==4);
        // Fight Guild's dedicated sweep is 2S. Drive keeps its special role.
        return (a==0&&b==0)||(a==1&&(to==SLASH_SWEEP||b==4))
            ||(from==CLOSE_SLASH&&(b==2||b==3||b==4))
            ||((from==FAR_SLASH||from==SLASH_SWEEP)&&b==3);
    }
    // Only close Slash adds these same-button normal routes to the unified tree.
    // An authored NormalRoutes mask still overrides the unified destinations.
    if(from==CLOSE_SLASH&&(to==FAR_SLASH||to==SLASH_SWEEP)
       &&source.v[NormalRoutes]==-1&&source.v[Category]==Normal&&target.v[Category]==Normal
       &&source.v[Button]==2&&target.v[Button]==2&&!source.v[Air]&&!target.v[Air])
        return contact||source.v[WhiffCancel];
    return cancel_allowed(moves[c][from],moves[c][to],from==to,contact!=0);
}
bool Simulation::cancel_window(const Fighter& f,int group) const {
    if(f.move<0||group<0||group>4) return false;
    const auto& source=effective_move(f);
    if(source.v[Mechanic]==5)return group==0&&drive_window(f);
    if(source.v[ActionType]==ShieldStance)return group==1&&active(f);
    if(source.v[ActionType]==ArmoredRush&&group==3)return f.age>=source.v[Startup]-1&&f.age<source.v[Startup]-1+source.v[Active];
    // Strive P/K special cancels and K gatlings close after the active frames.
    // Stance and named follow-up/bleed routes remain character exceptions.
    if(rules.combo_physics&&source.v[Category]==Normal&&source.v[StanceRequired]!=2
       &&((group==1&&source.v[Button]<=1)||(group==0&&source.v[Button]==1))
       &&(f.age<source.v[Startup]||f.age>=source.v[Startup]+source.v[Active]))return false;
    if(extended(f)) {
        if(!f.contact)return false;
        const int* x=extension(f);
        if(group==4)return has_bleed(f)&&f.contact_ticks>=x[XBleedDelay]&&f.age>=x[XBleedStart]&&f.age<=x[XBleedEnd];
        const auto& m=effective_move(f);
        if(group==2&&!m.v[JumpCancel])return false;
        int start=m.v[NormalCancelStart+group*2],end=m.v[NormalCancelEnd+group*2];
        return f.age>=start&&(!end||f.age<=end);
    }
    if(group==4)return false;
    const auto& m=effective_move(f);
    int condition=f.contact?(f.event==Blocked?2:1):4;
    if(!(m.v[CancelOn]&condition)) return false;
    if(!f.contact&&!m.v[WhiffCancel]&&group!=3) return false;
    if(group==1&&!m.v[SpecialCancel]) return false;
    if(group==2&&!m.v[JumpCancel]) return false;
    if(group==3) {
        bool follow=false;
        for(const auto& target:moves[f.character]) if(target.v[Enabled]
            &&(target.v[FollowFrom]==f.move||target.v[FollowFrom2]==f.move)
            &&(!target.v[FollowHit]||(f.contact&&f.event!=Blocked))) follow=true;
        if(!follow||(!f.contact&&f.age<m.v[Startup]-1+m.v[Active])) return false;
    }
    int start=m.v[NormalCancelStart+group*2],end=m.v[NormalCancelEnd+group*2];
    // Bounds use the completed source frame; the next action replaces the next tick.
    return f.age>=start&&(end==0||f.age<=end);
}
int Simulation::mobility_get(int c,int field) const {
    return c>=0&&c<CHARACTER_COUNT&&field>=0&&field<MOBILITY_FIELDS?mobility[c].v[field]:-1;
}
int Simulation::mobility_set(int c,int field,int value) {
    const int low[MOBILITY_FIELDS]={0,1,1,1,1,1,1,1,0,0,1,1,100,0,0,1,0,-1,0,0,0,0,1,1,1,1,0,0,1,0,0,1,0,-1,-1,-1,-1,0,0,100,1,0};
    const int high[MOBILITY_FIELDS]={3,1000,2000,1000,2000,120,2000,120,500,3,1000,2000,3000,2000,2000,500,5,30,1,1,3,3,4000,4000,120,120,5,20000,2000,80000,80000,60,1,1000,1000,1000,10000,1,3,400,30,30};
    if(c<0||c>=CHARACTER_COUNT||field<0||field>=MOBILITY_FIELDS||value<low[field]||value>high[field]) return 0;
    mobility[c].v[field]=value;
    return 1;
}

void defaults() { default_simulation.defaults(); }
void reset(int a,int b,int c,int d) { default_simulation.reset(a,b,c,d); }
void step(int a,int b) { default_simulation.step(a,b); }
bool motion_matches(const Fighter& f,int at,int motion) { return default_simulation.motion_matches(f,at,motion); }
unsigned checksum() { return default_simulation.checksum(); }
}

extern "C" {
int fg_cue_count() { return fight::default_simulation.cue_count; }
int fg_cue_get(int index,int field) { return fight::default_simulation.cue_get(index,field); }
void fg_cue_clear() { fight::default_simulation.cue_count=0; }
int fg_version() { return fight::VERSION; }
void fg_defaults() { fight::defaults(); }
void fg_reset(int a,int b,int c,int d) { fight::reset(a,b,c,d); }
void fg_step(int a,int b) { fight::step(a,b); }
void* fg_state_ptr() { return &fight::world; }
int fg_state_size() { return sizeof(fight::State); }
unsigned fg_checksum() { return fight::checksum(); }
unsigned fg_collision_hash() { return fight::Simulation::collision_hash(); }
int fg_box_count(int p,int kind) { return fight::default_simulation.box_count(p,kind); }
int fg_box_get(int p,int kind,int index,int edge) {
    auto b=fight::default_simulation.box(p,kind,index);
    return edge==0?b.left:edge==1?b.bottom:edge==2?b.right:edge==3?b.top:0;
}
int fg_get(int p,int f) { return fight::default_simulation.get(p,f); }
int fg_move_get(int c,int m,int f) { return fight::default_simulation.move_get(c,m,f); }
int fg_move_set(int c,int m,int f,int v) { return fight::default_simulation.move_set(c,m,f,v); }
int fg_hurt_get(int c,int m,int p,int f) { return fight::default_simulation.hurt_get(c,m,p,f); }
int fg_hit_get(int c,int m,int f) { return fight::default_simulation.hit_get(c,m,f); }
int fg_hit_clear(int c,int m,int multi) { return fight::default_simulation.hit_clear(c,m,multi); }
int fg_hit_add(int c,int m,int frame,int group,int count,int damage,int hitstun,int blockstun,int hitstop,
    int l0,int b0,int r0,int t0,int l1,int b1,int r1,int t1,int l2,int b2,int r2,int t2,int l3,int b3,int r3,int t3) {
    fight::HitKey key{frame,group,count,damage,hitstun,blockstun,hitstop,{{l0,b0,r0,t0},{l1,b1,r1,t1},{l2,b2,r2,t2},{l3,b3,r3,t3}}};
    return fight::default_simulation.hit_add(c,m,key);
}
int fg_preview_place(int p,int x,int y,int momentum) { return fight::default_simulation.preview_place(p,x,y,momentum); }
int fg_preview_status(int p,int s,int v) { return fight::default_simulation.preview_status(p,s,v); }
int fg_preview_begin(int p,int m) { return fight::default_simulation.preview_begin(p,m); }
int fg_hurt_set(int c,int m,int p,int count,
    int l0,int b0,int r0,int t0,int l1,int b1,int r1,int t1,
    int l2,int b2,int r2,int t2,int l3,int b3,int r3,int t3) {
    const fight::Box boxes[4]={{l0,b0,r0,t0},{l1,b1,r1,t1},{l2,b2,r2,t2},{l3,b3,r3,t3}};
    return fight::default_simulation.hurt_set(c,m,p,count,boxes);
}
int fg_pose_box_count(int c,int p,int pose) { return fight::Simulation::pose_box_count(c,p,pose); }
int fg_pose_box_get(int c,int p,int pose,int n,int edge) {
    auto b=fight::Simulation::pose_box(c,p,pose,n);
    return edge==0?b.left:edge==1?b.bottom:edge==2?b.right:edge==3?b.top:0;
}
int fg_rule_get(int f) { return fight::default_simulation.rule_get(f); }
int fg_rule_set(int f,int v) { return fight::default_simulation.rule_set(f,v); }
int fg_mobility_get(int c,int f) { return fight::default_simulation.mobility_get(c,f); }
int fg_mobility_set(int c,int f,int v) { return fight::default_simulation.mobility_set(c,f,v); }
int fg_can_cancel(int c,int from,int to,int contact) { return fight::default_simulation.can_cancel(c,from,to,contact); }
}

static int extension_buffer[fight::CHARACTER_EXTENSION_FIELDS]{};
extern "C" {
int fg_extension_get(int c,int m,int f) { return fight::default_simulation.extension_get(c,m,f); }
void* fg_extension_buffer() { return extension_buffer; }
int fg_extension_commit(int c,int m) { return fight::default_simulation.extension_set(c,m,extension_buffer); }
}
