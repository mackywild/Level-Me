import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/controllers/app_controller.dart';
import 'package:level_me/models/app_state.dart';
import 'package:level_me/services/local_store.dart';
import 'package:level_me/world/abyss_inventory.dart';
import 'package:level_me/world/abyss_equipment.dart';
import 'package:level_me/world/abyss_enhancement.dart';
import 'package:level_me/world/abyss_equipment_skill_master.dart';
import 'package:level_me/world/abyss_equipment_skill_policy.dart';
import 'package:level_me/world/abyss_equipment_skill_pool.dart';
import 'package:level_me/world/abyss_relic_skill_master.dart';
import 'package:level_me/world/abyss_relic_enhancement_draw.dart';
import 'package:level_me/world/abyss_relic_trigger_runtime.dart';
import 'package:level_me/world/world_catalog.dart';
import 'package:level_me/world/world_engine.dart';

RelicSkillMaster mixedMaster(){
 final rules=[for(final e in RelicEffect.values)RelicEffectRule(effect:e,stacking:RelicStacking.additive,chanceCapBps:10000,magnitudeCap:e.maximumMagnitude,maxUses:e==RelicEffect.lowHpAttack?null:1,hpThresholdBps:e==RelicEffect.lowHpAttack?3000:null)];
 final skills=[for(final e in RelicEffect.values)RelicSkillDefinition(id:'equipment_relic_skill:${e.name}',name:e.name,rarity:EquipmentSkillRarity.common,effect:e,
  chanceBpsByLevel:List.filled(10,e==RelicEffect.lowHpAttack?10000:5000),
  magnitudeByLevel:List.filled(10,switch(e){RelicEffect.battleStartHeal=>1000,RelicEffect.turnEndMagicRecovery=>4,RelicEffect.lowHpAttack=>10000,RelicEffect.victoryLifeReward=>7,_=>0}))];
 return RelicSkillMaster(rules:rules,skills:skills);
}
class _FailStore extends LocalStore{
 _FailStore(Directory dir):super(directory:dir);
 bool fail=false;
 @override Future<void> save(AppStateData state) async{
  if(fail)throw StateError('Injected save failure');
  await super.save(state);
 }
}
void main(){
 const now=1700000000000,id='equipment:relic_regression',iron='item:iron';
 final master=mixedMaster();
 final normal=EquipmentSkillMaster(const []);
 final catalog=EquipmentCatalog(const [EquipmentDefinition(id:id,name:'試験GR魔遺物',slot:EquipmentSlot.relic,rarity:EquipmentRarity.gr)]);
 final policy=EnhancementPolicy(const [EnhancementRecipe(rarity:EquipmentRarity.gr,materialId:iron,quantity:1,gold:1)]);
 setUpAll(()=>WorldCatalog.loadJson(File(WorldCatalog.assetPath).readAsStringSync()));
 AppController make(LocalStore store)=>AppController(store,equipmentCatalog:catalog,equipmentSkillMaster:normal,relicSkillMaster:master,enhancementPolicy:policy,clockMs:()=>now,equipmentSkillSeedRandom:Random(7));
 AbyssInventory copy(AbyssInventory inv)=>AbyssInventory.fromJson(jsonDecode(jsonEncode(inv.toJson())) as Map<String,dynamic>);
 test('N〜GR全20段階・複数個体・マスター順序不変・EX構造共存と最終分解',(){
  final inv=AbyssInventory();inv.activateEquipmentSkills(36);inv.addStack(iron,300);
  final reversed=RelicSkillMaster(rules:master.rules.values.toList().reversed,skills:master.skills.values.toList().reversed);
  expect(RelicEnhancementDraw.fingerprint(reversed),RelicEnhancementDraw.fingerprint(master));
  final items=<EquipmentInstance>[];
  for(final rarity in EquipmentRarity.values.where((r)=>r!=EquipmentRarity.ex)){
   for(var serial=0;serial<2;serial++){
    final item=inv.addEquipment('equipment:${rarity.name}_relic',EquipmentSlot.relic,rarity);
    items.add(item);
    for(var level=0;level<20;level++){
     final current=inv.equipment[item.id]!;
     final grant=RelicEnhancementDraw.prepare(inv,current,master);
     expect(grant?.toJson(),RelicEnhancementDraw.prepare(inv,current,reversed)?.toJson());
     expect(grant!=null,EquipmentSkillPolicy.milestones(rarity).contains(level+1));
     inv.enhanceWithMaterial(item.id,level,iron,1,skillGrant:grant,relicFingerprint:grant==null?null:RelicEnhancementDraw.fingerprint(master));
    }
    expect(inv.equipmentSkillHistories[item.id]!.grants.map((g)=>g.milestone),EquipmentSkillPolicy.milestones(rarity));
   }
  }
  expect(inv.toJson()['version'],6);
  final ex=inv.addRegisteredExEquipment('equipment:ex_trial',EquipmentSlot.hands,ExSkillHistoryLayout(fingerprint:List.filled(64,'a').join(),milestones:[1]));
  inv.equip(ex.id,allowRegisteredEx:true);
  inv.setExManualSlot(0,ExManualSkillSlot(instanceId:ex.id,skillId:'equipment_ex_skill:trial'));
  final restored=copy(inv);
  expect(restored.toJson(),inv.toJson());
  RelicEnhancementDraw.validateInventory(restored,master);
  expect(()=>normal.validateInventory(restored),throwsStateError);
  restored.unequip(EquipmentSlot.hands);restored.removeEquipment(ex.id,0);
  for(final item in items){restored.removeEquipment(item.id,20);}
  expect(restored.toJson()['version'],2);
  expect(copy(restored).toJson(),restored.toJson());
 });
 test('6効果混在・実ファイル開始失敗・非終端再起動・同turn競合・最大turn撤退',() async{
  final dir=await Directory.systemTemp.createTemp('relic-final-');addTearDown(()=>dir.delete(recursive:true));
  final store=_FailStore(dir),c=make(store);addTearDown(c.dispose);await c.initialize();
  final inv=c.state.inventory;
  inv.activateEquipmentSkills(36);
  final item=inv.addEquipment(id,EquipmentSlot.relic,EquipmentRarity.gr);
  inv.addStack(iron,20);c.state.world.gold=20;
  await store.save(c.state);
  for(var level=0;level<20;level++){await c.enhanceWorldItem(item.id,level,expectedGeneration:c.restoreGeneration);}
  await c.equipWorldItem(item.id,expectedGeneration:c.restoreGeneration);
  expect(RelicEnhancementDraw.equipped(c.state.inventory,master)!.effects.keys.toSet(),RelicEffect.values.toSet());
  c.state.world.hp=c.worldStats.hp~/4;c.state.world.magic=10;c.state.world.hpAt=now;c.state.world.energyAt=now;
  await store.save(c.state);
  final primary=File('${dir.path}/${LocalStore.fileName}');
  final before=jsonEncode(c.state.toJson()),bytes=await primary.readAsString();
  store.fail=true;
  await expectLater(c.startWorldBattle('p01_main'),throwsStateError);
  expect(jsonEncode(c.state.toJson()),before);expect(await primary.readAsString(),bytes);
  store.fail=false;
  await c.startWorldBattle('p01_main');
  final first=c.state.world.battle!;
  expect(first.executionVersion,13);expect(first.relicEffects.length,6);
  final start=c.worldCommand(WorldCommand.guard,first.id,first.turn,expectedGeneration:c.restoreGeneration);
  final stale=expectLater(c.worldCommand(WorldCommand.guard,first.id,first.turn,expectedGeneration:c.restoreGeneration),throwsStateError);
  await start;await stale;
  final b=c.state.world.battle!;
  expect(b.turn,2);
  final saved=jsonEncode(c.state.world.toJson());
  final reopened=make(LocalStore(directory:dir));addTearDown(reopened.dispose);await reopened.initialize();
  expect(jsonEncode(reopened.state.world.toJson()),saved);
  final next=reopened.state.world.battle!;
  await expectLater(reopened.worldCommand(WorldCommand.guard,next.id,next.turn,expectedGeneration:reopened.restoreGeneration+1),throwsStateError);
  // Reproduce the stochastic victory from the same saved battle RNG.
  final expected=WorldState.fromJson(jsonDecode(jsonEncode(reopened.state.world.toJson())) as Map<String,dynamic>);
  final lifeBefore=expected.lifespan,ticketsBefore=expected.summonTickets;
  reopened.worldEngine.act(expected,WorldCommand.claw,next.id,next.turn,now);
  reopened.worldEngine.refresh(expected,reopened.worldStats,now);
  expect(expected.battle,isNull);
  expect(expected.summonTickets,ticketsBefore+3);
  expect(expected.lifespan-lifeBefore,anyOf(BigInt.zero,BigInt.from(7)));
  final combatStore=_FailStore(dir),combat=make(combatStore);addTearDown(combat.dispose);await combat.initialize();
  final snapshot=jsonEncode(combat.state.toJson()),original=await primary.readAsString();
  combatStore.fail=true;
  await expectLater(combat.worldCommand(WorldCommand.claw,next.id,next.turn,expectedGeneration:combat.restoreGeneration),throwsStateError);
  expect(jsonEncode(combat.state.toJson()),snapshot);expect(await primary.readAsString(),original);
  combatStore.fail=false;
  final victory=combat.worldCommand(WorldCommand.claw,next.id,next.turn,expectedGeneration:combat.restoreGeneration);
  final duplicate=expectLater(combat.worldCommand(WorldCommand.claw,next.id,next.turn,expectedGeneration:combat.restoreGeneration),throwsStateError);
  await victory;await duplicate;
  expect(combat.state.world.toJson(),expected.toJson());
  final rewarded=make(LocalStore(directory:dir));addTearDown(rewarded.dispose);await rewarded.initialize();
  expect(rewarded.state.world.toJson(),expected.toJson());
  await rewarded.startWorldBattle('p01_hunt');
  // At an extreme but structurally valid persisted boundary only retreat is available.
  final raw=jsonDecode(await primary.readAsString()) as Map<String,dynamic>;
  const max=RelicRecoveryBattleRuntime.maxExpandedTurn;
  raw['world']['battle']['turn']=max;raw['world']['battle']['relicRecovery']['lastEvent']=2*max-1;
  await File('${primary.path}.bak').writeAsString(jsonEncode(raw));
  await rewarded.restoreBackup();
  final last=rewarded.state.world.battle!,gen=rewarded.restoreGeneration;
  expect(rewarded.worldEngine.unavailable(rewarded.state.world,WorldCommand.guard),'ターン上限');
  expect(rewarded.worldEngine.unavailable(rewarded.state.world,WorldCommand.retreat),isNull);
  await rewarded.worldCommand(WorldCommand.retreat,last.id,last.turn,expectedGeneration:gen);
  expect(rewarded.state.world.battle,isNull);
  final finalController=make(LocalStore(directory:dir));addTearDown(finalController.dispose);await finalController.initialize();
  expect(finalController.state.world.battle,isNull);
  expect(finalController.state.inventory.toJson(),rewarded.state.inventory.toJson());
 });
}
