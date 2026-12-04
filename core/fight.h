#pragma once
#include "extensions.h"

// No engine, allocator, clock, floating point, or platform dependencies.
// World coordinates are hundredths of a pixel; one step is exactly 1/60 second.
namespace fight {
constexpr int VERSION = 27, CHARACTER_COUNT = 6, MOVE_COUNT = 47, FIELD_COUNT = 148;
constexpr int SNAPSHOT_VERSION = 31;
constexpr int PITCH_COUNT = 3, AREAS_PER_PITCH = 3, STAGE_COUNT = PITCH_COUNT * AREAS_PER_PITCH;
constexpr int ROUND_CENTER_X = 50000, ROUND_HALF_SPACING = 8000;

constexpr int wall_restart_x(int side, bool attacker) {
    const int midpoint = ROUND_CENTER_X + side * (ROUND_CENTER_X / 2);
    return midpoint + (attacker ? -side : side) * ROUND_HALF_SPACING;
}

// Each venue numbers its shared pitch first, then its right and left districts.
// Another outward breach stays on guild ground. An inward breach returns to midfield.
constexpr int wall_destination(int stage, int side) {
    const int area = stage % AREAS_PER_PITCH;
    const int end = side < 0 ? 2 : 1;
    return stage - area + (area == 0 || area == end ? end : 0);
}
constexpr int SWEEP = 22, BACK_THROW = 23, FORWARD_THROW = 24;
constexpr int KNIFE_SPIRAL=25, REKKA_MID=26, REKKA_LOW=27, HOOK_GROUND=28, HOOK_AIR=29,
              STAB_GROUND=30, STAB_AIR=31;
constexpr int CLOSE_SLASH=32, HELD_GUARD=33, GUARD_ATTACK=34, STANCE_P=35, STANCE_K=36, STANCE_S=37, STANCE_HS=38, STANCE_EXIT=39, STANCE_THROW=40, AIR_BACK_THROW=41, AIR_FORWARD_THROW=42;
constexpr int FAR_SLASH=2, SLASH_SWEEP=6; // Saved 5S and 2S slot IDs remain compatible.
constexpr unsigned RULES_REVISION=20;
constexpr int KNOCKOUT_TICKS=48, KNOCKOUT_STRIDE=3;
enum VictoryPhase { BeforeVictory, DefeatFall, DefeatHold, VictoryAct, VictoryComplete };
constexpr int DEFEAT_HOLD_TICKS=12, VICTORY_TICKS=150;
constexpr int FINISHER_WALL_RANGE=8000; // 80 pitch pixels from the defender’s wall-clamped root.
constexpr int GrapplerGrab=7, AntiAirSuper=8, ArmoredRush=9, RushBrake=10, ShieldStance=11, ShieldDive=12;
constexpr int SuperStrike=13, SuperField=14, SuperWave=15;
constexpr int CarvingArc=16, Tidebreak=17, WAVE_PHASE_TICKS=6;
constexpr int ARC_ENTRY=28, ARC_LOW=29, ARC_OVERHEAD=30, ARC_FEINT=35, ARC_DIVE=36;
constexpr int SUPER_COST=6667, SUPER_FREEZE_TICKS=54;
// Reuse disabled slots without changing any enabled normal/special or the save layout.
constexpr int SUPER_SLOTS[CHARACTER_COUNT][2]={{16,31},{12,31},{12,31},{12,31},{12,14},{12,31}};
enum SuperRole { SkyFoundry, IronDominion, Freemason, GrandDesign, Flashpoint, AirIsMine,
                 LastOrders, WhiskeyChaser, NoSafeHarbour, Undertow, Bloodletting, Exsanguinate };
constexpr int VAULT_CASHOUT=45, SKIM_CASHOUT=46;
constexpr int CHARGED_HS=43, CHARGED_D=44;
constexpr int MIN_STARTUP = 5;
constexpr int MAX_HURTBOXES = 4;
enum HurtRegion { LegsHurt, TorsoArmsHurt, HeadHurt, ExtensionHurt };
static_assert(ExtensionHurt+1==MAX_HURTBOXES, "Three body regions and one optional extension only");
constexpr int MOMENTUM_MAX = 10000, INPUT_MASK = 4095;
constexpr int MAX_STUN = 240, MAX_HITSTOP = 60, NOTICE_TICKS = 60, COMBO_HOLD = 60;
constexpr int MAX_INPUT_BUFFER = 12, MAX_MOTION_WINDOW = 30, SUPER_MOTION_BONUS = 10;
// Keep the motion leading into a press at the start of a long contact freeze.
constexpr int HISTORY = MAX_HITSTOP + MAX_INPUT_BUFFER + MAX_MOTION_WINDOW + SUPER_MOTION_BONUS;
constexpr int MAX_HIT_VELOCITY = 10000;
// An authored 3000-unit wall bounce can be amplified by the allowed 600% cap.
// Reaction velocities have a wider range than voluntary movement (4000).
constexpr int MAX_WALL_BOUNCE_VELOCITY = 18000;
enum Input { Left=1, Right=2, Down=4, Up=8, P=16, K=32, S=64, Hs=128, D=256,
             Dash=512, Simple=1024, Faultless=2048 };
enum BurstKind { NoBurst, BlueBurst, GoldBurst };
constexpr int BURST_MAX = 3600, BURST_STARTUP = 8, BURST_RECOVERY = 22;
constexpr int BURST_BLOCK_RECOVERY = 51, BURST_BLOCKSTUN = 6, BURST_AIR_LANDING = 30;
constexpr int BURST_DURATION = BURST_STARTUP + BURST_RECOVERY;
enum Kind { Normal, Command, Special, Drive, Throw };
// WallDamage is a retired save-compatibility slot. Collision speed determines wall damage.
// Smear slots are reserved for schema compatibility; transition smearing is removed.
enum Field { Button, Category, Direction, Motion, Air, Startup, Active, Recovery,
             Damage, Hitstun, Blockstun, Hitstop, Pushback, Reach, Bottom, Height,
             SpecialCancel, JumpCancel, WhiffCancel, SelfCancel, Advance,
             SimpleDirection, SimpleButton, NormalRoutes, CommandRoutes,
             HitLevel, ChipDamage, GuardBreak, CounterHitstun, CounterHitstop, ReversalEligible, HitboxBack,
             AirPushback, BlockPushback, Launch, AirLaunch, Knockdown, KnockdownFrames, WakeupFrames,
             WallDamage, ThrowRange, Enabled, ArtPose, FollowFrom, FollowFrom2, FollowHit,
             TravelSpeed, InertiaPercent, PullFrames, PullGap, HitAngle,
             NormalCancelStart, NormalCancelEnd, SpecialCancelStart, SpecialCancelEnd,
             JumpCancelStart, JumpCancelEnd, FollowCancelStart, FollowCancelEnd, CancelOn,
             StarterProration, ComboScaling, MinimumDamage, LandingRecovery, AttackLevel,
             CounterTier, CounterVulnerable, CounterFreezeFrames, CounterSlowFrames, ProjectileKind, ProjectileSpawnFrame, ProjectileSpeedX, ProjectileSpeedY, ProjectileGravity, ProjectileLife, ProjectileOffsetX, ProjectileOffsetY, ProjectileWidth, ProjectileHeight, ProjectileHits, ProjectileRehit, ProjectileDurability, ProjectilePersist, ProjectileMelee, SmearMode, SmearPart, SmearStretch, SmearFrame1, SmearFrame2, SmearFrame3, SmearFrame4, HurtMaskWindup, HurtMaskActive, HurtMaskRecovery, Mechanic, TetherSpeed, TetherFrames, BleedInitial, BleedTickDamage, BleedTickFrames, BleedDuration, BleedBlockPercent, BleedCap, VariantStartup, VariantActive, VariantRecovery, VariantDamage, VariantRange, VariantSpeed, VariantLift, VariantHitstun, VariantKnockdown, StanceRequired, StanceChange, ActionType, HoldFollow, HoldFrame, HoldButton, GuardFollow, ProximityMove, ProximityRange, StartupTravel, DiveSpeedX, DiveSpeedY, GroundBounce, WallBounce, CrumpleFrames, AirCounterKnockdown, HurtWindowStart, HurtWindowEnd, HurtWindowMask, SemiAirStart, SemiAirEnd, ArmorFrames, ArmorHits, GrabFrames, FinishArtPose, FinishArtFrame, TetherDuration, TetherRange, TetherGap, ComboDecay, StarterDecay, GroundHitSpeed, AirHitSpeed, DriveDistance, DrivePlus, DriveNeutralFrames };
enum KnockdownKind { NoKnockdown, SoftKnockdown, HardKnockdown };
enum Reaction { Free, AirReel, Downed, Waking, WallSplat, Reeled, Captured, Crumpled };
enum MobilityField { ForwardStyle, WalkSpeed, RunSpeed, RunAcceleration, StepSpeed, StepFrames,
                     BackSpeed, BackFrames, AttackFriction, BackStyle, BackWalkSpeed, BackRunSpeed, JumpSpeed, JumpForwardSpeed, JumpBackSpeed, Gravity, AirJumps, MovePrejumpFrames, AirDashEnabled, AirBackdashEnabled, AirDashStyle, AirBackdashStyle, AirDashSpeed, AirBackdashSpeed, AirDashFrames, AirBackdashFrames, AirDashUses, HoverHeight, HoverRiseSpeed, TeleportDistance, BackTeleportDistance, TeleportStartup, FdEnabled, FdPushPercent, FdDrain, FdAirDrain, FdBlockCost, MoveSmearMode, MoveSmearPart, MoveSmearStretch, AirDashPauseFrames, AirBackdashPauseFrames, MOBILITY_FIELDS };
enum ForwardMovement { ForwardRun, StepDash, HoverDash, Teleport };
struct Mobility { int v[MOBILITY_FIELDS]; };
enum BoxKind { HurtBox, PushBox, HitBox, WallBox, ProjectileBox };
constexpr int HIT_TRAVEL_TICKS = 6; // Existing hit-distance budgets now travel over six action ticks.
struct Box { int left, bottom, right, top; };
// Per-step presentation output. Deliberately outside State/configuration/hash:
// consumers rebuild it on resimulation and only play confirmed audio online.
// The presentation layer reserves kind 13 for authored super motion sounds.
enum CueKind { HitCue=1, BlockCue, CounterCue, PunishCue, GuardBreakCue, FaultlessCue,
               ArmorCue, SwingCue, LandCue, WallCue, WallBreakCue, ClashCue, BurstCue=14 };
constexpr int CUE_FIELDS=12, MAX_CUES=64;
struct Cue { int v[CUE_FIELDS]; }; // frame, kind, actor, character, move, serial, x, y, facing, strength, flags, variant
enum CueFlags { CueProjectile=1, CueLegs=2, CueChest=4, CueHead=6, CueRegionMask=6, CueAirborne=8 };
struct ContactSample { int x, y, flags; bool legs=false; }; // Anatomical contact, sampled before either side of a trade changes pose.
constexpr int HURT_PHASES = 3, HURT_FIELDS = 1+MAX_HURTBOXES*4;
// count 0 inherits the current sprite pose. Custom phases have the three body
// regions and optionally one extension; weapons never acquire hurt regions.
struct MoveHurt { int count; Box boxes[MAX_HURTBOXES]; };
constexpr int MAX_HIT_KEYS=32, MAX_HITBOXES=4, HIT_KEY_FIELDS=7+MAX_HITBOXES*4;
constexpr int HIT_TRACK_FIELDS=2+MAX_HIT_KEYS*HIT_KEY_FIELDS;
// A key starts at a 1-based active frame and holds until the next key.
// count -1 uses ordinary strike/hook geometry; 0 is a non-hitting gap.
// Timing/damage -1 inherits the move. Multiple boxes share one hit group.
struct HitKey { int frame, group, count, damage, hitstun, blockstun, hitstop; Box boxes[MAX_HITBOXES]; };
struct MoveHit { int multi, count; HitKey keys[MAX_HIT_KEYS]; };
struct Pose { int phase, index; }; // active, windup, block, signature windup/active; shared with rendering.
enum BlockReaction { NoBlock, StableBlock, PressureBlock, BrokenGuard };
enum Contact { NoContact, NormalHit, Blocked, CounterHit, PunishHit };
// WallRange/Decay/DecayDelay/MidCap/GroundedWallPrime are inert compatibility slots.
enum Rule { ButtonBuffer, MotionWindow, MotionGap, MoveGain, AttackGain,
            BlockAttackGain, DamageGain, GuardGain, SpecialGain, FDDrain,
            FDBlockCost, FDDamageCost, FDPushPercent,
            GravityAfter, GravityStep, GravityCap, WallThreshold, WallRange, WallDecayDelay,
            WallDecay, WallSplatFrames, WallBreakFrames, WallBreakDamage,
            PositiveFrames, PositiveGainPercent, PositiveRegen,
            FDAirDrain, FDLevelCost, CornerPushTransfer, WallMidCap, GroundedWallPrime,
            BlockCarryover, ThrowGraceFrames, AirLandingFrames, RepeatAfter, RepeatGravityStep,
            PrejumpFrames, EmptyLandingFrames, ComboPhysics, DecayPushStep, DecayPushCap, DecayLaunchStep, DecayLaunchFloor, GroundHitDrag, CrouchHitDrag, AirHitDrag, LaunchCarry, DecayGravityAfter, DecayGravityStep, RULE_COUNT };
struct Move { int v[FIELD_COUNT]; };
inline bool is_super(const Move& m) {
    return m.v[ActionType]==AntiAirSuper || (m.v[ActionType]>=SuperStrike&&m.v[ActionType]<=SuperWave);
}
inline int super_role(int character,int move) {
    return character*2+(move==SUPER_SLOTS[character][1]?1:0);
}
inline int startup_minimum(const Move& m) {
    return m.v[Category]==Throw ? 2
        : m.v[Button]==0 && (m.v[Category]==Normal || m.v[Category]==Command) ? 3 : MIN_STARTUP;
}
inline int variant_startup_minimum(const Move& m) { return m.v[Mechanic]==2 ? 2 : MIN_STARTUP; }
struct Sample { int frame, direction, pressed, held, consumed; };
struct ComboAttack { int serial, decay; };
constexpr int COMBO_ATTACK_SLOTS = 18; // Current attack plus all live projectile identities.
struct Fighter {
    int character, simple, x, y, vy, facing, health;
    int move, age, stun, guarding, contact, hit_done, dash, previous, raw;
    unsigned hit_groups;
    int combo, event, last_move;
    int momentum, faultless, movement_remainder;
    int block_reaction, block_age, block_advantage, guard_break;
    int combo_display, combo_time, combo_age;
    int hit_notice, hit_notice_time;
    int reversal_ready, reversal_time, reversal_input_age;
    int reaction, knockdown, down_frames, wakeup_frames, recovery_time, combo_received;
    int wall_time, wall_side, positive_time;
    int knockback_left; // Untravelled hit distance; a wall impact consumes it and horizontal velocity.
    int vx, running, dash_direction, pull_time, pull_owner, pull_gap;
    int carry_vx, carry_time;
    int landing_time, air_action, throw_grace, input_age;
    int combo_proration, combo_scale, repeat_gravity, move_uses[MOVE_COUNT];
    int last_damage, damage_scale, last_base_damage, counter_tier;
    int prejump_time;
    int slow_time, slow_phase, slow_held;
    int dash_kind, dash_age, dash_air, air_dash_used, air_jump_used, teleported;
    int dash_pause, dash_backwards;
    int attack_serial, projectile_spawned, contact_count;
    int special_hit=0; // Latest contact of this exact special, excluding guard and armor.
    int tether_time=0, tether_chase=0; // Retained chase field is always zero.
    int line_pull_time=0, line_pull_gap=0, line_pull_side=0, line_pull_hold=0;
    int variant, tether_source, tether_used, bleed_source, bleed_time, bleed_clock, grey_life;
    int stance, guard_button, armor_left, bounce_ground, bounce_wall, crumple_time, grab_time, grab_owner, idle_time;
    int capture_failed, contact_ticks, pair_recovery, pair_grace_pending, legacy_throw_gate_paid;
    int cancel_freeze_start=-1, cancel_freeze_end=-1; // Raw input frames from this attack's latest contact freeze.
    int dash_speed, coast_pending, coast_mode, root_y;
    int display_move=-1, display_age, display_tick=-1;
    int gait_distance, gait_phase;
    int combo_decay, launch_percent, push_percent, hit_crouching;
    int drive_used, drive_neutral, drive_source, drive_distance, drive_speed, drive_bonus;
    int burst_charge=BURST_MAX, burst_kind=NoBurst, burst_time=0;
    int burst_push=0, burst_contact_lock=0, burst_air_blocked=0;
    int carried_armor; // At most one unspent upper-body hit from shield stance.
    ComboAttack combo_attacks[COMBO_ATTACK_SLOTS];
    Sample history[HISTORY];
};
constexpr int MAX_PROJECTILES=16;
struct Projectile { int life, owner, character, move, serial, x, y, vx, vy, facing, hits, cooldown, durability; int finisher_hit=0; };
struct PairState {
    int kind, owner, move, clock, origin_x, facing, victim_x, grey, down_pose;
    int saved_age, ticks, release_freeze, owner_recovery, victim_recovery, grace, track, tech_ticks;
    int victim_y, owner_y, combo;
    int contact, serial, wall_side;
    Move payload{};
};
struct State {
    int frame, remaining, hitstop, winner;
    int knockout_time=0; // Fixed display ticks remaining from the lethal contact.
    int victory_phase=BeforeVictory, victory_tick=0;
    int wall_break_time, wall_break_actor, wall_break_side, stage, wall_break_source;
    int wall_health[2]; // Shared by both fighters, independently for the left/right wall.
    int wall_break_x[2], wall_break_y[2]; // Cinematic origins survive neutral reset and rollback.
    int impact_time, impact_duration, impact_actor, impact_tier, impact_x, impact_y;
    int super_time, super_duration, super_actor=-1;
    int foreground_player=-1; // Last confirmed attacker; saved with rollback state.
    Fighter players[2];
    Projectile projectiles[MAX_PROJECTILES];
    PairState pair{};
    int version=SNAPSHOT_VERSION; // Reject snapshots from a different core layout explicitly.
};
struct Rules {
    int buffer=5, motion_window=20, motion_gap=8;
    // Meter is hundredths of one percent. Rates are provisional, editable tuning.
    int move_gain=2, attack_gain=8, block_attack_gain=4, damage_gain=4, guard_gain=3;
    int special_gain=100, fd_drain=25, fd_block_cost=250, fd_damage_cost=0, fd_push_percent=300;
    int gravity_after=5, gravity_step=10, gravity_cap=200;
    int wall_threshold=2400, wall_range=16000, wall_decay_delay=60, wall_decay=20;
    int wall_splat_frames=60, wall_break_frames=96, wall_break_damage=50;
    int positive_frames=360, positive_gain_percent=150, positive_regen=5;
    int fd_air_drain=50, fd_level_cost=50, corner_push_transfer=1, wall_mid_cap=50, grounded_wall_prime=1;
    int block_carryover=1, throw_grace_frames=5, air_landing_frames=3, repeat_after=3, repeat_gravity_step=15;
    int prejump_frames=4, empty_landing_frames=0;
    int combo_physics=1;
    int decay_push_step=6;
    int decay_push_cap=350;
    int decay_launch_step=2;
    int decay_launch_floor=25;
    int ground_hit_drag=85;
    int crouch_hit_drag=80;
    int air_hit_drag=98;
    int launch_carry=20;
    int decay_gravity_after=30;
    int decay_gravity_step=2;

};
// Each engine adapter owns a simulation; multiple matches never share state.
class Simulation {
public:
    Cue cues[MAX_CUES]{};
    int cue_count=0;
    int cue_get(int index,int field) const;
    State world{};
    Move moves[CHARACTER_COUNT][MOVE_COUNT]{};
    MoveHurt move_hurt[CHARACTER_COUNT][MOVE_COUNT][HURT_PHASES]{};
    MoveHit move_hit[CHARACTER_COUNT][MOVE_COUNT]{};
    ActionExtension extensions[CHARACTER_COUNT][MOVE_COUNT]{};
    CharacterExtension character_extensions[CHARACTER_COUNT]{};
    Mobility mobility[CHARACTER_COUNT]{};
    Rules rules{};
    void defaults();
    void reset(int character0, int character1, int simple0, int simple1, bool carry_burst=false, int pitch=0);
    void step(int input0, int input1, bool training=false);
    bool motion_matches(const Fighter& f, int frame, int motion) const;
    unsigned checksum() const;
    int get(int player, int field) const;
    int move_get(int character, int move, int field) const;
    int move_set(int character, int move, int field, int value);
    int hurt_get(int character, int move, int phase, int field) const;
    int hurt_set(int character, int move, int phase, int count, const Box* boxes);
    int hit_get(int character, int move, int field) const;
    int hit_clear(int character, int move, int multi);
    int hit_add(int character, int move, const HitKey& key);
    int extension_get(int character, int move, int field) const;
    int extension_set(int character, int move, const int* values);
    // Authoring harness setup. Neither helper changes move configuration.
    int preview_place(int player, int x, int y, int momentum);
    int preview_begin(int player, int move);
    int preview_status(int player, int status, int value);
    int rule_get(int field) const;
    int rule_set(int field, int value);
    int mobility_get(int character, int field) const;
    int mobility_set(int character, int field, int value);
    int can_cancel(int character, int from, int to, int contact) const;
    Pose pose(const Fighter& fighter, int tick_offset=0) const;
    int box_count(int player, int kind) const;
    Box box(int player, int kind, int index=0) const;
    static int pose_box_count(int character, int phase, int pose);
    static Box pose_box(int character, int phase, int pose, int index);
    static unsigned collision_hash();
private:
    void emit_cue(int kind,int player,int move,int x,int y,int strength=0,int flags=0,int serial=-1,int facing=0);
    ContactSample contact_sample(const Fighter& source,const Fighter& target,const Move& payload) const;
    int hurt_region(const Fighter& fighter,int index,int tick_offset=0) const;
    void contact_cue(int player,int move,const Move& payload,int kind,int facing,bool projectile,int serial,int impact_x=-1,int impact_y=-1,const ContactSample* visual=nullptr);
    bool extended(const Fighter& f) const { return character_extensions[f.character].v[CPolicy]==1; }
    const int* extension(const Fighter& f) const { return extensions[f.character][f.move < 0 ? 0 : f.move].v; }
    const int* extended_body(const Fighter& f,int offset=0) const;
    bool named_route(int c,int from,int to,int route) const;
    bool has_bleed(const Fighter& f) const;
    int voluntary_speed(const Fighter& f,int speed,bool air=false) const;
    bool passing(const Fighter& f) const;
    bool lifted_action(const Fighter& f) const;
    bool capture_eligible(const Fighter& f,const Fighter& target,int kind) const;
    void start_pair(int owner,int kind,const Move& payload);
    bool tick_pair();
    void release_pair();
    void start_super_pair(int player,int move,const Move& payload,int contact,bool combo,int reaction,int facing,int serial);
    void tick_super_pair();
    void release_super_pair(const PairState& pair);
    void tech_pair();
    bool tech_input(Fighter& f);
    void clear_pair_motion(Fighter& f, bool keep_combo=false);
    void place_pair(int owner,int owner_x,int victim_x,int owner_y=0,int victim_y=0);
    bool seals_burst(int character, int move) const;
    bool burst_locked() const;
    int burst_request(const Fighter& f) const;
    void clear_for_burst(Fighter& fighter);
    void start_bursts(const int requests[2]);
    void burst_pulse(int player);
    void tick_burst_push(int player);
    void pay_faultless(Fighter& f);
    Move effective_move(const Fighter& fighter) const;
    bool faultless_requested(const Fighter& fighter) const;
    bool stance_allowed(const Fighter& fighter, const Move& move) const;
    bool semi_airborne(const Fighter& fighter) const;
    bool guard_point(const Fighter& fighter, const Move& incoming) const;
    void tick_grabs(const bool advances[2]);
    void tick_statuses();
    void trigger_tether(Fighter& fighter);
    void clear_owned_status(int owner);
    int requested(Fighter& f, Sample& h) const;
    void begin(Fighter& f, int move);
    int drive_distance(const Fighter& f, int move) const;
    bool drive_window(const Fighter& f) const;
    void tick_drive_resources();
    bool active(const Fighter& f) const;
    void control(Fighter& f,bool& rolled);
    bool overlaps(const Fighter& a, const Fighter& b) const;
    bool blocks(const Fighter& attacker, const Fighter& defender, bool was_stunned, bool was_landing) const;
    bool cancel_window(const Fighter& fighter, int group) const;
    void gain_momentum(Fighter& fighter, int amount);
    int air_backdash_lock(const Fighter& fighter) const;
    void update_faultless(Fighter& fighter);
    Box push_box(const Fighter& fighter, int tick_offset=1) const;
    Box attack_box(const Fighter& fighter, const Fighter& target, int segment=0, int tick_offset=0) const;
    const HitKey* hit_key(const Fighter& fighter, int tick_offset=0) const;
    int attack_count(const Fighter& fighter, const Fighter& target, int tick_offset=0) const;
    unsigned hit_bit(const Fighter& fighter, int tick_offset=0) const;
    Box weapon_span(const Fighter& fighter, int tick_offset=0) const;
    Box hurt_box(const Fighter& fighter, int index, int tick_offset=0) const;
    const MoveHurt* hurt_override(const Fighter& fighter, int tick_offset=0) const;
    int hurt_count(const Fighter& fighter, int tick_offset=0) const;
    int hurt_mask(const Fighter& fighter, int tick_offset=0) const;
    int dempsey_endpoint(const Fighter& f) const;
    void make_dempsey_room(Fighter& f,Fighter& other);
    void resolve_push(int previous_order, bool preserve_order);
    int clamp_x(const Fighter& fighter, int x) const;
    int gravity_percent(const Fighter& fighter) const;
    int combo_decay_basis(int player,int move,const Move& payload,int serial,bool prior_combo);
    void clear_combo_physics(Fighter& fighter);
    bool throw_invulnerable(const Fighter& fighter) const;
    void land(Fighter& fighter);
    void start_wall_break(int player,int move,int side);
    bool wall_finisher_running() const;
    void finish_near_wall(int player,int move);
    void finish_wall_break();
    void step_combat(int raw0,int raw1,bool training);
    bool knockout_holds_motion() const;
    void knockout_followthrough();
    void advance_victory();
    void advance_vertical(Fighter& fighter);
    void advance_attack(Fighter& fighter,const Move& move);
    void move_horizontal(Fighter& fighter, bool was_hitstunned);
    void collide_wall(Fighter& fighter, int velocity, bool in_hitstun);
    void reel_targets(const bool advances[2]);
    void tick_line_pulls(const bool advances[2]);
    void trigger_line_pull(int player, int prior_stun, int prior_grace, bool new_contact);
    bool double_forward(const Fighter& fighter, const Sample& sample, int direction=6) const;
    bool air_normal_contact(const Fighter& fighter) const;
    bool can_start_dash(const Fighter& fighter, bool backwards) const;
    void start_dash(Fighter& fighter, bool backwards, bool normal_cancel);
    void tick_dash(Fighter& fighter);
    int mobility_or(const Fighter& fighter, int field, int fallback) const;
    void update_projectiles();
    void spawn_projectile(Fighter& fighter);
    bool apply_contact(int player, int move, Move effective, int contact, bool prior_combo, int prior_reaction, int facing, bool projectile,int serial=-1,int impact_x=-1,int impact_y=-1,const ContactSample* visual=nullptr,bool finisher=false);
};
// Compatibility instance for the original C ABI and native test runner.
extern Simulation default_simulation;
extern State& world;
extern Move (&moves)[CHARACTER_COUNT][MOVE_COUNT];
extern Rules& rules;
void defaults();
void reset(int character0, int character1, int simple0, int simple1);
void step(int input0, int input1);
bool cancel_allowed(const Move& from, const Move& to, bool same, bool contact);
bool motion_matches(const Fighter& f, int at_frame, int motion);
unsigned checksum();
}

#if defined(__wasm__)
#define FG_EXPORT(name) __attribute__((export_name(#name)))
#else
#define FG_EXPORT(name)
#endif
extern "C" {
FG_EXPORT(fg_cue_count) int fg_cue_count();
FG_EXPORT(fg_cue_get) int fg_cue_get(int index,int field);
FG_EXPORT(fg_cue_clear) void fg_cue_clear();
FG_EXPORT(fg_version) int fg_version();
FG_EXPORT(fg_defaults) void fg_defaults();
FG_EXPORT(fg_reset) void fg_reset(int character0, int character1, int simple0, int simple1);
FG_EXPORT(fg_step) void fg_step(int input0, int input1);
FG_EXPORT(fg_get) int fg_get(int player, int field);
FG_EXPORT(fg_move_get) int fg_move_get(int character, int move, int field);
FG_EXPORT(fg_move_set) int fg_move_set(int character, int move, int field, int value);
FG_EXPORT(fg_hurt_get) int fg_hurt_get(int character, int move, int phase, int field);
FG_EXPORT(fg_hit_get) int fg_hit_get(int character,int move,int field);
FG_EXPORT(fg_hit_clear) int fg_hit_clear(int character,int move,int multi);
FG_EXPORT(fg_extension_get) int fg_extension_get(int character,int move,int field);
FG_EXPORT(fg_extension_buffer) void* fg_extension_buffer();
FG_EXPORT(fg_extension_commit) int fg_extension_commit(int character,int move);
FG_EXPORT(fg_hit_add) int fg_hit_add(int c,int m,int frame,int group,int count,int damage,int hitstun,int blockstun,int hitstop,
    int l0,int b0,int r0,int t0,int l1,int b1,int r1,int t1,int l2,int b2,int r2,int t2,int l3,int b3,int r3,int t3);
FG_EXPORT(fg_preview_place) int fg_preview_place(int player,int x,int y,int momentum);
FG_EXPORT(fg_preview_begin) int fg_preview_begin(int player,int move);
FG_EXPORT(fg_preview_status) int fg_preview_status(int player,int status,int value);
FG_EXPORT(fg_hurt_set) int fg_hurt_set(int character, int move, int phase, int count,
    int l0,int b0,int r0,int t0,int l1,int b1,int r1,int t1,
    int l2,int b2,int r2,int t2,int l3,int b3,int r3,int t3);
FG_EXPORT(fg_pose_box_count) int fg_pose_box_count(int character,int phase,int pose);
FG_EXPORT(fg_pose_box_get) int fg_pose_box_get(int character,int phase,int pose,int index,int edge);
FG_EXPORT(fg_rule_get) int fg_rule_get(int field);
FG_EXPORT(fg_rule_set) int fg_rule_set(int field, int value);
FG_EXPORT(fg_mobility_get) int fg_mobility_get(int character, int field);
FG_EXPORT(fg_mobility_set) int fg_mobility_set(int character, int field, int value);
FG_EXPORT(fg_can_cancel) int fg_can_cancel(int character, int from, int to, int contact);
FG_EXPORT(fg_state_ptr) void* fg_state_ptr();
FG_EXPORT(fg_state_size) int fg_state_size();
FG_EXPORT(fg_checksum) unsigned fg_checksum();
FG_EXPORT(fg_collision_hash) unsigned fg_collision_hash();
FG_EXPORT(fg_box_count) int fg_box_count(int player, int kind);
FG_EXPORT(fg_box_get) int fg_box_get(int player, int kind, int index, int edge);
}
