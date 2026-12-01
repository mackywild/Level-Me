import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/world/abyss_ex_battle_attack.dart';
import 'package:level_me/world/abyss_relic_skill_master.dart';
import 'package:level_me/world/world_catalog.dart';
import 'package:level_me/world/world_engine.dart';
import 'abyss_relic_victory_reward_test.dart' show reward;

class _HalfRandom implements Random{
 @override double nextDouble()=>0.5;
 @override int nextInt(int max)=>0;
 @override bool nextBool()=>false;
}
void main(){
 const now=1700000000000;
 const stats=WorldStats(hp:100,physical:20,magic:20,defense:0,physicalMax:100,magicMax:100,crit:0);
 WorldEngine engine()=>WorldEngine(seedRandom:Random(7),random:_HalfRandom());
 WorldState clone(WorldState world)=>WorldState.fromJson(jsonDecode(jsonEncode(world.toJson())) as Map<String,dynamic>);
 ExBattleAttack action({int slot=0,ExAttackAttribute attribute=ExAttackAttribute.physical,int hpCost=1100,int power=10000})=>ExBattleAttack(slot:slot,instanceId:'eq_1',skillId:'equipment_ex_skill:boundary_$slot',level:1,attribute:attribute,powerBps:power,physicalCost:1,magicCost:1,hpCostBps:hpCost,lifeDays:3,cooldown:2,initialCooldown:0,maxUses:1,energyDiscount:false,maxHpBps:null);
 WorldState battle(WorldEngine e,{int hp=31,String encounter='p01_elite',List<ExBattleAttack>? attacks}){
  final w=WorldState(cleared:{'p01_main'},hp:hp,physical:100,magic:80,hpAt:now,energyAt:now,lifespan:BigInt.from(20));
  e.start(w,stats,encounter,now,trialRelicEffects:reward(all:true,days:3),equipmentEffects:BattleEquipmentEffects(),exAttacks:attacks??[action(),action(slot:1,attribute:ExAttackAttribute.hpRecovery,hpCost:0,power:2500)],allowMixedRelicEx:true);
  return w;
 }
 setUpAll(()=>WorldCatalog.loadJson(File(WorldCatalog.assetPath).readAsStringSync()));
 test('v14全6効果: 開始回復・代償後の窮地覚醒・毒浄化・魔力循環・回復・勝利',(){
  final e=engine(),w=battle(e);
  final b=w.battle!;
  expect(b.executionVersion,14);expect(w.hp,41);
  expect(b.relicUses[RelicEffect.battleStartHeal],1);
  expect(b.attackStat(physical:true,hp:w.hp),20);
  expect(e.tryInflictStatus(w,BattleStatus.poison,b.id,b.turn),true);
  final old=b.enemyHp;
  e.actExAttack(w,0,b.id,b.turn,now);
  // HP41 -> 30 by cost, then doubled attack. Counter and poison precede cleanse.
  expect(old-b.enemyHp,e.damage(40,b.encounter.defense,1));
  expect(w.hp,15);expect(w.magic,83);expect(w.physical,99);
  expect(w.lifespan,BigInt.from(17));
  expect(b.statuses,isEmpty);expect(b.relicUses[RelicEffect.statusCleanse],1);
  expect(b.relicUses[RelicEffect.turnEndMagicRecovery],1);
  expect(b.exAttacks.first.uses,1);expect(b.exAttacks.first.remaining(b.turn),2);
  expect(e.exAttackUnavailable(w,0),'クールダウン中');
  final restored=clone(w);expect(restored.toJson(),w.toJson());
  final r=restored.battle!;
  final before=r.enemyHp;
  e.actExAttack(restored,1,r.id,r.turn,now);
  expect(r.enemyHp,before);expect(restored.hp,30);expect(restored.magic,82);
  expect(restored.lifespan,BigInt.from(14));expect(r.exAttacks.first.remaining(r.turn),1);
  expect(r.exAttacks.last.uses,1);
  expect(clone(restored).toJson(),restored.toJson());
  e.act(restored,WorldCommand.heavyClaw,r.id,r.turn,now);
  expect(restored.battle,isNull);expect(restored.lifespan,BigInt.from(17));
  expect(r.relicUses[RelicEffect.victoryLifeReward],1);
  expect(r.relicUses[RelicEffect.turnEndMagicRecovery],1);
  expect(restored.gold,50);
 });
 test('v14: 致死薬優先、魔遺物生存1回、その後敗北、回数とCD復元',(){
  final e=engine(),w=battle(e,hp:1,encounter:'p01_hunt',attacks:[action(hpCost:1000,power:1)]);
  final raw=jsonDecode(jsonEncode(w.toJson())) as Map<String,dynamic>;
  raw['battle']['buffs']['lethalProtection']=1;
  final restored=WorldState.fromJson(raw),b=restored.battle!;
  e.actExAttack(restored,0,b.id,b.turn,now);
  expect(restored.hp,1);expect(b.relicUses[RelicEffect.lethalSurvival],isNull);
  expect(b.buffs.containsKey(BattleBuff.lethalProtection),false);
  final again=clone(restored),r=again.battle!;
  e.act(again,WorldCommand.guard,r.id,r.turn,now);
  expect(again.hp,1);expect(r.relicUses[RelicEffect.lethalSurvival],1);
  expect(r.exAttacks.first.remaining(r.turn),1);
  final last=clone(again),l=last.battle!;
  e.act(last,WorldCommand.guard,l.id,l.turn,now);
  expect(last.battle,isNull);expect(last.hp,0);expect(last.lifespan,BigInt.from(17));
  expect(l.relicUses[RelicEffect.victoryLifeReward],isNull);expect(last.gold,0);
 });
 test('v14: 両snapshot・旧版・不正発動履歴・内版の拒否',(){
  final e=engine(),w=battle(e);
  for(final mutate in <void Function(Map<String,dynamic>)>[
   (j)=>j.remove('exAttacks'),(j)=>j.remove('relicRecovery'),(j)=>j['exAttacks']=[],
   (j)=>j['executionVersion']=9,(j)=>j['executionVersion']=10,(j)=>j['executionVersion']=13,
   (j)=>j['relicRecovery']['version']=2,(j)=>j['relicRecovery']['lastEvent']=2,
   (j)=>j['exAttacks'][0]['uses']=1,(j)=>j['exAttacks'][0]['lastCast']=1,
  ]){
   final raw=jsonDecode(jsonEncode(w.battle!.toJson())) as Map<String,dynamic>;
   mutate(raw);expect(()=>WorldBattle.fromJson(raw),throwsFormatException);
  }
 });
}
