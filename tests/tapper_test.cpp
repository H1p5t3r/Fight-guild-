#include "legacy_fillet_data.h"
#include "../core/fight.h"
#include <cstdio>
#include <initializer_list>
using namespace fight;
static int checks=0,failures=0;
#define CHECK(x) do {++checks;if(!(x)){std::fprintf(stderr,"Tapper FAIL %d: %s\n",__LINE__,#x);++failures;}} while(0)
static void setup(Simulation& s){legacy_fillet::defaults(s);s.reset(3,4,0,0);s.preview_place(0,40000,0,10000);s.preview_place(1,47000,0,10000);}
static void ticks(Simulation& s,int n,int a=0,int b=0){while(n-->0)s.step(a,b);}
static void thaw(Simulation& s){while(s.world.hitstop)s.step(0,0);}
static void hit(Simulation& s,int move,int guard=0){s.preview_begin(0,move);s.world.players[0].age=s.moves[3][move].v[Startup]-1;s.step(0,guard);}
static void inputs_and_stance(){
 Simulation s;setup(s);auto& a=s.world.players[0];auto& b=s.world.players[1];
 s.step(S,0);CHECK(a.move==CLOSE_SLASH);setup(s);b.x=60000;s.step(S,0);CHECK(a.move==2);
 setup(s);a.stance=1;s.step(S,0);CHECK(a.move==STANCE_S);CHECK(s.can_cancel(3,STANCE_S,STANCE_S,1));
 CHECK(s.can_cancel(3,STANCE_S,STANCE_HS,1));CHECK(s.can_cancel(3,STANCE_HS,STANCE_K,1));CHECK(s.can_cancel(3,STANCE_K,STANCE_EXIT,1));CHECK(!s.can_cancel(3,STANCE_K,STANCE_K,1));
 setup(s);a.stance=1;hit(s,STANCE_S,Right);CHECK(b.guarding);thaw(s);s.step(Down|D,Right);CHECK(a.move==STANCE_EXIT&&!a.stance);
 ticks(s,11);CHECK(a.move<0);CHECK(s.box_count(0,HitBox)==0);
 // Stance never grants either ordinary guard or Faultless Defense.
 setup(s);a.stance=1;s.preview_begin(1,0);b.age=s.moves[4][0].v[Startup]-1;s.step(Left|Faultless,0);CHECK(a.health<1000&&!a.guarding&&!a.faultless&&!a.stance);
 // Real 236D input; ordinary P+K cannot substitute for the stance command throw.
 setup(s);a.stance=1;s.step(Down,0);s.step(Down|Right,0);s.step(Right|D,0);CHECK(a.move==STANCE_THROW);
 setup(s);a.stance=1;s.step(Right|P|K,0);CHECK(a.move!=FORWARD_THROW&&a.move!=STANCE_THROW);
 // Step dash moves for a finite time and carries momentum into an attack.
 setup(s);b.x=85000;s.step(Dash,0);CHECK(a.dash_kind==StepDash&&!a.running);ticks(s,4);int x=a.x;s.step(P,0);CHECK(a.move==0&&a.x>x&&a.vx>0);
}
static void captures(){
 Simulation s;setup(s);auto& a=s.world.players[0];auto& b=s.world.players[1];
 hit(s,13);CHECK(b.reaction==Captured&&a.grab_time>0&&b.health==1000&&s.get(-1,21)==0);thaw(s);ticks(s,s.moves[3][13].v[GrabFrames]);
 CHECK(a.stance==1&&b.health==935&&a.contact_count==1);CHECK(b.knockdown==SoftKnockdown);
 setup(s);s.moves[3][13].v[ArtPose]=s.moves[3][13].v[FinishArtPose]=0;hit(s,13);CHECK(s.get(0,30)>=0&&s.box_count(0,HurtBox)>0);
 setup(s);hit(s,13,Right);CHECK(b.guarding&&!a.stance&&!a.grab_time);
 for(int immune=0;immune<4;++immune){
  setup(s);a.stance=1;if(immune==1){b.stun=10;b.guarding=1;}if(immune==2)b.throw_grace=5;if(immune==3)b.y=10000;
  hit(s,STANCE_THROW,Right);CHECK((b.reaction==Captured)==(immune==0));
 }
 setup(s);a.stance=1;hit(s,STANCE_THROW,Right);CHECK(b.health==1000);thaw(s);ticks(s,s.moves[3][STANCE_THROW].v[GrabFrames]);CHECK(b.health==860&&a.stance&&a.contact_count==1&&b.knockdown==HardKnockdown);
 setup(s);hit(s,BACK_THROW);while(s.world.pair.kind||s.world.hitstop)s.step(0,0);ticks(s,s.moves[3][BACK_THROW].v[GrabFrames]);CHECK(a.x>b.x&&a.stance&&b.knockdown==HardKnockdown);
 setup(s);a.y=b.y=15000;b.x=a.x-7000;s.preview_begin(0,AIR_BACK_THROW);ticks(s,5);CHECK(b.health==840&&b.knockdown==HardKnockdown);
 // Real air back throw input takes priority over the P+K FD chord.
 setup(s);a.y=b.y=15000;s.step(Left|P|K,0);CHECK(a.move==AIR_BACK_THROW&&!a.faultless);ticks(s,4);CHECK(b.health==840&&b.knockdown==HardKnockdown);
}
static void guard_and_reactions(){
 Simulation s;setup(s);auto& a=s.world.players[0];auto& b=s.world.players[1];
 b.x=75000;s.step(S,0);ticks(s,30,S);CHECK(a.move==HELD_GUARD&&a.age==4);s.step(S|Hs,0);CHECK(a.move==GUARD_ATTACK&&a.armor_left==1);
 setup(s);b.x=75000;s.moves[3][HELD_GUARD].v[Enabled]=0;s.step(S,0);ticks(s,30,S);CHECK(a.move==2);
 setup(s);b.x=75000;s.moves[3][GUARD_ATTACK].v[Enabled]=0;s.step(S,0);ticks(s,30,S);s.step(S|Hs,0);CHECK(a.move==HELD_GUARD);
 setup(s);s.preview_begin(0,HELD_GUARD);a.age=4;s.preview_begin(1,0);b.age=s.moves[4][0].v[Startup]-1;s.step(S,0);CHECK(a.move==HELD_GUARD&&a.health==1000&&!a.stun&&s.get(-1,21)==1);
 setup(s);s.moves[4][5].v[HitLevel]=1;s.preview_begin(0,HELD_GUARD);a.age=4;s.preview_begin(1,5);b.age=s.moves[4][5].v[Startup]-1;s.step(S,0);CHECK(a.health<1000&&a.move<0);
 setup(s);s.preview_begin(0,GUARD_ATTACK);s.preview_begin(1,0);b.age=s.moves[4][0].v[Startup]-1;s.step(0,0);CHECK(a.health<1000&&a.move==GUARD_ATTACK&&!a.stun&&a.armor_left==0&&s.get(-1,21)==1);
 setup(s);hit(s,8);CHECK(b.reaction==Crumpled&&b.crumple_time==28);
 setup(s);b.y=10000;b.move=0;b.age=0;hit(s,8);CHECK(b.knockdown==HardKnockdown);
 setup(s);s.moves[4][5].v[HitLevel]=1;a.move=22;a.age=8;b.move=5;b.age=s.moves[4][5].v[Startup]-1;s.step(0,0);CHECK(a.health==1000);
 // Low projectiles respect the sweep window, and captured pairs cannot be hit mid-sequence.
 for(int scenario=0;scenario<3;++scenario){
  setup(s);const int owner=scenario==2?0:1;auto& shot=s.moves[owner?4:3][0];shot.v[ProjectileKind]=2;shot.v[ProjectilePersist]=1;shot.v[ProjectileWidth]=16000;shot.v[ProjectileHeight]=18000;shot.v[HitLevel]=1;
  s.world.projectiles[0]={20,owner,owner?4:3,0,1,owner?a.x:b.x,6000,0,0,-1,1,0,1};
  if(scenario==0){a.move=22;a.age=8;}else{a.stance=1;hit(s,STANCE_THROW);}
  s.step(0,0);if(scenario==0)CHECK(a.health==1000);else { CHECK(b.reaction!=Captured&&!a.grab_time);CHECK(scenario==1?a.health<1000:b.health<1000); }
 }
 // A spent wall bounces once; depleted wall takes priority and splats.
 for(int empty=0;empty<2;++empty){setup(s);b.x=98000;b.y=5000;b.reaction=AirReel;b.stun=20;b.vx=900;b.knockback_left=5000;b.bounce_wall=800;s.world.wall_health[1]=empty?0:1000;s.step(0,0);if(empty)CHECK(b.reaction==WallSplat);else CHECK(b.vx==-800&&b.bounce_wall==0&&s.world.wall_health[1]==100);}
 setup(s);b.y=100;b.vy=-200;b.stun=10;b.reaction=AirReel;b.bounce_ground=1000;s.step(0,0);CHECK(b.y>0&&b.vy==1000&&b.bounce_ground==0);
}
static void multi_dive_and_snapshots(){
 Simulation s,copy;setup(s);auto& a=s.world.players[0];auto& b=s.world.players[1];
 a.y=b.y=16000;s.mobility[3].v[Gravity]=s.mobility[4].v[Gravity]=0;
 s.moves[3][19].v[AirPushback]=0;s.moves[3][19].v[AirLaunch]=0;s.preview_begin(0,19);
 ticks(s,55);CHECK(a.contact_count==2&&a.combo==2);
 setup(s);a.y=20000;a.vy=500;a.vx=400;s.preview_begin(0,21);int y=a.y;ticks(s,10);CHECK(a.y==y&&a.vy==0&&a.vx==0);
 for(int n=0;n<160&&a.y>0;++n){s.step(0,0);}CHECK(a.y==0&&a.move==21);ticks(s,20);CHECK(a.move<0);
 setup(s);a.stance=1;hit(s,STANCE_THROW);ticks(s,7);copy=s;for(int i=0;i<100;++i){s.step(0,0);copy.step(0,0);CHECK(s.checksum()==copy.checksum());}
 s.reset(3,4,0,0);CHECK(!a.stance&&!a.grab_time&&a.grab_owner==-1);
 for(int c=0;c<CHARACTER_COUNT;++c)for(int m=0;m<MOVE_COUNT;++m)CHECK(s.moves[c][m].v[Startup]>=startup_minimum(s.moves[c][m]));
}
static void dempsey_steps() {
    Simulation s;
    s.defaults();
    constexpr int step_frames=20;
    constexpr int pair_frames=2*step_frames;
    for(int player:{0,1}) for(int side:{-1,1}) {
        auto& tapper=s.world.players[player];
        auto& opponent=s.world.players[1-player];
        const int back=side>0?Left:Right;
        auto place=[&](int gap,bool stance=true) {
            s.reset(player?4:3,player?3:4,0,0);
            s.preview_place(player,50000-side*gap/2,0,0);
            s.preview_place(1-player,50000+side*gap/2,0,0);
            tapper.stance=stance;
        };
        auto step=[&](int press,int response=0) {
            if(player) s.step(response,press); else s.step(press,response);
        };

        // The free step covers the same exact distance on either side of the stage.
        place(40000);
        int origin=tapper.x;
        int travel[step_frames+1]{};
        for(int t=1;t<=step_frames;++t) {
            step(t==1?Dash:0);
            travel[t]=(tapper.x-origin)*side;
            const int speed=travel[t]-travel[t-1];
            CHECK(tapper.dash==step_frames-t && speed>=0 && speed<=800);
            if(t>10) CHECK(speed<=travel[t-1]-travel[t-2]);
        }
        CHECK(travel[1]>0 && travel[10]==7700 && travel[17]<10800);
        CHECK(travel[18]==10800 && travel[19]==10800 && travel[20]==10800);
        step(0); CHECK(tapper.x==origin+side*10800 && !tapper.dash);

        // Buffer the next absolute-direction double tap while facing is changing.
        // Replaying an overlapping snapshot must reproduce positions, input consumption and facing.
        place(9500); origin=tapper.x;
        auto advance_pair=[&](int t) { step(t==0?Dash:(t==14||t==18?back:0)); };
        for(int t=0;t<15;++t) advance_pair(t);
        auto saved=s.world;
        for(int t=15;t<pair_frames;++t) {
            advance_pair(t);
            const bool first=t<step_frames;
            const int displacement=first?travel[t+1]:10800-travel[t+1-step_frames];
            CHECK(tapper.x==origin+side*displacement);
            if(t==step_frames-1||t==pair_frames-1) {
                CHECK(tapper.dash==0 && tapper.facing==(first?-side:side));
                CHECK((tapper.x-opponent.x)*side*(first?1:-1)>0);
                Box a=s.box(player,PushBox),b=s.box(1-player,PushBox);
                CHECK(a.right<=b.left||b.right<=a.left);
            }
        }
        auto expected=s.checksum();
        s.world=saved;
        for(int t=15;t<pair_frames;++t) advance_pair(t);
        CHECK(s.checksum()==expected);
        step(Hs); CHECK(tapper.move==STANCE_HS && tapper.facing==side);

        // A low can reach from the far side, including when pressed before the step finishes.
        for(int dash_ticks:{14,18,step_frames}) for(int correct=0;correct<=1;++correct) {
            place(9500);
            for(int t=0;t<dash_ticks;++t) step(t==0?Dash:0);
            CHECK(tapper.facing==-side);
            const int wrong_guard=side>0?Right:Left;
            for(int t=0;t<16;++t) step(t==0?K:0,Down|(correct?back:wrong_guard));
            CHECK(correct ? (opponent.guarding && opponent.health==1000) : opponent.health<1000);
        }

        // Short approaches, the ordinary forward step, and stance backsteps do not cross.
        place(13000);
        for(int t=0;t<step_frames;++t) step(t==0?Dash:0);
        CHECK((opponent.x-tapper.x)*side>0 && !tapper.dash);
        place(40000,false); origin=tapper.x;
        for(int t=0;t<16;++t) step(t==0?Dash:0);
        CHECK(tapper.x==origin+side*14400 && !tapper.dash);
        place(7500,false);
        for(int t=0;t<16;++t) step(t==0?Dash:0);
        CHECK((opponent.x-tapper.x)*side>0);
        place(9500); origin=tapper.x;
        for(int t=0;t<14;++t) step(t==0?(back|Dash):0);
        CHECK(tapper.x==origin-side*11200 && !tapper.dash);

        // Keep a cornered opponent's occupied side when there is no room behind them.
        place(9500);
        s.preview_place(1-player,side>0?100000:0,0,0);
        s.preview_place(player,opponent.x-side*8000,0,0);
        for(int t=0;t<step_frames;++t) step(t==0?Dash:0);
        CHECK(tapper.x>=0 && tapper.x<=100000 && opponent.x>=0 && opponent.x<=100000);
        CHECK((opponent.x-tapper.x)*side>0 && tapper.facing==side);
        Box a=s.box(player,PushBox),b=s.box(1-player,PushBox);
        CHECK(a.right<=b.left||b.right<=a.left);

        // Body passage does not protect against an opponent's live throw.
        place(8500);
        step(Dash,back|P|K); step(0);
        CHECK((s.world.pair.kind!=0 && s.world.pair.owner==1-player) || tapper.reaction==Captured);
    }
    // Simultaneous steps have no player priority.
    s.reset(3,3,0,0);
    s.preview_place(0,45000,0,0); s.preview_place(1,55000,0,0);
    s.world.players[0].stance=s.world.players[1].stance=1;
    for(int i=0;i<step_frames;++i) s.step(i?0:Dash,i?0:Dash);
    CHECK(s.world.players[0].x==55800 && s.world.players[1].x==44200);
    CHECK(s.world.players[0].facing==-1 && s.world.players[1].facing==1);

    // Odd Workshop lengths keep the three-quarter distance at centipixel precision.
    s.reset(3,4,0,0); auto& tapper=s.world.players[0]; tapper.stance=1;
    s.preview_place(0,20000,0,0);s.preview_place(1,80000,0,0);
    s.mobility[3].v[StepFrames]=15; s.mobility[3].v[StepSpeed]=901;
    for(int i=0;i<18;++i) s.step(i?0:Dash,0); // 15 regular ticks scale to a 19-tick stance step.
    CHECK(tapper.dash==1);
    s.step(0,0);
    CHECK(!tapper.dash && tapper.x==20000+(15*901*3+2)/4);
}
int main(){dempsey_steps();inputs_and_stance();captures();guard_and_reactions();multi_dive_and_snapshots();std::printf("Tapper kit: %d checks, %d failures\n",checks,failures);return failures?1:0;}
