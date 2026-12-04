import {upgradeStepDrive} from './step-drive.mjs';
import {upgradeComboPhysics,COMBO_RULES} from './combo-rules.mjs';
import {upgradeLineDrive,upgradePullDrive} from './line-drive.mjs';
import {packExtension,unpackExtension,upgradeExtensions,defaultExtensionArt,migrationDefaults} from './extensions.mjs';
import {upgradeCharges} from './charge-data.mjs';
import {upgradeStartupRules} from './startup-rules.mjs';
import {upgradeStances} from './stance-data.mjs';
import {upgradeMechanics} from './mechanics-data.mjs';
import {upgradeAirDash,upgradeMovement} from './movement-data.mjs';
import {upgradeHurtMasks,HURT_PHASES,validateHurtboxes,packHurtboxes,unpackHurtboxes} from './hurtboxes.mjs';
import {validateHitTimeline,packHitKey,unpackHitKey,upgradeHitboxes,HIT_KEY_FIELDS} from './hitboxes.mjs';
export const BUTTONS = ['P', 'K', 'S', 'Hs', 'D'];
export const MOVE_IDS = ['5P','5K','5S','5Hs','2P','2K','2S','2Hs','6P','6K','6S','6Hs','6D','5D','236P','236S','623Hs','j.P','j.K','j.S','j.Hs','j.D','2D','4P+K','6P+K','236K','236S>6S','236S>2S','214S','j.214P','214S>P','j.214P>P',"c.S","[S/Hs]","[S/Hs]>attack","st.P","st.K","st.S","st.Hs","st.2D","st.236D","j.4P+K","j.6P+K","6[Hs]","5[D]","236D","214D"];
export const CHARACTERS = ['Anvil', 'Hammer', 'Smoke', 'Tapper', 'Shark', 'Fillet'];
// Smear slots are reserved for schema compatibility; transition smearing is removed.
export const FIELDS = ['button','category','direction','motion','air','startup','active','recovery','damage','hitstun','blockstun','hitstop','pushback','reach','bottom','height','specialCancel','jumpCancel','whiffCancel','selfCancel','advance','simpleDirection','simpleButton','normalRoutes','commandRoutes','hitLevel','chipDamage','guardBreak','counterHitstun','counterHitstop','reversalEligible','hitboxBack','airPushback','blockPushback','launch','airLaunch','knockdown','knockdownFrames','wakeupFrames','wallDamage','throwRange','enabled','artPose','followFrom','followFrom2','followHit','travelSpeed','inertiaPercent','pullFrames','pullGap','hitAngle',"normalCancelStart","normalCancelEnd","specialCancelStart","specialCancelEnd","jumpCancelStart","jumpCancelEnd","followCancelStart","followCancelEnd","cancelOn","starterProration","comboScaling","minimumDamage","landingRecovery","attackLevel","counterTier","counterVulnerable","counterFreezeFrames","counterSlowFrames","projectileKind","projectileSpawnFrame","projectileSpeedX","projectileSpeedY","projectileGravity","projectileLife","projectileOffsetX","projectileOffsetY","projectileWidth","projectileHeight","projectileHits","projectileRehit","projectileDurability","projectilePersist","projectileMelee","smearMode","smearPart","smearStretch","smearFrame1","smearFrame2","smearFrame3","smearFrame4","hurtMaskWindup","hurtMaskActive","hurtMaskRecovery","mechanic","tetherSpeed","tetherFrames","bleedInitial","bleedTickDamage","bleedTickFrames","bleedDuration","bleedBlockPercent","bleedCap","variantStartup","variantActive","variantRecovery","variantDamage","variantRange","variantSpeed","variantLift","variantHitstun","variantKnockdown","stanceRequired","stanceChange","actionType","holdFollow","holdFrame","holdButton","guardFollow","proximityMove","proximityRange","startupTravel","diveSpeedX","diveSpeedY","groundBounce","wallBounce","crumpleFrames","airCounterKnockdown","hurtWindowStart","hurtWindowEnd","hurtWindowMask","semiAirStart","semiAirEnd","armorFrames","armorHits","grabFrames","finishArtPose","finishArtFrame","tetherDuration","tetherRange","tetherGap","comboDecay","starterDecay","groundHitSpeed","airHitSpeed","driveDistance","drivePlus","driveNeutralFrames"];
export const INPUT = { left:1,right:2,down:4,up:8,P:16,K:32,S:64,Hs:128,D:256,dash:512,simple:1024,faultless:2048 };
export const MOVEMENT_FIELDS = ['forwardStyle', 'walkSpeed', 'runSpeed', 'runAcceleration', 'stepSpeed', 'stepFrames', 'backSpeed', 'backFrames', 'attackFriction',"backStyle","backWalkSpeed","backRunSpeed","jumpSpeed","jumpForwardSpeed","jumpBackSpeed","gravity","airJumps","prejumpFrames","airDashEnabled","airBackdashEnabled","airDashStyle","airBackdashStyle","airDashSpeed","airBackdashSpeed","airDashFrames","airBackdashFrames","airDashUses","hoverHeight","hoverRiseSpeed","teleportDistance","backTeleportDistance","teleportStartup","fdEnabled","fdPushPercent","fdDrain","fdAirDrain","fdBlockCost","smearMode","smearPart","smearStretch","airDashPauseFrames","airBackdashPauseFrames"];
const RULES = ['buttonBuffer','motionWindow','motionGap'];
const MOMENTUM_RULES = ['movementGain','attackGain','blockedAttackGain','damageTakenGain','guardGain','specialGain','fdDrain','fdBlockCost','fdDamageCost','fdPushPercent'];
const RECOVERY_RULES = ['gravityAfter','gravityStep','gravityCap','wallThreshold','wallRange','wallDecayDelay','wallDecay','wallSplatFrames','wallBreakFrames','wallBreakDamage','positiveFrames','positiveGainPercent','positiveRegen'];
const TUNING_RULES = ["fdAirDrain", "fdLevelCost", "cornerPushTransfer", "wallMidCap", "groundedWallPrime", "blockCarryover", "throwGraceFrames", "airLandingFrames", "repeatAfter", "repeatGravityStep"];
const JUMP_RULES = ['prejumpFrames', 'emptyLandingFrames'];
let compiled;
export async function loadEngine() {
  compiled ??= (globalThis.FIGHT_WASM
    ? Promise.resolve(Uint8Array.from(atob(globalThis.FIGHT_WASM), c=>c.charCodeAt(0)))
    : fetch('./generated/fight.wasm').then(r => {
    if(!r.ok) throw new Error('Combat core missing. Run npm run build, then reload.');
    return r.arrayBuffer();
  })).then(WebAssembly.compile);
  return new Engine(await WebAssembly.instantiate(await compiled));
}
export class Engine {
  constructor(instance) {
    this.api = instance.exports;
    this.api.fg_defaults();
    this.defaultData=this.data();
    this.reset();
  }
  reset(characters=[5,4], simple=[false,false]) {
    this.api.fg_reset(...characters,...simple.map(Number));
  }
  step(a,b) { this.api.fg_step(a,b); }
  feedbackEvents() {
    const keys=['frame','kind','actor','character','move','serial','x','y','facing','strength','flags','variant'];
    return Array.from({length:this.api.fg_cue_count?.()??0},(_,i)=>{
      const cue=Object.fromEntries(keys.map((key,f)=>[key,this.api.fg_cue_get(i,f)]));
      if(cue.character===4 && cue.move===15 && (cue.kind===8 || (cue.flags & 1)) &&
         this.api.fg_move_get(4,15,FIELDS.indexOf('actionType'))===17) cue.tidebreak=true;
      return cue;
    });
  }
  get frame() { return this.api.fg_get(-1,0); }
  get hash() { return this.api.fg_checksum() >>> 0; }
  snapshot() {
    return new Uint8Array(this.api.memory.buffer,this.api.fg_state_ptr(),this.api.fg_state_size()).slice();
  }
  restore(bytes) {
    if(!(bytes instanceof Uint8Array)||bytes.byteLength!==this.api.fg_state_size()) throw new Error('Invalid snapshot');
    new Uint8Array(this.api.memory.buffer,this.api.fg_state_ptr(),bytes.length).set(bytes);
    this.api.fg_cue_clear?.();
  }
  state() {
    const keys=['x','y','facing','health','move','age','stun','guarding','contact','combo','event','lastMove','raw','character','simple','momentum','faultless','blockReaction','blockAge','blockAdvantage','guardBreak','throwInvulnerable','comboDisplay','comboTime','comboAge','hitNotice','hitNoticeTime','reversalTime','reversalInputAge','posePhase','poseIndex','reaction','knockdown','recoveryTime','comboReceived','gravityPercent','wallDamage','wallSplatTime','positiveTime','vx','running','dashTicks','pullTime','pullOwner','weaponBackX','weaponBackY','weaponTipX','weaponTipY','weaponVisible','carryVx','carryTime',"landingTime","throwGrace","cancelMask","inputAge","lastDamage","damageScale","starterProration","comboScale","counterTier","repeatGravity","lastBaseDamage","prejumpTime","counterSlowTime","counterSlowHeld","knockbackLeft","hitGroups","vy","dashKind","dashAge","airDashUsed","airJumpUsed","teleported","contactCount","variant","tetherSource","tetherUsed","bleedSource","bleedTime","bleedClock","greyLife","stance","guardButton","armorLeft","groundBounce","wallBounce","crumpleTime","grabTime","grabOwner","idleTime","dashPause","attackSerial","pairRecovery","captureFailed","contactTicks","coastPending","coastMode","dashSpeed","displayMove","displayAge","tetherTime","tetherChase","linePullTime","linePullHeld","comboDecay","pushPercent","launchPercent","hitCrouching","driveUsed","driveNeutral","driveBonus","driveDistance","driveSpeed","driveAutoDistance"];
    return {
      frame:this.frame, pairKind:this.api.fg_get(-1,22),pairClock:this.api.fg_get(-1,23),pairOwner:this.api.fg_get(-1,24),pairMove:this.api.fg_get(-1,25),remaining:this.api.fg_get(-1,1), hitstop:this.api.fg_get(-1,2),winner:this.api.fg_get(-1,3),knockoutTime:this.api.fg_get(-1,37),victoryPhase:this.api.fg_get(-1,39),victoryTick:this.api.fg_get(-1,40),resultReady:!!this.api.fg_get(-1,41),victoryTake:this.api.fg_get(-1,42),foregroundPlayer:this.api.fg_get(-1,21),
      wallBreakTime:this.api.fg_get(-1,4),wallBreakActor:this.api.fg_get(-1,5),wallBreakSide:this.api.fg_get(-1,6),stage:this.api.fg_get(-1,7),wallBreakDuration:this.api.fg_get(-1,8),wallBreakX:[this.api.fg_get(-1,15),this.api.fg_get(-1,16)],wallBreakY:[this.api.fg_get(-1,17),this.api.fg_get(-1,18)],wallHealth:[this.api.fg_get(-1,19),this.api.fg_get(-1,20)],
      impactTime:this.api.fg_get(-1,9),impactDuration:this.api.fg_get(-1,10),impactActor:this.api.fg_get(-1,11),impactTier:this.api.fg_get(-1,12),impactX:this.api.fg_get(-1,13),impactY:this.api.fg_get(-1,14),
      projectiles:Array.from({length:16},(_,i)=>Object.fromEntries(['life','owner','x','y','width','height','kind','facing','move','vx','vy','age'].map((k,f)=>[k,this.api.fg_get(-2-i,f)]))).filter(q=>q.life>0),
      players:[0,1].map(p=>Object.fromEntries(keys.map((key,f)=>[key,this.api.fg_get(p,f)])))
    };
  }
  attackSerial(player=0){return this.api.fg_get(player,91);}
  boxes(player,kind) {
    return Array.from({length:this.api.fg_box_count(player,kind)},(_,i)=>
      Array.from({length:4},(_,edge)=>this.api.fg_box_get(player,kind,i,edge)));
  }
  move(c,m) { return {...Object.fromEntries(FIELDS.map((key,f)=>[key,this.api.fg_move_get(c,m,f)])),...(this.extension(c,m)?{extensions:this.extension(c,m)}:{}),hurtboxes:this.hurtboxes(c,m),hitboxTimeline:this.hitTimeline(c,m)}; }
  extension(c,m){return unpackExtension(Array.from({length:m<0?947:714},(_,i)=>this.api.fg_extension_get(c,m,i)),m<0,this.extensionArt?.[`${c}/${m}`]??defaultExtensionArt(c,m));}
  setExtension(c,m,ext){const values=packExtension(ext,m<0);new Int32Array(this.api.memory.buffer,this.api.fg_extension_buffer(),values.length).set(values);if(!this.api.fg_extension_commit(c,m))throw new Error(`Invalid extension for character ${c}, move ${m}`);}
  hitTimeline(c,m){return {multiHit:!!this.api.fg_hit_get(c,m,0),keys:Array.from({length:this.api.fg_hit_get(c,m,1)},(_,i)=>unpackHitKey(Array.from({length:HIT_KEY_FIELDS},(_,f)=>this.api.fg_hit_get(c,m,2+i*HIT_KEY_FIELDS+f))))};}
  hurtboxes(c,m){
    return Object.fromEntries(HURT_PHASES.flatMap((phase,p)=>{
      const values=Array.from({length:17},(_,i)=>this.api.fg_hurt_get(c,m,p,i));
      return values[0]?[[phase,unpackHurtboxes(values)]]:[];
    }));
  }
  setMove(c,m,key,value) {
    if(!Number.isInteger(value)||!this.api.fg_move_set(c,m,FIELDS.indexOf(key),value)) throw new Error(`Invalid ${key}: ${value}`);
  }
  data() {
    return { schema:27, coreVersion:this.api.fg_version(),
      inputRules:Object.fromEntries(RULES.map((r,i)=>[r,this.api.fg_rule_get(i)])),
      momentumRules:Object.fromEntries(MOMENTUM_RULES.map((r,i)=>[r,this.api.fg_rule_get(i+3)])),
      recoveryRules:Object.fromEntries(RECOVERY_RULES.map((r,i)=>[r,this.api.fg_rule_get(i+13)])),
      tuningRules:Object.fromEntries(TUNING_RULES.map((r,i)=>[r,this.api.fg_rule_get(i+26)])),
      jumpRules:Object.fromEntries(JUMP_RULES.map((r,i)=>[r,this.api.fg_rule_get(i+36)])),
      comboRules:Object.fromEntries(COMBO_RULES.map((r,i)=>[r,this.api.fg_rule_get(i+38)])),
      characters:CHARACTERS.map((name,c)=>({name,...(this.extension(c,-1)?{extensions:this.extension(c,-1)}:{}),movement:Object.fromEntries(MOVEMENT_FIELDS.map((key,f)=>[key,this.api.fg_mobility_get(c,f)])),moves:MOVE_IDS.map((id,m)=>({id,...this.move(c,m)}))})) };
  }
  loadData(data) {
    const migration=data?.schema<23?migrationDefaults(this.defaultData):this.defaultData;
    if([4,5,6].includes(data?.schema)&&data.coreVersion===data.schema) {
      data=structuredClone(data);const version=data.schema;
      if(data.characters?.length!==6) throw new Error('Character move list does not match this build');
      for(let c=0;c<6;++c) {
        const character=data.characters[c], slots=version<6?22:25;
        if(character.moves?.length!==slots) throw new Error('Character move list does not match this build');
        for(let i=0;i<slots;++i) {
          const m=character.moves[i];
          if(version===4) m.hitboxBack=1200;
          if(version<6) Object.assign(m,{airPushback:m.pushback,blockPushback:m.pushback,launch:0,airLaunch:850,
            knockdown:0,knockdownFrames:6,wakeupFrames:8,wallDamage:Math.min(5000,Math.max(0,m.damage*3+80)),throwRange:2000});
          for(const key of FIELDS.slice(41,51)) m[key]=migration.characters[c].moves[i][key];
        }
        character.moves.push(...structuredClone(migration.characters[c].moves.slice(slots,32)));
        character.movement=structuredClone(migration.characters[c].movement);
      }
      if(version<6) data.recoveryRules=structuredClone(migration.recoveryRules);
      data.schema=data.coreVersion=7;
    }
    if(data?.schema===7&&data.coreVersion===7) {
      data=structuredClone(data);
      if(data.characters?.length!==6) throw new Error('Character move list does not match this build');
      const defaults=[1,0,1,0,1,0,1,0,7,100,0,0,0,-1,-1,3];
      for(const character of data.characters) for(const m of character.moves) FIELDS.slice(51,67).forEach((key,i)=>m[key]=defaults[i]);
      data.tuningRules={...migration.tuningRules,fdAirDrain:data.momentumRules.fdDrain,fdLevelCost:0,repeatGravityStep:0};
      data.schema=data.coreVersion=8;
    }
    if(data?.schema===8&&data.coreVersion===8) {
      data=structuredClone(data);
      data.jumpRules={prejumpFrames:0,emptyLandingFrames:0};
      data.schema=data.coreVersion=9;
    }
    if(data?.schema===9&&data.coreVersion===9) {
      data=structuredClone(data);
      for(const character of data.characters) for(const move of character.moves) Object.assign(move,{counterFreezeFrames:-1,counterSlowFrames:0});
      data.schema=data.coreVersion=10;
    }
    if(data?.schema===10&&data.coreVersion===10) {
      data=structuredClone(data);data.schema=data.coreVersion=11;
    }
    if(data?.schema===11&&data.coreVersion===11) {
      data=structuredClone(data);data.schema=data.coreVersion=12;
    }
    data=upgradeMovement(upgradeHitboxes(data),migration);
    data=upgradeStances(upgradeMechanics(upgradeHurtMasks(data),migration),migration);
    data=upgradeAirDash(upgradeStartupRules(upgradeCharges(data,migration)),migration);
    data=upgradeStepDrive(upgradeComboPhysics(upgradePullDrive(upgradeLineDrive(upgradeExtensions(data,this.defaultData)))));
    if(data?.schema!==27||data.coreVersion!==this.api.fg_version()||data.characters?.length!==CHARACTERS.length) throw new Error('Unsupported move-data format');
    const previous=this.data();
    const apply=d=>{
      RULES.forEach((r,i)=>{ if(!Number.isInteger(d.inputRules?.[r])||!this.api.fg_rule_set(i,d.inputRules[r])) throw new Error(`Invalid ${r}`); });
      MOMENTUM_RULES.forEach((r,i)=>{ if(!Number.isInteger(d.momentumRules?.[r])||!this.api.fg_rule_set(i+3,d.momentumRules[r])) throw new Error(`Invalid ${r}`); });
      RECOVERY_RULES.forEach((r,i)=>{ if(!Number.isInteger(d.recoveryRules?.[r])||!this.api.fg_rule_set(i+13,d.recoveryRules[r])) throw new Error(`Invalid ${r}`); });
      TUNING_RULES.forEach((r,i)=>{ if(!Number.isInteger(d.tuningRules?.[r])||!this.api.fg_rule_set(i+26,d.tuningRules[r])) throw new Error(`Invalid ${r}`); });
      JUMP_RULES.forEach((r,i)=>{ if(!Number.isInteger(d.jumpRules?.[r])||!this.api.fg_rule_set(i+36,d.jumpRules[r])) throw new Error(`Invalid ${r}`); });
      COMBO_RULES.forEach((r,i)=>{ if(!Number.isInteger(d.comboRules?.[r])||!this.api.fg_rule_set(i+38,d.comboRules[r])) throw new Error(`Invalid ${r}`); });
      d.characters.forEach((character,c)=>{
        if(character.name!==CHARACTERS[c]||character.moves?.length!==MOVE_IDS.length) throw new Error('Character move list does not match this build');
        this.setExtension(c,-1,character.extensions);
        MOVEMENT_FIELDS.forEach((key,f)=>{
          if(!Number.isInteger(character.movement?.[key])||!this.api.fg_mobility_set(c,f,character.movement[key])) throw new Error(`Invalid movement ${key}`);
        });
        character.moves.forEach((m,i)=>{
          if(m.id!==MOVE_IDS[i]) throw new Error(`Missing move ${MOVE_IDS[i]}`);
          if(m.extensions&&!character.extensions||character.extensions&&m.enabled&&!m.extensions)throw new Error(`Incomplete extended kit: ${character.name} ${m.id}`);
          this.setExtension(c,i,m.extensions);
          // Category/button/mechanic precede their timing fields in FIELDS.
          this.setMove(c,i,'startup',120);this.setMove(c,i,'variantStartup',120);
          FIELDS.forEach(key=>this.setMove(c,i,key,m[key]));
          validateHurtboxes(m.hurtboxes);
          HURT_PHASES.forEach((phase,p)=>{if(!this.api.fg_hurt_set(c,i,p,...packHurtboxes(m.hurtboxes[phase])))throw new Error(`Invalid ${phase} hurtboxes`);});
          validateHitTimeline(m.hitboxTimeline);
          this.api.fg_hit_clear(c,i,Number(m.hitboxTimeline.multiHit));
          m.hitboxTimeline.keys.forEach(key=>{if(!this.api.fg_hit_add(c,i,...packHitKey(key)))throw new Error('Invalid active-frame hitbox key');});
        });
      });
    };
    try { apply(data); } catch(error) { apply(previous); throw error; }
    this.extensionArt={};
    data.characters.forEach((c,i)=>{this.extensionArt[`${i}/-1`]=structuredClone(c.extensions?.art??{});c.moves.forEach((m,j)=>this.extensionArt[`${i}/${j}`]=structuredClone(m.extensions?.art??{}));});
  }
  fingerprint() {
    let hash=2166136261;
    for(const c of JSON.stringify(this.data())) hash=Math.imul(hash^c.charCodeAt(0),16777619)>>>0;
    return `${this.api.fg_version()}-${(this.api.fg_collision_hash()>>>0).toString(16).padStart(8,'0')}-${hash.toString(16).padStart(8,'0')}`;
  }
}
