#include "../core/fight.h"
#include <cstdio>
#include <initializer_list>
using namespace fight;

static Simulation sim;
static int checks, failures, actor, facing, current;
static Fighter& attacker() { return sim.world.players[actor]; }
static Fighter& defender() { return sim.world.players[1-actor]; }
#define CHECK(expr) do { ++checks; if(!(expr)) { ++failures; std::fprintf(stderr,"Finisher %d (fighter %d, slot %d, side %d, P%d): %s\n",__LINE__,attacker().character,current,facing,actor+1,#expr); } } while(0)
static void tick(int input=0,int guard=0) { sim.step(actor?guard:input,actor?input:guard); }
static void setup(int character,int move,int player,int face,int x) {
    sim.defaults();actor=player;facing=face;current=move;
    sim.reset(player?2:character,player?character:2,0,0);
    attacker().x=x;attacker().momentum=MOMENTUM_MAX;attacker().facing=face;
    defender().x=x+face*8500;defender().facing=-face;
}
static void motion(int button=S,int guard=0) {
    const int forward=facing==1?Right:Left;
    for(int d:{int(Down),Down|forward,forward,int(Down),Down|forward,forward|button}) tick(d,guard);
}
static void special_cancels() {
    for(int p:{0,1}) for(int side:{-1,1}) for(int mode=0;mode<4;++mode) {
        setup(1,14,p,side,50000);
        const int guard=mode==1?(side>0?Right:Left):0;
        if(mode==2) defender().x+=side*29000;
        sim.mobility[2].v[BackWalkSpeed]=0;
        for(int d:{int(Down),Down|(side>0?Right:Left),(side>0?Right:Left)|S}) tick(d,guard);
        CHECK(attacker().move==14);
        for(int i=0;i<sim.moves[1][14].v[Startup]+2&&!attacker().contact;++i) tick(0,guard);
        CHECK(bool(attacker().special_hit)==(mode==0||mode==3));
        if(mode==3) attacker().momentum=SUPER_COST-1;
        auto before=sim.world;
        auto command=[&](){
            motion(S,guard);
            while(sim.world.hitstop) tick(0,guard);
            tick(0,guard);
        };
        command();
        CHECK((attacker().move==SUPER_SLOTS[1][0])==(mode==0));
        if(mode==0) CHECK(attacker().momentum==MOMENTUM_MAX-SUPER_COST&&sim.world.super_time>0);
        auto hash=sim.checksum();sim.world=before;command();CHECK(hash==sim.checksum());
    }
    // A detached projectile can connect during a different instance of the same move.
    for(int stale:{0,1}) {
        setup(4,15,0,1,45000);CHECK(sim.preview_begin(0,15));
        auto& a=attacker();auto& b=defender();auto& m=sim.moves[4][15];
        m.v[ActionType]=0;m.v[ProjectileKind]=2;m.v[ProjectileWidth]=m.v[ProjectileHeight]=11000;
        sim.world.projectiles[0]={20,0,4,15,a.attack_serial-stale,b.x,6000,0,0,1,1,0,1};
        tick();CHECK(a.contact_count==1&&bool(a.special_hit)==!stale);
        motion();while(sim.world.hitstop)tick();tick();CHECK((a.move==SUPER_SLOTS[4][0])==!stale);
    }
    // Both ends of Shark's aerial hook route can confirm without enabling a raw air super.
    for(int slot:{29,31}) {
        setup(4,slot,0,1,50000);attacker().y=defender().y=12500;
        CHECK(sim.can_cancel(4,slot,12,NormalHit)&&!sim.can_cancel(4,slot,12,Blocked));
        CHECK(sim.preview_begin(0,slot));attacker().age=sim.moves[4][slot].v[Startup]-1;
        tick();CHECK(attacker().special_hit);
        motion();while(sim.world.hitstop)tick();tick();
        CHECK(attacker().move==12&&sim.world.super_time>0&&attacker().y>0);
        while(sim.world.super_time)tick();
        int left=100;while(left-->0&&!sim.world.pair.kind&&attacker().move==12)tick();
        CHECK(sim.world.pair.kind==SuperCapture||attacker().contact_count>0);
    }
    setup(4,12,0,1,40000);attacker().y=45000;motion();CHECK(attacker().move!=12);
    for(int c=0;c<CHARACTER_COUNT;++c) for(int slot=0;slot<MOVE_COUNT;++slot){
        auto& m=sim.moves[c][slot];if(!m.v[Enabled]||m.v[Category]!=Special||is_super(m))continue;
        for(int super:SUPER_SLOTS[c]) {
            auto& target=sim.moves[c][super];
            if(m.v[StanceRequired]&&target.v[StanceRequired]&&m.v[StanceRequired]!=target.v[StanceRequired])continue;
            CHECK(sim.can_cancel(c,slot,super,NormalHit)&&sim.can_cancel(c,slot,super,CounterHit));
            CHECK(!sim.can_cancel(c,slot,super,Blocked)&&!sim.can_cancel(c,slot,super,NoContact));
        }
    }
}
static void prepare_capture(int c,int slot) {
    if(c==0&&slot==16){defender().y=16000;defender().vy=300;}
    if(c==3&&(slot==31||slot==40))attacker().stance=1;
    if(c==5&&(slot==45||slot==46)){defender().bleed_time=650;defender().bleed_source=14;defender().grey_life=70;}
    CHECK(sim.preview_begin(actor,slot));
}
static void capture_finishers() {
    struct Pick { int character,move; bool swaps; };
    const Pick finishers[]={{0,16,false},{0,31,false},{1,12,false},{2,12,false},{3,12,false},{3,31,false},
        {4,12,false},{4,14,true},{5,12,false},{5,31,false},{0,14,false},{0,15,true},{5,45,false},{5,46,false},{3,40,false}};
    for(auto pick:finishers) for(int p:{0,1}) for(int side:{-1,1}) for(bool near:{false,true}){
        int x=near?(pick.swaps?(side>0?5000:95000):(side>0?86000:14000)):50000;
        setup(pick.character,pick.move,p,side,x);
        prepare_capture(pick.character,pick.move);
        int bound=150;while(!sim.world.pair.kind&&!attacker().grab_time&&bound-->0) tick();
        CHECK(bound>0);if(bound<=0)continue;
        const auto captured=sim.world;
        auto release=[&](){
            int left=350;
            while((sim.world.pair.kind||attacker().grab_time)&&!sim.world.wall_break_time&&left-->0) tick();
            CHECK(left>0&&!sim.world.pair.kind&&!attacker().grab_time);
        };
        release();CHECK(attacker().last_damage>0);
        CHECK(bool(sim.world.wall_break_time)==near);
        if(near&&sim.world.wall_break_time) {
            const int wall=pick.swaps?-side:side;
            CHECK(sim.world.wall_break_actor==p&&sim.world.wall_break_side==wall);
            CHECK(sim.world.wall_health[0]==sim.rules.wall_threshold&&sim.world.wall_health[1]==sim.rules.wall_threshold);
            CHECK(defender().health==1000-attacker().last_damage-sim.rules.wall_break_damage);
            auto hash=sim.checksum();sim.world=captured;release();CHECK(sim.checksum()==hash);
            while(sim.world.wall_break_time)tick();
            CHECK(attacker().x==wall_restart_x(wall,true)&&defender().x==wall_restart_x(wall,false));
            CHECK(attacker().reaction==Free&&defender().reaction==Free&&attacker().stun==0&&defender().stun==0);
        }
    }
    // A close ordinary throw pays its normal damage even at a pristine wall.
    for(int c=0;c<6;++c) {
        setup(c,FORWARD_THROW,0,1,88300);defender().x=attacker().x+6000;
        CHECK(sim.preview_begin(0,FORWARD_THROW));
        for(int i=0;i<210&&!sim.world.wall_break_time;++i)tick();
        CHECK(!sim.world.wall_break_time);
        CHECK(attacker().last_damage>0);
    }
}
static void projectile_finishers() {
    for(int c:{1,2}) for(int side:{-1,1}) for(int offset:{0,FINISHER_WALL_RANGE,FINISHER_WALL_RANGE+1}) for(bool guarded:{false,true}){
        setup(c,31,0,side,50000);
        const int edge=side>0?97400:2600;
        defender().x=edge-side*offset;
        sim.mobility[2].v[BackWalkSpeed]=0;
        auto& m=sim.moves[c][31];m.v[ProjectileKind]=2;m.v[ProjectileWidth]=m.v[ProjectileHeight]=18000;
        m.v[GroundHitSpeed]=m.v[AirHitSpeed]=m.v[Launch]=m.v[AirLaunch]=m.v[Pushback]=m.v[BlockPushback]=0;
        // Spawn an actual collision on each pulse, independent of the caster's current action.
        int count=c==2?3:1;
        auto& q=sim.world.projectiles[0];q={170,0,c,31,7,defender().x-side*300,7000,0,0,side,count,0,3};
        const int guard=guarded?(side>0?Right:Left):0;
        for(int i=0;i<count;++i) {
            q.cooldown=0;sim.world.hitstop=0;tick(0,guard);
            CHECK(attacker().contact_count==i+1);
            CHECK(bool(sim.world.wall_break_time)==(i+1==count&&!guarded&&offset<=FINISHER_WALL_RANGE));
        }
    }
}
static void guard_and_expiration() {
    // A guarded/armored projectile does not confirm a super, even when it costs life.
    setup(4,15,0,1,40000);
    auto& a=attacker();auto& b=defender();
    CHECK(sim.preview_begin(0,15));
    b.character=0;CHECK(sim.preview_begin(1,28));b.armor_left=1;
    auto& special=sim.moves[4][15];special.v[ActionType]=0;special.v[ProjectileKind]=2;
    special.v[ProjectileWidth]=10000;special.v[ProjectileHeight]=4000;
    sim.world.projectiles[0]={20,0,4,15,a.attack_serial,b.x,9000,0,0,1,1,0,1};
    tick();CHECK(!a.special_hit&&b.armor_left==0&&b.health<1000);
    motion();while(sim.world.hitstop)tick();tick();CHECK(a.move!=12);

    // The field can naturally end after a hit with spare pulses. Guard,
    // a successful escape and interrupting the caster each prevent the break.
    for(int mode=0;mode<4;++mode) {
        setup(2,31,0,1,52000);defender().x=95000;
        auto& m=sim.moves[2][31];m.v[ProjectileHeight]=m.v[ProjectileWidth]=12000;
        auto& q=sim.world.projectiles[0];q={80,0,2,31,9,95000,8000,0,0,1,3,0,3};
        tick(0,mode==1?Right:0);CHECK(!sim.world.wall_break_time&&attacker().contact_count==1);
        CHECK(bool(q.finisher_hit)==(mode!=1));
        while(sim.world.hitstop) tick();
        q.x=60000;q.life=1;
        if(mode==2)defender().x=50000;
        if(mode==3){m.v[ProjectilePersist]=0;attacker().stun=8;}
        auto before=sim.world;tick();
        CHECK(bool(sim.world.wall_break_time)==(mode==0));
        auto hash=sim.checksum();sim.world=before;tick();CHECK(hash==sim.checksum());
    }
    // Starting on a splat cannot break a cinematic early. Undertow crosses
    // back into the pitch and checks its release position, even on a depleted wall.
    for(int c:{1,4}) {
        const int slot=c==1?12:14;
        setup(c,slot,0,1,88000);defender().x=97400;defender().y=2000;
        defender().reaction=WallSplat;defender().wall_side=1;defender().wall_time=60;
        sim.world.wall_health[1]=0;prepare_capture(c,slot);
        for(int i=0;i<100&&!sim.world.pair.kind;++i)tick();
        CHECK(sim.world.pair.kind==SuperCapture&&!sim.world.wall_break_time);
        int last=0;
        while(sim.world.pair.kind&&!sim.world.wall_break_time){last=sim.world.pair.clock;tick();}
        CHECK(last==sim.moves[c][slot].v[GrabFrames]-1&&bool(sim.world.wall_break_time)==(c==1));
    }
    // Super finish pays once on KO; the travel and landing complete before results.
    setup(1,12,0,1,86000);defender().health=1;prepare_capture(1,12);
    for(int i=0;i<360&&!sim.world.wall_break_time;++i)tick();
    CHECK(sim.world.wall_break_time&&sim.world.winner==-1&&defender().health==0);
    while(sim.world.wall_break_time>1)tick();
    CHECK(sim.world.winner==-1);tick();CHECK(sim.world.winner==0);
    CHECK(defender().reaction==Downed && !defender().y && sim.world.victory_phase==BeforeVictory);
    for(int i=0;i<DEFEAT_HOLD_TICKS+VICTORY_TICKS+2;++i) {
        tick();
        CHECK(!defender().y && defender().reaction==Downed);
    }
    CHECK(sim.world.victory_phase==VictoryComplete);
    for(int slot:{14,15}){
        setup(0,slot,0,1,slot==14?86000:5000);prepare_capture(0,slot);
        for(int i=0;i<90&&!sim.world.pair.kind;++i)tick();
        CHECK(sim.world.pair.kind==GrapplerCapture);sim.world.remaining=1;
        while(sim.world.pair.kind&&sim.world.winner<0)tick();
        CHECK(sim.world.wall_break_time&&sim.world.winner<0);
        while(sim.world.wall_break_time)tick();
        CHECK(sim.world.winner==0);
    }
}
int main(){
    special_cancels();capture_finishers();projectile_finishers();guard_and_expiration();
    std::printf("Wall finishers: %d checks, %d failures\n",checks,failures);return failures?1:0;
}
