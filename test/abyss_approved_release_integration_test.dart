import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/controllers/app_controller.dart';
import 'package:level_me/models/app_state.dart';
import 'package:level_me/services/local_store.dart';
import 'package:level_me/services/portable_backup.dart';
import 'package:level_me/services/fe_progress_store.dart';
import 'package:level_me/world/abyss_approved_skill_catalog.dart';
import 'package:level_me/world/abyss_approved_economy.dart';
import 'package:level_me/world/abyss_dismantle.dart';
import 'package:level_me/world/abyss_enhancement.dart';
import 'package:level_me/world/abyss_equipment.dart';
import 'package:level_me/world/abyss_equipment_effects.dart';
import 'package:level_me/world/abyss_ex_battle_attack.dart';
import 'package:level_me/world/abyss_ex_equipment_master.dart';
import 'package:level_me/world/abyss_ex_equipment_skill.dart';
import 'package:level_me/world/abyss_ex_equipment_transaction.dart';
import 'package:level_me/world/abyss_inventory.dart';
import 'package:level_me/world/abyss_master.dart';
import 'package:level_me/world/abyss_relic_enhancement_draw.dart';
import 'package:level_me/world/abyss_relic_skill_master.dart';
import 'package:level_me/world/abyss_shop.dart';
import 'package:level_me/world/abyss_skill.dart';
import 'package:level_me/world/abyss_summon.dart';
import 'package:level_me/world/abyss_summon_transaction.dart';
import 'package:level_me/world/world_catalog.dart';
import 'package:level_me/world/world_engine.dart';

class _FaultStore extends LocalStore{
 _FaultStore(Directory directory):super(directory:directory);
 bool fail=false;
 @override Future<void> save(AppStateData state) async{
  if(fail)throw StateError('Injected pre-write failure');
  await super.save(state);
 }
}
class _FixedRandom implements Random{
 _FixedRandom(this.value);
 final int value;
 int calls=0;
 @override int nextInt(int max){calls++;return value%max;}
 @override double nextDouble()=>0.5;
 @override bool nextBool()=>false;
}
void main(){
 const now=1700000000000,iron='item:alloy',special='item:ex_trial_material',exId='equipment:ex_trial_sword';
 const charm='equipment:iron_charm',ring='equipment:crystal_ring';
 final raw=jsonDecode(File(AbyssMaster.assetPath).readAsStringSync()) as Map<String,dynamic>;
 final approved=AbyssMaster.fromJson(jsonEncode({...raw,'enabled':true}));
 final ordinary=AbyssApprovedSkillCatalog.ordinary(),relic=AbyssApprovedSkillCatalog.relic();
 final catalog=EquipmentCatalog([
  for(final row in raw['equipment'] as List)approved.equipment.find(row['id'] as String)!,
  const EquipmentDefinition(id:exId,name:'試験EX剣',slot:EquipmentSlot.hands,rarity:EquipmentRarity.ex,physical:10),
 ]);
 // These fixture prices and EX values are not production proposals.
 final fixedRule=ExEffectRule.normal(effect:EquipmentEffect.physicalPercent,stacking:ExEffectStacking.additive,capScope:ExEffectCapScope.sharedWithNormal,cap:30000);
 final manualRule=ExEffectRule.special(id:'equipment_ex_effect:manual_attack',stacking:ExEffectStacking.additive,cap:1000000);
 final fixed=ExFixedSkillDefinition(id:'equipment_ex_skill:trial_fixed',name:'試験固定',activation:ExSkillActivation.automatic,effects:[ExFixedEffect(ruleId:fixedRule.id,valuesByLevel:{1:1000})]);
 final manual=ExFixedSkillDefinition(id:'equipment_ex_skill:trial_manual',name:'試験任意',activation:ExSkillActivation.manual,manualSpec:ExManualSkillSpec(cooldown:1,physicalCost:1,attackAttribute:ExAttackAttribute.physical),effects:[ExFixedEffect(ruleId:manualRule.id,valuesByLevel:{1:10000})]);
 final exMaster=ExEquipmentMaster(equipment:catalog,randomMaster:ordinary,layouts:[
  ExEquipmentSkillLayout(masterId:exId,slot:EquipmentSlot.hands,fixedSkills:[ExFixedEquipmentSkill(id:fixed.id,level:1),ExFixedEquipmentSkill(id:manual.id,level:1)],randomMilestones:[1,20]),
 ],fixedSkills:[fixed,manual],effectRules:[fixedRule,manualRule]);
 final schedule=EnhancementMaterialSchedule(List.generate(20,(i)=>i+1));
 final enhancement=EnhancementPolicy(const [EnhancementRecipe(rarity:EquipmentRarity.r,materialId:iron,quantity:1,gold:2)],schedules:{EquipmentRarity.r:schedule});
 final dismantle=DismantlePolicy(const [DismantleRecipe(rarity:EquipmentRarity.r,materialId:iron,quantity:1,magicCrystals:2)]);
 final shop=ShopCatalog(const [
  ShopOffer.equipment(id:'shop:trial_charm',equipmentId:charm,price:5),
  ShopOffer.equipment(id:'shop:trial_ring',equipmentId:ring,price:5),
 ]);
 ExEquipmentTransactionPolicy policy({bool mixed=true,bool manualMixed=false})=>ExEquipmentTransactionPolicy(master:exMaster,trialRelicMaster:mixed?relic:null,enableMixedManualRelic:manualMixed,enableAutomaticEffects:true,enableManualPlanning:true,enableManualExecution:true,
  normalMaterials:[iron],exMaterials:[special],recipes:[ExEnhancementRecipe(masterId:exId,materials:ExEnhancementMaterialPlan(normalMaterialId:iron,exMaterialId:special,normalSchedule:schedule,exSchedule:schedule),gold:2)],
  offers:const [ExAcquisitionOffer(id:'ex_offer:trial_sword',masterId:exId,magicCrystals:5)]);
 AppController make(LocalStore store,{bool mixed=true,bool manualMixed=false})=>AppController(store,equipmentCatalog:catalog,summonCatalog:approved.summon,equipmentSkillMaster:ordinary,exEquipmentPolicy:policy(mixed:mixed,manualMixed:manualMixed),relicSkillMaster:mixed?relic:null,
  enhancementPolicy:enhancement,dismantlePolicy:dismantle,shopCatalog:shop,enhancementScaling:const EnhancementScaling.approved(),equipmentSkillSeedRandom:_FixedRandom(36),clockMs:()=>now);
 setUpAll(()=>WorldCatalog.loadJson(File(WorldCatalog.assetPath).readAsStringSync()));

 test('正式44装備/20スキルとEX自動効果: 購入・強化・装着・戦闘・実ファイル復元・分解',() async{
  final dir=await Directory.systemTemp.createTemp('approved-release-');addTearDown(()=>dir.delete(recursive:true));
  final store=_FaultStore(dir),c=make(store);addTearDown(c.dispose);await c.initialize();
  c.state.world.gold=200;c.state.world.magicCrystals=20;
  c.state.inventory.addStack(iron,40);c.state.inventory.addStack(special,2);
  await store.save(c.state);
  await c.purchaseWorldOffer('shop:trial_charm',0,expectedGeneration:c.restoreGeneration);
  final charmId=c.state.inventory.equipment.values.single.id;
  expect(charmId,'eq_1');
  final sword=await c.acquireExWorldItem('ex_offer:trial_sword',1,expectedGeneration:c.restoreGeneration);
  await c.purchaseWorldOffer('shop:trial_ring',2,expectedGeneration:c.restoreGeneration);
  final ringId=c.state.inventory.equipment.values.singleWhere((e)=>e.masterId==ring).id;
  expect(c.state.inventory.equipment[charmId]!.enhancement,0);
  expect(c.state.inventory.equipmentSkillHistories[charmId]!.grants,isEmpty);
  for(final id in [charmId,ringId]){
   for(var i=0;i<5;i++){await c.enhanceWorldItem(id,i,expectedGeneration:c.restoreGeneration);}
  }
  await c.enhanceWorldItem(sword.id,0,expectedGeneration:c.restoreGeneration);
  expect(c.state.world.gold,178);
  expect(c.state.world.magicCrystals,5);
  expect(c.state.inventory.stacks[iron],9);
  expect(c.state.inventory.stacks[special],1);
  final expected=RelicEnhancementDraw.equipped(c.state.inventory,relic);
  expect(expected,isNull);
  expect(c.state.inventory.equipmentSkillHistories[charmId]!.grants.single.skillId,'equipment_relic_skill:turn_end_magic_recovery');
  for(final id in [charmId,ringId,sword.id]){await c.equipWorldItem(id,expectedGeneration:c.restoreGeneration);}
  final snapshot=RelicEnhancementDraw.equipped(c.state.inventory,relic)!;
  expect(snapshot.effects.keys,[RelicEffect.turnEndMagicRecovery]);
  final ordinaryEffects=policy().snapshot(c.state.inventory);
  expect(ordinaryEffects.value(EquipmentEffect.physicalPercent),greaterThanOrEqualTo(1000));
  // A planned EX action plus an equipped relic must still fail closed.
  await c.setExManualSkillSlot(0,instanceId:sword.id,skillId:manual.id,expectedGeneration:c.restoreGeneration);
  final primary=File('${dir.path}/${LocalStore.fileName}');
  final blocked=await primary.readAsString();
  expect(c.exBattleUnavailable(),'EX任意効果と魔遺物の同時発動は未対応');
  await expectLater(c.startWorldBattle('p01_main'),throwsStateError);
  expect(await primary.readAsString(),blocked);
  await c.setExManualSkillSlot(0,expectedGeneration:c.restoreGeneration);
  expect(c.exBattleUnavailable(),isNull);
  c.state.world.magic=10;
  await store.save(c.state);
  final before=await primary.readAsString();
  store.fail=true;
  await expectLater(c.startWorldBattle('p01_main'),throwsStateError);
  expect(await primary.readAsString(),before);
  store.fail=false;
  await c.startWorldBattle('p01_main');
  final b=c.state.world.battle!;
  expect(b.executionVersion,11);expect(b.relicEffects.keys,snapshot.effects.keys);
  expect(b.equipmentEffects!.physical,ordinaryEffects.value(EquipmentEffect.physicalPercent));
  expect(b.exAttacks,isEmpty);
  final saved=await primary.readAsString();
  final disabled=make(LocalStore(directory:dir),mixed:false);addTearDown(disabled.dispose);
  await expectLater(disabled.initialize(),throwsFormatException);
  expect(await primary.readAsString(),saved);
  final restarted=make(LocalStore(directory:dir));addTearDown(restarted.dispose);await restarted.initialize();
  expect(restarted.state.world.battle!.toJson(),b.toJson());
  await restarted.worldCommand(WorldCommand.claw,b.id,b.turn,expectedGeneration:restarted.restoreGeneration);
  expect(restarted.state.world.battle,isNull);expect(restarted.state.world.cleared.contains('p01_main'),true);
  expect(restarted.state.world.gold,218);
  await restarted.unequipWorldItem(EquipmentSlot.relic,expectedGeneration:restarted.restoreGeneration);
  final reward=await restarted.dismantleWorldItem(charmId,5,expectedGeneration:restarted.restoreGeneration);
  expect(reward.refundedMaterials,{iron:1});
  expect(restarted.state.inventory.stacks[iron],11);
  expect(restarted.state.world.magicCrystals,7);
  expect(restarted.state.inventory.toJson()['version'],4);
 });

 test('Q132: 明示v14のEX任意＋通常魔遺物混在・再起動・旧policy拒否',() async{
  final dir=await Directory.systemTemp.createTemp('mixed-v14-');addTearDown(()=>dir.delete(recursive:true));
  final store=LocalStore(directory:dir),c=make(store,manualMixed:true);addTearDown(c.dispose);await c.initialize();
  c.state.world.gold=200;c.state.world.magicCrystals=20;
  c.state.inventory.addStack(iron,20);await store.save(c.state);
  await c.purchaseWorldOffer('shop:trial_charm',0,expectedGeneration:c.restoreGeneration);
  final id=c.state.inventory.equipment.values.single.id;
  final sword=await c.acquireExWorldItem('ex_offer:trial_sword',1,expectedGeneration:c.restoreGeneration);
  for(var i=0;i<5;i++){await c.enhanceWorldItem(id,i,expectedGeneration:c.restoreGeneration);}
  await c.equipWorldItem(id,expectedGeneration:c.restoreGeneration);
  await c.equipWorldItem(sword.id,expectedGeneration:c.restoreGeneration);
  await c.setExManualSkillSlot(0,instanceId:sword.id,skillId:manual.id,expectedGeneration:c.restoreGeneration);
  expect(c.exBattleUnavailable(),isNull);
  await c.startWorldBattle('p01_main');
  final b=c.state.world.battle!;
  expect(b.executionVersion,14);expect(b.relicEffects,isNotEmpty);expect(b.exAttacks.length,1);
  final original=await File('${dir.path}/${LocalStore.fileName}').readAsString();
  final old=make(LocalStore(directory:dir));addTearDown(old.dispose);
  await expectLater(old.initialize(),throwsFormatException);
  expect(await File('${dir.path}/${LocalStore.fileName}').readAsString(),original);
  final restarted=make(LocalStore(directory:dir),manualMixed:true);addTearDown(restarted.dispose);await restarted.initialize();
  expect(restarted.state.world.battle!.toJson(),b.toJson());
  final victory=restarted.useBattleExSkill(0,b.id,b.turn,expectedGeneration:restarted.restoreGeneration);
  final duplicate=expectLater(restarted.worldCommand(WorldCommand.claw,b.id,b.turn,expectedGeneration:restarted.restoreGeneration),throwsStateError);
  await victory;await duplicate;
  expect(restarted.state.world.battle,isNull);expect(restarted.state.world.gold,230);
 });
 test('RV-270: 正式経済とEX任意v14を同じControllerで保存・復元・勝利報酬',() async{
  final economy=AbyssApprovedEconomy.trial(approved);
  final dir=await Directory.systemTemp.createTemp('economy-ex-');addTearDown(()=>dir.delete(recursive:true));
  const attack=ActiveSkillSpec(id:'skill:cap_trial',name:'試験能動攻撃',powerPercent:150,physicalCost:1,cooldown:2);
  final skills=SkillCatalog(const [SkillDefinition(id:'skill:cap_trial',name:'試験能動攻撃',kind:SkillKind.active,execution:attack)]);
  AppController integrated(LocalStore store)=>AppController(store,portableBackup:PortableBackup(directory:dir),skillCatalog:skills,equipmentCatalog:catalog,summonCatalog:approved.summon,equipmentSkillMaster:ordinary,relicSkillMaster:relic,exEquipmentPolicy:policy(manualMixed:true),trialEconomy:economy,enhancementScaling:const EnhancementScaling.approved(),equipmentSkillSeedRandom:_FixedRandom(36),clockMs:()=>now);
  final store=_FaultStore(dir),c=integrated(store);addTearDown(c.dispose);await c.initialize();
  c.state.world.gold=100;c.state.world.magicCrystals=30;c.state.inventory.addStack(iron,20);c.state.inventory.addStack(special,1);
  c.state.world.cleared.add('p01_main');await store.save(c.state);
  await c.purchaseWorldOffer('shop:iron_charm',0,expectedGeneration:c.restoreGeneration);
  final id=c.state.inventory.equipment.values.single.id;
  final sword=await c.acquireExWorldItem('ex_offer:trial_sword',1,expectedGeneration:c.restoreGeneration);
  for(var i=0;i<5;i++){await c.enhanceWorldItem(id,i,expectedGeneration:c.restoreGeneration);}
  await c.enhanceWorldItem(sword.id,0,expectedGeneration:c.restoreGeneration);
  expect(c.state.world.gold,78);expect(c.state.world.magicCrystals,9);
  expect(c.state.inventory.stacks[iron],4);
  await c.equipWorldItem(id,expectedGeneration:c.restoreGeneration);
  await c.equipWorldItem(sword.id,expectedGeneration:c.restoreGeneration);
  await c.setExManualSkillSlot(0,instanceId:sword.id,skillId:manual.id,expectedGeneration:c.restoreGeneration);
  await c.learnWorldSkill(attack.id,expectedGeneration:c.restoreGeneration,expectedRevision:0);
  await c.equipWorldSkill(attack.id,expectedGeneration:c.restoreGeneration,expectedRevision:1);
  await c.startWorldBattle('p01_hunt');
  final b=c.state.world.battle!;
  expect(b.executionVersion,14);expect(c.state.world.approvedEconomyVersion,1);
  final file=File('${dir.path}/${LocalStore.fileName}'),saved=await file.readAsString();
  final fe=FeProgressStore(directory:dir);
  await fe.record('integration-question',true);
  await fe.setFlag('integration-question',true);
  final portable=await c.exportPortableBackup();
  for(final field in ['exAttacks','relicRecovery']){
   final payload=jsonDecode(saved) as Map<String,dynamic>;
   (payload['world']['battle'] as Map).remove(field);
   expect(()=>AppStateData.fromJson(payload),throwsFormatException);
  }
  c.state.inventory.addStack('item:iron',WorldEngine.maxRewardResource);
  await store.save(c.state);
  final blocked=integrated(LocalStore(directory:dir));addTearDown(blocked.dispose);await blocked.initialize();
  final full=await file.readAsString();
  expect(blocked.worldCommandUnavailable(WorldCommand.claw),'素材報酬が所持上限を超えます');
  expect(blocked.worldExAttackUnavailable(0),'素材報酬が所持上限を超えます');
  expect(blocked.worldActiveSkillUnavailable(attack.id),'素材報酬が所持上限を超えます');
  expect(blocked.worldCommandUnavailable(WorldCommand.guard),isNull);
  final blockedState=jsonEncode(blocked.state.toJson());
  expect(blocked.worldCommandUnavailable(WorldCommand.retreat),isNull);
  await expectLater(blocked.worldCommand(WorldCommand.claw,b.id,b.turn,expectedGeneration:blocked.restoreGeneration),throwsStateError);
  await expectLater(blocked.useBattleExSkill(0,b.id,b.turn,expectedGeneration:blocked.restoreGeneration),throwsStateError);
  await expectLater(blocked.useBattleActiveSkill(attack.id,b.id,b.turn,expectedGeneration:blocked.restoreGeneration),throwsStateError);
  expect(jsonEncode(blocked.state.toJson()),blockedState);
  expect(blocked.state.skills.learned[attack.id],0);
  expect(await file.readAsString(),full);
  await blocked.worldCommand(WorldCommand.retreat,b.id,b.turn,expectedGeneration:blocked.restoreGeneration);
  expect(blocked.state.world.battle,isNull);
  // Restore the captured valid pre-cap fixture for the independent victory path.
  await file.writeAsString(saved,flush:true);
  final reopened=integrated(LocalStore(directory:dir));addTearDown(reopened.dispose);await reopened.initialize();
  expect(reopened.state.world.battle!.toJson(),b.toJson());
  await reopened.useBattleExSkill(0,b.id,b.turn,expectedGeneration:reopened.restoreGeneration);
  expect(reopened.state.world.battle,isNull);expect(reopened.state.inventory.stacks['item:iron'],1);
  expect(reopened.state.world.gold,93);
  await expectLater(reopened.useBattleExSkill(0,b.id,b.turn,expectedGeneration:reopened.restoreGeneration),throwsStateError);
  final again=integrated(LocalStore(directory:dir));addTearDown(again.dispose);await again.initialize();
  expect(again.state.inventory.stacks['item:iron'],1);expect(again.state.world.gold,93);
  await fe.record('integration-question',false);await fe.setFlag('integration-question',false);
  final generation=again.restoreGeneration;
  final malformed=jsonDecode(portable) as Map<String,dynamic>;
  final player=(malformed['files'] as Map)[PortableBackup.playerName] as Map;
  (player['world']['battle'] as Map).remove('relicRecovery');
  final beforeImport=await file.readAsString();
  await expectLater(again.importPortableBackup(jsonEncode(malformed)),throwsFormatException);
  expect(await file.readAsString(),beforeImport);expect(again.restoreGeneration,generation);expect(again.ready,true);
  expect(await fe.load(),{'integration-question':[true,false]});
  await again.importPortableBackup(portable);
  expect(again.ready,true);expect(again.restoreGeneration,greaterThan(generation));
  expect(again.state.world.battle!.toJson(),b.toJson());
  expect(again.state.world.gold,78);expect(again.state.inventory.stacks['item:iron']??0,0);
  expect(await fe.load(),{'integration-question':[true]});expect(await fe.loadFlags(),{'integration-question'});
  await expectLater(again.useBattleExSkill(0,b.id,b.turn,expectedGeneration:generation),throwsStateError);
  expect(again.state.world.battle!.toJson(),b.toJson());
  await again.useBattleExSkill(0,b.id,b.turn,expectedGeneration:again.restoreGeneration);
  expect(again.state.world.battle,isNull);expect(again.state.world.gold,93);
  expect(again.state.inventory.stacks['item:iron'],1);
  await expectLater(again.useBattleExSkill(0,b.id,b.turn,expectedGeneration:again.restoreGeneration),throwsStateError);
  expect(await File('${dir.path}/${PortableBackup.journalName}').exists(),false);
 });
 // Independent SHA256 golden seeds for R relic eq_1, +5.
 // No guaranteed-probability replacement catalog or forged skill history.
 for(final (seed,effect,level) in [
  (1,RelicEffect.turnEndMagicRecovery,3),
  (3,RelicEffect.lowHpAttack,3),
  (5,RelicEffect.battleStartHeal,2),
  (11,RelicEffect.statusCleanse,3),
  (68,RelicEffect.victoryLifeReward,2),
  (72,RelicEffect.lethalSurvival,4),
 ]){
  test('正式魔遺物 ${effect.name}: 実強化履歴・戦闘snapshot・保存失敗・復元',() async{
   final economy=AbyssApprovedEconomy.trial(approved);
   final dir=await Directory.systemTemp.createTemp('approved-relic-${effect.name}-');
   addTearDown(()=>dir.delete(recursive:true));
   AppController integrated(LocalStore store)=>AppController(store,equipmentCatalog:approved.equipment,summonCatalog:approved.summon,equipmentSkillMaster:ordinary,relicSkillMaster:relic,trialEconomy:economy,enhancementScaling:const EnhancementScaling.approved(),equipmentSkillSeedRandom:_FixedRandom(seed),clockMs:()=>now);
   final store=_FaultStore(dir),c=integrated(store);
   addTearDown(c.dispose);await c.initialize();
   c.state.world.gold=100;c.state.world.magicCrystals=30;
   c.state.inventory.addStack(iron,20);
   c.state.world.cleared.add('p01_main');
   await store.save(c.state);
   await c.purchaseWorldOffer('shop:iron_charm',0,expectedGeneration:c.restoreGeneration);
   final item=c.state.inventory.equipment.values.single;
   expect(item.id,'eq_1');
   for(var i=0;i<5;i++){await c.enhanceWorldItem(item.id,i,expectedGeneration:c.restoreGeneration);}
   final grant=c.state.inventory.equipmentSkillHistories[item.id]!.grants.single;
   final def=relic.skills.values.singleWhere((d)=>d.effect==effect);
   expect(grant.skillId,def.id);expect(grant.level,level);
   await c.equipWorldItem(item.id,expectedGeneration:c.restoreGeneration);
   c.state.world.hp=20;c.state.world.hpAt=now;
   await store.save(c.state);
   final file=File('${dir.path}/${LocalStore.fileName}'),before=await file.readAsString();
   final stateBefore=jsonEncode(c.state.toJson());
   store.fail=true;
   await expectLater(c.startWorldBattle('p01_hunt'),throwsStateError);
   expect(await file.readAsString(),before);expect(jsonEncode(c.state.toJson()),stateBefore);
   store.fail=false;
   await c.startWorldBattle('p01_hunt');
   final b=c.state.world.battle!,value=def.valueAt(level);
   expect(b.relicEffects.keys,[effect]);
   expect(b.relicEffects[effect]!.chanceBps,value.chanceBps);
   expect(b.relicEffects[effect]!.magnitude,value.magnitude);
   if(effect==RelicEffect.battleStartHeal){
    expect(b.relicUses[effect],1);expect(c.state.world.lastRelicHealAt,now);
    expect(c.state.world.hp,greaterThan(20));
   }else{
    expect(b.relicUses[effect]??0,0);
   }
   final saved=await file.readAsString();
   final reopened=integrated(LocalStore(directory:dir));
   addTearDown(reopened.dispose);await reopened.initialize();
   expect(reopened.state.world.battle!.toJson(),b.toJson());
   expect(reopened.state.world.lastRelicHealAt,c.state.world.lastRelicHealAt);
   expect(await file.readAsString(),saved);
   final life=reopened.state.world.lifespan;
   await reopened.worldCommand(WorldCommand.retreat,b.id,b.turn,expectedGeneration:reopened.restoreGeneration);
   expect(reopened.state.world.battle,isNull);expect(reopened.state.world.lifespan,life);
  });
 }

 test('正式経済: 復元前の召喚とお気に入り要求は同一ID/sequenceでも拒否',() async{
  final economy=AbyssApprovedEconomy.trial(approved);
  final dir=await Directory.systemTemp.createTemp('economy-generation-');
  addTearDown(()=>dir.delete(recursive:true));
  final store=LocalStore(directory:dir);
  final rng=_FixedRandom(0);
  final c=AppController(store,equipmentCatalog:approved.equipment,summonCatalog:approved.summon,equipmentSkillMaster:ordinary,relicSkillMaster:relic,trialEconomy:economy,enhancementScaling:const EnhancementScaling.approved(),summonRandom:rng,clockMs:()=>now);
  addTearDown(c.dispose);await c.initialize();
  c.state.world.magicCrystals=30;c.state.world.summonTickets=10;
  c.state.world.cleared.add('p01_main');
  await store.save(c.state);
  await c.purchaseWorldOffer('shop:iron_charm',0,expectedGeneration:c.restoreGeneration);
  final item=c.state.inventory.equipment.values.single,oldGeneration=c.restoreGeneration;
  final file=File('${dir.path}/${LocalStore.fileName}');
  await File('${file.path}.bak').writeAsString(await file.readAsString(),flush:true);
  await c.restoreBackup();
  expect(c.restoreGeneration,isNot(oldGeneration));
  final before=jsonEncode(c.state.toJson()),bytes=await file.readAsString(),calls=rng.calls;
  await expectLater(c.summonWorldItems(SummonPool.equipment,1,0,expectedGeneration:oldGeneration),throwsStateError);
  await expectLater(c.summonWorldItems(SummonPool.equipment,1,0),throwsStateError);
  await expectLater(c.setWorldEquipmentFavorite(item.id,true,expectedGeneration:oldGeneration),throwsStateError);
  await expectLater(c.setWorldEquipmentFavorite(item.id,true),throwsStateError);
  expect(jsonEncode(c.state.toJson()),before);expect(await file.readAsString(),bytes);expect(rng.calls,calls);
  await c.setWorldEquipmentFavorite(item.id,true,expectedGeneration:c.restoreGeneration,expectedFavorite:false);
  expect(c.state.inventory.equipment[item.id]!.favorite,true);
  await expectLater(c.setWorldEquipmentFavorite(item.id,false,expectedGeneration:c.restoreGeneration,expectedFavorite:false),throwsStateError);
  final receipt=await c.summonWorldItems(SummonPool.equipment,1,0,expectedGeneration:c.restoreGeneration);
  expect(receipt.rewards.length,1);
  expect(c.state.inventory.equipment.length,2);
 });
 test('実v1アセットの10連保留: v2への復元、保証/天井結果保持・再抽選なし',() async{
  final oldRaw=jsonDecode(File('test/fixtures/abyss_master_v1.json').readAsStringSync()) as Map<String,dynamic>;
  final old=AbyssMaster.fromJson(jsonEncode({...oldRaw,'enabled':true}));
  expect(raw['equipment'].take(24).toList(),oldRaw['equipment']);
  expect(raw['summon'].take(32).toList(),oldRaw['summon']);
  final dir=await Directory.systemTemp.createTemp('approved-pending-');addTearDown(()=>dir.delete(recursive:true));
  final state=AppStateData.initial();
  state.world.summonTickets=10;
  state.world.cleared.addAll(['p01_main','p02_main','p03_main','p12_main']);
  // Seed existing pity counters in the saved state; the next draw must hit SSR.
  final payload=state.toJson();
  payload['summon']['misses']={'equipment':{'ssr':49}};
  final prepared=AppStateData.fromJson(payload);
  final rng=_FixedRandom(0);
  final engine=SummonEngine(catalog:old.summon,equipmentCatalog:old.equipment,random:rng);
  final plan=engine.prepare(world:prepared.world,state:prepared.summon,pool:SummonPool.equipment,count:10,expectedSequence:0);
  expect(plan.rewards.first.rarity,EquipmentRarity.ssr);
  expect(rng.calls,20);
  final store=LocalStore(directory:dir);await store.save(prepared);
  final newRng=_FixedRandom(0);
  final c=AppController(LocalStore(directory:dir),loadAbyssMaster:()async=>approved,summonRandom:newRng,clockMs:()=>now);
  addTearDown(c.dispose);await c.initialize();
  expect(c.state.summon.pending!.toJson(),plan.toJson());
  final receipt=await c.summonWorldItems(SummonPool.equipment,10,0);
  expect(receipt.rewards.map((r)=>r.masterId),plan.rewards.map((r)=>r.masterId));
  expect(c.state.summon.misses(SummonPool.equipment),plan.misses);
  expect(c.state.world.summonTickets,0);expect(c.state.inventory.equipment.length,10);
  expect(newRng.calls,0);
 });
}
