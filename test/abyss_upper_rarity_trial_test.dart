import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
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
 test('upper trial: 33 distinct items, eight slots and approved milestone histories',(){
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
  final candidate=(raw['tiers'] as List).first['items'].first;
  final changed={...root,'equipment':[...(root['equipment'] as List),candidate]};
  expect(()=>AbyssMaster.fromJson(jsonEncode(changed)),throwsFormatException);
  expect(AbyssMaster.fromJson(jsonEncode(root)).enabled,false);
 });
}
