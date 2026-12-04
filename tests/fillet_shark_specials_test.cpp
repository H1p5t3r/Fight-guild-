#include "../core/fight.h"
#include <cstdio>
#include <cstdlib>
#include <initializer_list>
using namespace fight;
static Simulation sim;
static void check(bool ok,const char* message) {
    if(ok) return;
    auto& a=sim.world.players[0]; auto& b=sim.world.players[1];
    std::fprintf(stderr,"%s (frame %d, move %d age %d y %d, defender HP %d stun %d advantage %d)\n",
                 message,sim.world.frame,a.move,a.age,a.y,b.health,b.stun,b.block_advantage);
    std::exit(1);
}
static void reset(int character,int distance,int facing=1) {
    sim.reset(character,character==5?4:5,0,0);
    auto& a=sim.world.players[0]; auto& b=sim.world.players[1];
    a.x=50000; b.x=a.x+distance*facing; a.facing=facing; b.facing=-facing;
}
static void quarter_circle(bool forwards,int button,int facing=1) {
    const int dir=(forwards==(facing>0))?Right:Left;
    sim.step(Down,0); sim.step(Down|dir,0); sim.step(dir|button,0);
}
static void arcs() {
    for(int facing:{-1,1}) for(int branch:{ARC_LOW,ARC_OVERHEAD,ARC_DIVE,ARC_FEINT}) {
        for(int active_offset=0;active_offset<3;++active_offset) {
            reset(5,40000,facing);
            quarter_circle(false,S,facing);
            auto& a=sim.world.players[0]; auto& b=sim.world.players[1];
            check(a.move==ARC_ENTRY,"214S enters the flip");
            int choice=branch==ARC_OVERHEAD?Down|K:branch==ARC_DIVE?K:branch==ARC_FEINT?P:0;
            for(int t=2;t<=16;++t) sim.step(t==9?choice:0,0);
            check(a.y==5800 && a.move==ARC_ENTRY,"shared launch reaches the apex");
            auto saved=sim.world;
            sim.step(0,0);
            auto expected=sim.checksum();
            check(a.move==branch && a.y==5800,"apex resolves the latched input");
            sim.world=saved; sim.step(0,0); check(sim.checksum()==expected,"branch rollback");
            auto& m=sim.moves[5][branch];
            if(branch==ARC_FEINT) {
                b.x=a.x+facing*6400;
                while(a.move>=0) sim.step(0,0);
                check(!sim.world.pair.kind&&b.health==1000&&!a.y,"empty lands harmlessly");
                continue;
            }
            const int guard=(facing>0?Right:Left)|(branch==ARC_LOW?Down:0);
            while(a.age<m.v[Startup]-1+active_offset) {
                sim.step(0,0);
                if(branch==ARC_OVERHEAD) check(a.y>0,"overhead startup and contacts are airborne");
            }
            b.x=a.x+facing*6400; sim.step(0,guard);
            check(a.event==Blocked&&b.guarding,"branch blocked at chosen active frame");
            const int target=branch==ARC_OVERHEAD?-12:branch==ARC_LOW?-5:-8;
            check(b.block_advantage==target,"exact advantage at every contact frame");
            int defender_free=-1,attacker_free=-1;
            for(int n=0;n<100 && attacker_free<0;++n) {
                if(branch==ARC_OVERHEAD && a.age>=16 && a.age<=18) check(a.y>0,"overhead stays airborne during contact and hitstop");
                if(!b.stun&&!sim.world.hitstop&&defender_free<0) defender_free=n;
                if(a.move<0&&!sim.world.hitstop) {attacker_free=n;break;}
                sim.step(0,guard);
            }
            check(defender_free>=0 && defender_free-attacker_free==target,"measured actionable frame difference");
            check(a.y==0,"landed before completion");
        }
    }
}
static void routes_and_bleed() {
    for(int m=0;m<MOVE_COUNT;++m) {
        const auto& a=sim.moves[5][m];
        if(!a.v[Enabled]||(a.v[Category]!=Normal&&a.v[Category]!=Command)) continue;
        check(sim.can_cancel(5,m,ARC_ENTRY,true)==sim.can_cancel(5,m,14,true),"same contact routes as Fillet's grounded special");
        check(!sim.can_cancel(5,m,ARC_ENTRY,false),"no new whiff routes");
    }
    for(int block:{0,1}) {
        reset(5,6300); auto& a=sim.world.players[0];
        sim.step(P,0);
        for(int n=0;n<10&&!a.contact;++n) sim.step(0,block?Right:0);
        check(a.contact,"5P connected");quarter_circle(false,S);
        for(int n=0;n<18 && a.move!=ARC_ENTRY;++n) sim.step(0,0);
        check(a.move==ARC_ENTRY,"buffered normal cancel on hit or guard");
    }
    for(int source:{0,11,14}) for(int fd:{0,1}) {
        reset(5,7000);auto& b=sim.world.players[1];
        b.bleed_source=14;b.bleed_time=420;b.grey_life=20;b.momentum=10000;
        check(sim.preview_begin(0,source),"bleed test move starts");
        while(sim.world.players[0].age<sim.moves[5][source].v[Startup]-1)sim.step(0,0);
        sim.step(0,Right|(fd?Faultless:0));check(b.guarding,"bleed test blocked");
        check(b.grey_life==20+(fd?0:sim.moves[5][source].v[Damage]*(source==14?20:50)/100),"grey amount by category and FD");
    }
    for(int cash:{VAULT_CASHOUT,SKIM_CASHOUT}) for(int grey:{0,59,160}) {
        reset(5,8200);auto& b=sim.world.players[1];
        b.bleed_source=14;b.bleed_time=420;b.grey_life=grey;
        check(sim.preview_begin(0,cash),"cashout starts");
        for(int n=0;n<140&&b.health==1000;++n) sim.step(0,0);
        check(b.health==1000-80-grey&&!b.bleed_source,"both cashouts pay 80 plus reserve exactly once");
    }
}
static void waves() {
    for(int facing:{-1,1}) {
        reset(4,43000,facing);quarter_circle(true,P,facing);
        auto& a=sim.world.players[0];auto& b=sim.world.players[1];
        const int origin=a.x;
        for(int t=1;t<=54;++t) {
            if(t>1) sim.step(0,0);
            if(t<54) check(a.move==15,"cast recovery lasts 54 frames");
            if(t==7) check(sim.world.projectiles[0].life>0,"independently committed on F7");
            const bool active=t>=16&&t<=45;
            check((sim.get(-2,0)>0)==active && sim.box_count(0,ProjectileBox)==int(active),"visible only on the 30 active ticks");
            if(active) check(sim.get(-2,2)==origin+facing*(5500+(t-16)/6*5700),"one advancing crest per six ticks");
            if(t==10||t==28) {
                auto saved=sim.world;sim.step(0,0);auto h=sim.checksum();
                sim.world=saved;sim.step(0,0);check(sim.checksum()==h,"wave rollback");sim.world=saved;
            }
        }
        check(a.move<0&&b.health==1000,"cast ends on frame 54");
        for(int phase=0;phase<5;++phase) for(int block:{0,1}) {
            reset(4,43000,facing);quarter_circle(true,P,facing);
            const int hit=16+phase*6;
            for(int t=2;t<hit;++t)sim.step(0,0);
            b.x=a.x+facing*(5500+phase*5700);const int guard=facing>0?Right:Left;
            sim.step(0,block?guard:0);
            if(block) {
                check(b.guarding&&b.block_advantage==-12+phase*6,"distance-dependent wave advantage");
            } else {
                check(b.health==1000-(40-phase*5)&&!sim.get(-2,0),"one hit with damage for this stage");
                int owner_free=-1,victim_free=-1;
                for(int n=0;n<180 && victim_free<0;++n) {
                    if(a.move<0&&!sim.world.hitstop&&owner_free<0)owner_free=n;
                    if(!b.stun&&b.reaction==Free&&!sim.world.hitstop){victim_free=n;break;}
                    sim.step(0,0);
                }
                if(phase==0)check(victim_free-owner_free==35,"point-blank knockdown advantage +35");
                check(b.health==1000-(40-phase*5),"subsequent crests cannot rehit");
            }
        }
    }
}
static void counterplay() {
    // The two guards are distinct. A throw chord during the flip only feints.
    for(int branch:{ARC_LOW,ARC_OVERHEAD,ARC_FEINT}) {
        reset(5,40000); quarter_circle(false,S);
        auto& a=sim.world.players[0];auto& b=sim.world.players[1];
        for(int t=2;t<=17;++t) sim.step(t==8?(branch==ARC_OVERHEAD?(Down|K):branch==ARC_FEINT?(P|K):0):0,0);
        check(a.move==branch&&!sim.world.pair.kind,"flip has no grab choice");
        if(branch==ARC_FEINT) continue;
        while(a.age<sim.moves[5][branch].v[Startup]-1)sim.step(0,0);
        b.x=a.x+6200;
        sim.step(0,Right|(branch==ARC_OVERHEAD?Down:0));
        check(!b.guarding && b.health==1000-sim.moves[5][branch].v[Damage],"wrong guard loses the high/low");
    }
    // Before the projectile is committed, hitting Shark removes the cast.
    // After commitment the first crest still appears even while Shark reels.
    for(int interrupt:{5,8}) {
        reset(4,6200); quarter_circle(true,P);
        auto& a=sim.world.players[0];auto& b=sim.world.players[1];
        while(a.age<interrupt-1)sim.step(0,0);
        check(sim.preview_begin(1,0),"set up interrupting jab");
        b.age=sim.moves[5][0].v[Startup]-1;sim.step(0,0);
        check(a.health<1000 && a.move<0,"cast interrupted by real strike");
        for(int t=0;t<80;++t)sim.step(0,0);
        check((b.health<1000)==(interrupt>=7),"frame-seven independent wave commitment");
    }
    reset(4,43000);quarter_circle(true,P);
    auto& a=sim.world.players[0];auto& b=sim.world.players[1];
    while(a.age<15)sim.step(0,0);
    b.x=a.x+6400;b.y=3500;b.vy=0;sim.step(0,Right);
    check(b.guarding&&b.health==997,"ground wave is air-blockable");
    reset(4,42000);quarter_circle(true,P);
    while(a.age<18)sim.step(0,0);
    // Mirror the live crest as an opposing one-durability shot.
    auto shot=sim.world.projectiles[0];shot.owner=1;shot.facing=-1;shot.vx=-shot.vx;
    sim.world.projectiles[1]=shot;
    sim.step(0,0);
    check(sim.world.projectiles[0].life==0&&sim.world.projectiles[1].life==0,"one-clash projectile durability");
    reset(5,6300);b.bleed_source=14;b.bleed_time=420;b.grey_life=159;
    sim.preview_begin(0,0);a.age=sim.moves[5][0].v[Startup]-1;
    sim.step(0,Right);check(b.grey_life==160,"blocked normals respect the grey cap");
    reset(5,6300);b.health=23;b.bleed_source=14;b.bleed_time=420;b.grey_life=18;
    sim.preview_begin(0,0);a.age=sim.moves[5][0].v[Startup]-1;
    sim.step(0,Right);check(b.grey_life==22&&b.health==23,"blocked normals cannot reserve the last real HP");
}
int main() {
    sim.defaults();arcs();routes_and_bleed();waves();counterplay();
    std::puts("Fillet branches, airborne contacts, punish windows, bleed, cashouts and Shark's five wave phases passed.");
}
