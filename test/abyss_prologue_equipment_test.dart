import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/world/abyss_master.dart';
import 'package:level_me/world/abyss_inventory.dart';
import 'package:level_me/world/abyss_equipment.dart';
import 'package:level_me/world/abyss_equipment_effects.dart';
import 'package:level_me/world/abyss_approved_skill_catalog.dart';
import 'package:level_me/world/abyss_summon.dart';
import 'package:level_me/world/abyss_summon_transaction.dart';
import 'package:level_me/world/world_catalog.dart';
import 'package:level_me/world/world_engine.dart';

class _ScriptedRandom implements Random{
 _ScriptedRandom(this.rolls);
 final List<int> rolls;
 int calls=0;
 @override int nextInt(int max){
  final value=rolls[calls++];
  if(value<0||value>=max)throw StateError('Invalid scripted roll');
  return value;
 }
 @override double nextDouble()=>0.9;
 @override bool nextBool()=>false;
}
class _WorstDamageRandom implements Random{
 int calls=0;
 @override double nextDouble()=>calls++%2==0?0.9:0;
 @override int nextInt(int max)=>0;
 @override bool nextBool()=>false;
}
void main(){
 const now=1700000000000;
 final base=WorldStats.fromRanks(level:1,fitness:1,intelligence:1,discipline:1,creativity:1);
 Map<String,dynamic> raw()=>jsonDecode(File(AbyssMaster.assetPath).readAsStringSync()) as Map<String,dynamic>;
 const originalIds=<String>['equipment:cloth_cap','equipment:leather_vest','equipment:cloth_wrap','equipment:leather_boots','equipment:iron_ring','equipment:simple_pendant','equipment:iron_helm','equipment:reinforced_vest','equipment:iron_bracer','equipment:reinforced_boots','equipment:crystal_ring','equipment:iron_pendant','equipment:beast_bracer','equipment:ancient_ring','equipment:alloy_vest','equipment:beast_boots','equipment:ancient_helm','equipment:ancient_pendant','equipment:underworld_vest','equipment:beast_king_bracer','equipment:fragment','equipment:iron_charm','equipment:ancient_charm','equipment:spirit_charm'];
 Map<String,dynamic> legacy(){
  final j=raw()..['version']=1;
  (j['equipment'] as List).removeWhere((e)=>!originalIds.contains(e['id']));
  (j['summon'] as List).removeWhere((e)=>e['pool']=='equipment'&&!originalIds.contains(e['masterId']));
  return j;
 }
 AbyssMaster enabled(Map<String,dynamic> j)=>AbyssMaster.fromJson(jsonEncode(j..['enabled']=true));
 setUpAll(()=>WorldCatalog.loadJson(File(WorldCatalog.assetPath).readAsStringSync()));
 test('Q116–119: 承認44候補の値・全8部位・旧24候補と順序・無効維持',(){
  final j=raw();
  expect(j['version'],2);expect(j['enabled'],false);
  final rows=(j['equipment'] as List).cast<Map<String,dynamic>>();
  expect(rows.length,44);expect(rows.take(24).map((e)=>e['id']),originalIds);
  const expected=<String,(String,String,String,int,int,int)>{
   'equipment:cloth_cap':('布の頭巾','head','n',0,0,1),
   'equipment:leather_vest':('革の胴衣','body','n',0,0,2),
   'equipment:cloth_wrap':('布の手甲','arms','n',1,0,0),
   'equipment:leather_boots':('革の靴','legs','n',0,0,1),
   'equipment:iron_ring':('鉄の指輪','ring','n',0,1,0),
   'equipment:simple_pendant':('素朴な首飾り','necklace','n',0,1,0),
   'equipment:iron_helm':('鉄の兜','head','r',0,0,3),
   'equipment:reinforced_vest':('補強革の胴衣','body','r',0,0,4),
   'equipment:iron_bracer':('鉄の腕甲','arms','r',3,0,1),
   'equipment:reinforced_boots':('補強革の靴','legs','r',0,0,3),
   'equipment:crystal_ring':('晶石の指輪','ring','r',0,3,0),
   'equipment:iron_pendant':('鉄の首飾り','necklace','r',1,2,0),
   'equipment:beast_bracer':('獣牙の腕甲','arms','sr',5,0,2),
   'equipment:ancient_ring':('古代石の指輪','ring','sr',0,5,1),
   'equipment:alloy_vest':('合金の胴衣','body','sr',0,0,6),
   'equipment:beast_boots':('獣革の靴','legs','sr',1,0,4),
   'equipment:ancient_helm':('太古の兜','head','ssr',0,2,7),
   'equipment:ancient_pendant':('太古の首飾り','necklace','ssr',2,8,0),
   'equipment:underworld_vest':('冥府鉄の胴衣','body','ssr',0,0,10),
   'equipment:beast_king_bracer':('獣王の腕甲','arms','ssr',8,0,3),
   'equipment:fragment':('魔石の欠片','relic','n',0,1,0),
   'equipment:iron_charm':('鉄の護符','relic','r',1,1,1),
   'equipment:ancient_charm':('古代の護符','relic','sr',2,3,2),
   'equipment:spirit_charm':('霊晶の護符','relic','ssr',3,5,3),
   'equipment:rusted_sword':('錆びた剣','hands','n',2,0,1),
   'equipment:ironwood_greatsword':('木鉄の大剣','hands','n',3,0,0),
   'equipment:bone_dagger':('骨の短剣','hands','n',1,2,0),
   'equipment:wooden_staff':('木の魔杖','hands','n',0,3,0),
   'equipment:iron_sword':('鉄の剣','hands','r',5,0,2),
   'equipment:iron_greatsword':('鉄の大剣','hands','r',7,0,0),
   'equipment:fang_dagger':('獣牙の短剣','hands','r',3,4,0),
   'equipment:crystal_staff':('晶石の魔杖','hands','r',0,7,0),
   'equipment:alloy_sword':('合金の剣','hands','sr',8,0,3),
   'equipment:beast_greatsword':('獣断の大剣','hands','sr',11,0,0),
   'equipment:ancient_dagger':('古代の短剣','hands','sr',5,7,0),
   'equipment:ancient_staff':('古代石の魔杖','hands','sr',0,11,0),
   'equipment:underworld_sword':('冥府鉄の剣','hands','ssr',12,0,4),
   'equipment:beast_king_greatsword':('獣王の大剣','hands','ssr',16,0,0),
   'equipment:spirit_dagger':('霊晶の短剣','hands','ssr',8,10,0),
   'equipment:spirit_staff':('霊晶の魔杖','hands','ssr',0,16,0),
   'equipment:alloy_helm':('合金の兜','head','sr',0,0,5),
   'equipment:ancient_charm_pendant':('古代石の首飾り','necklace','sr',1,4,0),
   'equipment:spirit_ring':('霊晶の指輪','ring','ssr',0,7,2),
   'equipment:beast_king_boots':('獣王の靴','legs','ssr',2,0,6),
  };
  for(final row in rows){
   expect((row['name'],row['slot'],row['rarity'],row['physical'],row['magic'],row['defense']),expected[row['id']]);
  }
  final disabled=AbyssMaster.fromJson(jsonEncode(j));
  final master=enabled(j);
  for(final rarity in EquipmentRarity.values.take(4)){
   final entries=master.summon.entries(SummonPool.equipment,rarity);
   expect(entries.length,10);
   expect(master.summon.entries(SummonPool.relic,rarity).length,1);
   expect(master.summon.entries(SummonPool.supplies,rarity).length,2);
   expect(entries.where((e)=>master.equipment.find(e.masterId)!.slot==EquipmentSlot.hands).length,4);
   expect(disabled.summon.entries(SummonPool.equipment,rarity),isEmpty);
  }
  expect(disabled.equipment.find('equipment:iron_sword'),isNull);
  expect(disabled.compendium.view(AbyssInventory()).totalCount,0);
  expect(master.compendium.view(AbyssInventory()).totalCount,52);
 });
 test('v1互換・v2の欠落/不正参照/上位希少度/未知版拒否',(){
  final old=enabled(legacy());
  expect(old.equipment.find('equipment:iron_sword'),isNull);
  expect(old.compendium.view(AbyssInventory()).totalCount,32);
  for(final change in <void Function(Map<String,dynamic>)>[
   (j)=>j['version']=1,(j)=>j['version']=3,(j)=>j['version']=2.0,
   (j)=>(j['equipment'] as List).first['slot']='hands',
   (j)=>(j['equipment'] as List).first['rarity']='ur',
   (j)=>(j['equipment'] as List).removeLast(),
   (j)=>(j['summon'] as List).removeLast(),
   (j)=>(j['summon'] as List).last['pool']='relic',
  ]){
   final j=raw();change(j);
   expect(()=>AbyssMaster.fromJson(jsonEncode(j)),throwsFormatException);
  }
 });
 test('Q120/121: 武器40%・解放境界・v1保留計画をv2で再抽選せず確定',(){
  final old=enabled(legacy()),master=enabled(raw());
  final random=_ScriptedRandom([0,0]);
  final oldEngine=SummonEngine(catalog:old.summon,equipmentCatalog:old.equipment,random:random);
  final newRandom=_ScriptedRandom([]);
  final engine=SummonEngine(catalog:master.summon,equipmentCatalog:master.equipment,random:newRandom);
  final w=WorldState(summonTickets:10),state=SummonState(),inv=AbyssInventory();
  final plan=oldEngine.prepare(world:w,state:state,pool:SummonPool.equipment,count:1,expectedSequence:0);
  final restored=SummonState.fromJson(jsonDecode(jsonEncode(state.toJson())) as Map<String,dynamic>);
  expect(engine.prepare(world:w,state:restored,pool:SummonPool.equipment,count:1,expectedSequence:0).toJson(),plan.toJson());
  final receipt=engine.commit(world:w,inventory:inv,state:restored);
  expect(receipt.rewards.single.masterId,plan.rewards.single.masterId);
  expect(inv.equipment.values.single.enhancement,0);expect(w.summonTickets,9);
  expect(restored.misses(SummonPool.equipment),plan.misses);
  for(final (stage,rarity,weights) in [
   ('',EquipmentRarity.r,[4500,5500]),
   ('p01_main',EquipmentRarity.sr,[4500,3000,2500]),
   ('p12_main',EquipmentRarity.ssr,[4500,3000,1800,700]),
  ]){
   if(stage.isNotEmpty)w.cleared.add(stage);
   expect(engine.highestUnlocked(w),rarity);
   final rates=engine.rates(w,SummonPool.equipment);
   expect(rates.length,weights.length*10);
   expect(rates.fold<double>(0,(a,r)=>a+r.percent),closeTo(100,1e-8));
   expect(rates.where((r)=>master.equipment.find(r.entry.masterId)!.slot==EquipmentSlot.hands).fold<double>(0,(a,r)=>a+r.percent),closeTo(40,1e-8));
   for(final r in rates){expect(r.weight,weights[r.entry.rarity.index]);expect(r.candidateCount,10);}
  }
  expect(random.calls,2);expect(newRandom.calls,0);
 });
 test('武器の新規召喚+0・SSRロック・装着/強化/正式スキルと戦闘保存',(){
  final master=enabled(raw()),inv=AbyssInventory(),state=SummonState();
  final w=WorldState(hp:100,physical:27,magic:38,summonTickets:2,hpAt:now,energyAt:now);
  final entries=master.summon.entries(SummonPool.equipment,EquipmentRarity.r);
  final index=entries.indexWhere((e)=>e.masterId=='equipment:iron_greatsword');
  final random=_ScriptedRandom([9999,index]);
  final summon=SummonEngine(catalog:master.summon,equipmentCatalog:master.equipment,random:random);
  summon.prepare(world:w,state:state,pool:SummonPool.equipment,count:1,expectedSequence:0);
  final receipt=summon.commit(world:w,inventory:inv,state:state);
  final item=inv.equipment[receipt.rewards.single.instanceId]!;
  expect(item.masterId,'equipment:iron_greatsword');expect(item.enhancement,0);expect(w.summonTickets,1);
  inv.equip(item.id);
  expect(master.equipment.apply(base,inv).physical,47);
  inv.addStack('item:iron',20);
  for(var i=0;i<20;i++){inv.enhanceWithMaterial(item.id,i,'item:iron',1);}
  final stats=master.equipment.apply(base,inv,scaling:const EnhancementScaling.approved());
  expect(stats.physical,54);
  final effects=AbyssApprovedSkillCatalog.ordinary().effectPolicy.snapshot(inv,[EquipmentSkillGrant(instanceId:item.id,milestone:5,skillId:'equipment_skill:physical_power',level:10)]);
  expect(effects.value(EquipmentEffect.physicalPercent),2000);
  final e=WorldEngine(random:_WorstDamageRandom());
  w.cleared.addAll(['p01_main','p02_main','p03_main']);
  e.start(w,stats,'p03_elite',now,equipmentEffects:BattleEquipmentEffects(physical:2000));
  expect(w.battle!.stats.physical,64);
  final restored=WorldState.fromJson(jsonDecode(jsonEncode(w.toJson())) as Map<String,dynamic>);
  expect(restored.toJson(),w.toJson());
  var turns=0;
  while(w.battle!=null&&turns<10){
   final b=w.battle!;
   e.act(w,WorldCommand.claw,b.id,b.turn,now);turns++;
  }
  expect(w.battle,isNull);expect(w.cleared.contains('p03_elite'),true);
  expect(turns,3);expect(w.hp,74);expect(w.physical,15);
 });
}
