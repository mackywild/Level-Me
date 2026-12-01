import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/models/app_state.dart';
import 'package:level_me/services/local_store.dart';
import 'package:level_me/world/world_catalog.dart';
import 'package:level_me/world/abyss_approved_skill_catalog.dart';
import 'package:level_me/world/abyss_equipment.dart';
import 'package:level_me/world/abyss_equipment_enhancement_draw.dart';
import 'package:level_me/world/abyss_equipment_skill_odds.dart';
import 'package:level_me/world/abyss_equipment_skill_policy.dart';
import 'package:level_me/world/abyss_inventory.dart';
import 'package:level_me/world/abyss_master.dart';
import 'package:level_me/world/abyss_relic_enhancement_draw.dart';
import 'package:level_me/world/abyss_summon.dart';
import 'package:level_me/world/abyss_summon_transaction.dart';
import 'package:level_me/world/world_engine.dart';

void main(){
 final raw=jsonDecode(File('test/fixtures/upper_rarity_trial.json').readAsStringSync()) as Map<String,dynamic>;
 final root=jsonDecode(File(AbyssMaster.assetPath).readAsStringSync()) as Map<String,dynamic>;
 final ordinary=AbyssApprovedSkillCatalog.ordinary(),relic=AbyssApprovedSkillCatalog.relic();
 test('upper trial: 33 distinct items, eight slots and approved milestone histories',() async {
  expect(raw['approved'],false);
  final all=<EquipmentDefinition>[];
  final inv=AbyssInventory();inv.activateEquipmentSkills(36);inv.addStack('item:trial',660);
  for(final tier in raw['tiers'] as List){
   final rarity=EquipmentRarity.values.byName(tier['rarity'] as String);
   final items=<EquipmentDefinition>[];
   for(final j in tier['items'] as List){
    final d=EquipmentDefinition(id:j['id'] as String,name:j['name'] as String,slot:EquipmentSlot.values.byName(j['slot'] as String),rarity:rarity,physical:j['physical'] as int,magic:j['magic'] as int,defense:j['defense'] as int);
    final baseline=(root['equipment'] as List).singleWhere((e)=>e['id']==j['baseline']);
    expect(baseline['slot'],d.slot.name);
    for(final key in ['physical','magic','defense']){expect(j[key],(baseline[key] as int)*(tier['scale'] as int)~/100);}
    items.add(d);
    final item=inv.addEquipment(d.id,d.slot,d.rarity);
    for(var i=0;i<20;i++){
     final current=inv.equipment[item.id]!,isRelic=d.slot==EquipmentSlot.relic;
     final grant=isRelic?RelicEnhancementDraw.prepare(inv,current,relic):EquipmentEnhancementDraw.prepare(inv,current,ordinary);
     inv.enhanceWithMaterial(item.id,i,'item:trial',1,skillGrant:grant,relicFingerprint:isRelic&&grant!=null?RelicEnhancementDraw.fingerprint(relic):null);
    }
    final history=inv.equipmentSkillHistories[item.id]!;
    expect(history.grants.map((g)=>g.milestone),EquipmentSkillPolicy.milestones(rarity));
    expect(history.grants.every((g)=>EquipmentSkillPolicy.validSkillLevel(g.level)),true);
    expect(const EnhancementScaling.approved().apply(d.physical,20),d.physical*2);
   }
   expect(items.length,11);
   for(final slot in EquipmentSlot.values){expect(items.where((e)=>e.slot==slot).length,slot==EquipmentSlot.hands?4:1);}
   all.addAll(items);
  }
  expect(EquipmentCatalog(all).definitions.length,33);
  final restored=AbyssInventory.fromJson(jsonDecode(jsonEncode(inv.toJson())) as Map<String,dynamic>);
  ordinary.validateInventory(restored,allowRelicHistory:true);
  RelicEnhancementDraw.validateInventory(restored,relic);
  expect(restored.toJson(),inv.toJson());
  // Explicit test catalog only: write all 33 +20 histories to a real LocalStore.
  WorldCatalog.loadJson(File(WorldCatalog.assetPath).readAsStringSync());
  final dir=await Directory.systemTemp.createTemp('upper-rarity-trial-');
  addTearDown(()=>dir.delete(recursive:true));
  final catalog=EquipmentCatalog(all);
  void validate(AppStateData data){
   for(final item in data.inventory.equipment.values){catalog.require(item);}
   ordinary.validateInventory(data.inventory,allowRelicHistory:true);
   RelicEnhancementDraw.validateInventory(data.inventory,relic);
  }
  final store=LocalStore(directory:dir)..validatePlayer=validate;
  final initial=AppStateData.initial().toJson();
  initial['inventory']=inv.toJson();
  final player=AppStateData.fromJson(jsonDecode(jsonEncode(initial)) as Map<String,dynamic>);
  await store.save(player);
  final primary=File('${dir.path}/${LocalStore.fileName}');
  final bytes=await primary.readAsString();
  final reopened=LocalStore(directory:dir)..validatePlayer=validate;
  final loaded=await reopened.load();
  expect(loaded.inventory.toJson(),inv.toJson());
  expect(loaded.inventory.equipment.length,33);
  expect(loaded.inventory.equipment.values.every((e)=>e.enhancement==20),true);
  final baseStats=WorldStats.fromRanks(level:1,fitness:1,intelligence:1,discipline:1,creativity:1);
  for(final item in loaded.inventory.equipment.values.toList()){
   loaded.inventory.equip(item.id);
   final def=catalog.require(item);
   // Other slots can still be equipped; compare the total from the actual loadout.
   final equipped=loaded.inventory.equipped.values.map((id)=>catalog.require(loaded.inventory.equipment[id]!)).toList();
   expect(equipped.contains(def),true);
   final stats=catalog.apply(baseStats,loaded.inventory,scaling:const EnhancementScaling.approved());
   expect(stats.physical,baseStats.physical+equipped.fold<int>(0,(v,d)=>v+d.physical*2));
   expect(stats.magic,baseStats.magic+equipped.fold<int>(0,(v,d)=>v+d.magic*2));
   expect(stats.defense,baseStats.defense+equipped.fold<int>(0,(v,d)=>v+d.defense*2));
  }
  expect(await primary.readAsString(),bytes);
  // Normal prologue catalog must not accept the explicitly injected candidate equipment.
  final prologue=AbyssMaster.fromJson(jsonEncode(root)).equipment;
  final normal=LocalStore(directory:dir)..validatePlayer=(data){
   for(final item in data.inventory.equipment.values){prologue.require(item);}
  };
  await expectLater(normal.load(),throwsStateError);
  expect(await primary.readAsString(),bytes);
 });
 test('upper probability and pity remain isolated from prologue unlocks',(){
  const policy=SummonPolicy();
  for(final rarity in [EquipmentRarity.ur,EquipmentRarity.lr,EquipmentRarity.gr]){
   final counts=List<int>.filled(EquipmentRarity.values.length,0);
   for(var i=0;i<10000;i++){
    final outcome=policy.draw(highestUnlocked:rarity,roll:i,misses:const {});
    counts[outcome.rarity.index]++;
   }
   expect(counts,policy.effectiveWeights(rarity));
   expect(EquipmentSkillOdds.weights(rarity).reduce((a,b)=>a+b),10000);
   final pity=policy.draw(highestUnlocked:rarity,roll:0,misses:{rarity:SummonPolicy.pityLimits[rarity]!-1});
   expect(pity.rarity,rarity);expect(pity.misses[rarity],0);
  }
  expect(SummonEngine.highestUnlockedFor(WorldState()),EquipmentRarity.r);
  final cleared=WorldState(cleared:{for(var n=1;n<=21;n++)WorldCatalog.mainId(n)});
  expect(SummonEngine.highestUnlockedFor(cleared),EquipmentRarity.ssr);
  final lockedMisses={for(final tier in [EquipmentRarity.ur,EquipmentRarity.lr,EquipmentRarity.gr,EquipmentRarity.ex])tier:SummonPolicy.pityLimits[tier]!-1};
  for(var roll=0;roll<10000;roll++){
   final outcome=policy.draw(highestUnlocked:SummonEngine.highestUnlockedFor(cleared),roll:roll,misses:lockedMisses,guaranteeSr:true);
   expect(outcome.rarity.index,lessThanOrEqualTo(EquipmentRarity.ssr.index));
   for(final tier in lockedMisses.keys){expect(outcome.misses[tier],lockedMisses[tier]);}
  }
  for(final tier in raw['tiers'] as List){
   for(final candidate in tier['items'] as List){
    final changed={...root,'equipment':[...(root['equipment'] as List),candidate]};
    expect(()=>AbyssMaster.fromJson(jsonEncode(changed)),throwsFormatException);
   }
  }
  expect(AbyssMaster.fromJson(jsonEncode(root)).enabled,false);
 });
}
