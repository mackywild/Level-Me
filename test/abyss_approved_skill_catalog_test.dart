import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/world/abyss_approved_skill_catalog.dart';
import 'package:level_me/world/abyss_equipment_effects.dart';
import 'package:level_me/world/abyss_equipment_enhancement_draw.dart';
import 'package:level_me/world/abyss_equipment_skill_master.dart';
import 'package:level_me/world/abyss_equipment_skill_pool.dart';
import 'package:level_me/world/abyss_equipment_skill_policy.dart';
import 'package:level_me/world/abyss_inventory.dart';
import 'package:level_me/world/abyss_relic_enhancement_draw.dart';
import 'package:level_me/world/abyss_relic_skill_master.dart';
import 'package:level_me/world/abyss_relic_trigger_runtime.dart';

void main(){
 final ordinary=AbyssApprovedSkillCatalog.ordinary(),relic=AbyssApprovedSkillCatalog.relic();
 const iron='item:iron';
 test('Q106–108: 全14候補・名称・希少度・部位・Lv1〜10実効値',(){
  const expected=<EquipmentEffect,({String suffix,String name,EquipmentSlot slot,EquipmentSkillRarity rarity,int perLevel})>{
   EquipmentEffect.physicalPercent:(suffix:'physical_power',name:'剛力',slot:EquipmentSlot.hands,rarity:EquipmentSkillRarity.common,perLevel:200),
   EquipmentEffect.magicPercent:(suffix:'magic_power',name:'魔導',slot:EquipmentSlot.hands,rarity:EquipmentSkillRarity.common,perLevel:200),
   EquipmentEffect.criticalChance:(suffix:'critical',name:'急所看破',slot:EquipmentSlot.hands,rarity:EquipmentSkillRarity.rare,perLevel:100),
   EquipmentEffect.penetration:(suffix:'penetration',name:'破甲',slot:EquipmentSlot.hands,rarity:EquipmentSkillRarity.rare,perLevel:100),
   EquipmentEffect.extraAttackChance:(suffix:'extra_attack',name:'連撃',slot:EquipmentSlot.hands,rarity:EquipmentSkillRarity.ultraRare,perLevel:200),
   EquipmentEffect.defensePercent:(suffix:'defense',name:'鉄壁',slot:EquipmentSlot.body,rarity:EquipmentSkillRarity.common,perLevel:200),
   EquipmentEffect.hpPercent:(suffix:'hp',name:'生命力',slot:EquipmentSlot.body,rarity:EquipmentSkillRarity.common,perLevel:200),
   EquipmentEffect.evasionChance:(suffix:'evasion',name:'身かわし',slot:EquipmentSlot.body,rarity:EquipmentSkillRarity.rare,perLevel:50),
   EquipmentEffect.resistance:(suffix:'resistance',name:'抗魔',slot:EquipmentSlot.body,rarity:EquipmentSkillRarity.rare,perLevel:100),
   EquipmentEffect.damageReduction:(suffix:'damage_reduction',name:'堅守',slot:EquipmentSlot.body,rarity:EquipmentSkillRarity.ultraRare,perLevel:100),
   EquipmentEffect.naturalRecovery:(suffix:'natural_recovery',name:'活力',slot:EquipmentSlot.ring,rarity:EquipmentSkillRarity.common,perLevel:1000),
   EquipmentEffect.energyDiscount:(suffix:'energy_discount',name:'節制',slot:EquipmentSlot.ring,rarity:EquipmentSkillRarity.rare,perLevel:100),
   EquipmentEffect.cooldownReduction:(suffix:'cooldown',name:'迅速',slot:EquipmentSlot.ring,rarity:EquipmentSkillRarity.rare,perLevel:100),
   EquipmentEffect.rewardPercent:(suffix:'reward',name:'福運',slot:EquipmentSlot.ring,rarity:EquipmentSkillRarity.ultraRare,perLevel:200),
  };
  expect(ordinary.entries.length,14);
  expect(ordinary.entries.map((e)=>e.effect).toSet(),EquipmentEffect.values.toSet());
  expect(AbyssApprovedSkillCatalog.ordinaryNames.length,14);
  for(final entry in ordinary.entries){
   final x=expected[entry.effect]!;
   expect(entry.id,'equipment_skill:${x.suffix}');
   expect(AbyssApprovedSkillCatalog.ordinaryNames[entry.id],x.name);
   expect(entry.pool,EquipmentSkillPoolOdds.poolForSlot(x.slot));expect(entry.rarity,x.rarity);expect(entry.perLevel,x.perLevel);
   final inv=AbyssInventory();
   final item=inv.addEquipment('equipment:curve',x.slot,EquipmentRarity.r);
   inv.addStack(iron,5);
   for(var i=0;i<5;i++){inv.enhanceWithMaterial(item.id,i,iron,1);}
   inv.equip(item.id);
   for(var level=1;level<=10;level++){
    final snapshot=ordinary.effectPolicy.snapshot(inv,[EquipmentSkillGrant(instanceId:item.id,milestone:5,skillId:entry.id,level:level)]);
    expect(snapshot.value(entry.effect),x.perLevel*level);
   }
  }
 });
 test('Q109–112: 全6候補の曲線・希少度・重複・上限・成功回数',(){
  const expected=<RelicEffect,({String suffix,String name,EquipmentSkillRarity rarity,int chance,int chanceStep,int magnitude,int magnitudeStep,RelicStacking stacking,int chanceCap,int magnitudeCap,int? uses,int? threshold})>{
   RelicEffect.battleStartHeal:(suffix:'battle_start_heal',name:'生命の残響',rarity:EquipmentSkillRarity.common,chance:10000,chanceStep:0,magnitude:0,magnitudeStep:100,stacking:RelicStacking.additive,chanceCap:10000,magnitudeCap:3000,uses:1,threshold:null),
   RelicEffect.turnEndMagicRecovery:(suffix:'turn_end_magic_recovery',name:'魔力循環',rarity:EquipmentSkillRarity.common,chance:0,chanceStep:200,magnitude:2,magnitudeStep:0,stacking:RelicStacking.additive,chanceCap:4000,magnitudeCap:4,uses:2,threshold:null),
   RelicEffect.lowHpAttack:(suffix:'low_hp_attack',name:'窮地覚醒',rarity:EquipmentSkillRarity.rare,chance:10000,chanceStep:0,magnitude:0,magnitudeStep:300,stacking:RelicStacking.additive,chanceCap:10000,magnitudeCap:9000,uses:null,threshold:3000),
   RelicEffect.statusCleanse:(suffix:'status_cleanse',name:'浄化の刻印',rarity:EquipmentSkillRarity.rare,chance:0,chanceStep:300,magnitude:0,magnitudeStep:0,stacking:RelicStacking.additive,chanceCap:6000,magnitudeCap:0,uses:2,threshold:null),
   RelicEffect.lethalSurvival:(suffix:'lethal_survival',name:'不滅の魂',rarity:EquipmentSkillRarity.ultraRare,chance:0,chanceStep:500,magnitude:0,magnitudeStep:0,stacking:RelicStacking.highestOnly,chanceCap:5000,magnitudeCap:0,uses:1,threshold:null),
   RelicEffect.victoryLifeReward:(suffix:'victory_life_reward',name:'魂の収奪',rarity:EquipmentSkillRarity.ultraRare,chance:0,chanceStep:100,magnitude:3,magnitudeStep:0,stacking:RelicStacking.highestOnly,chanceCap:1000,magnitudeCap:3,uses:1,threshold:null),
  };
  expect(relic.skills.length,6);expect(relic.rules.keys.toSet(),RelicEffect.values.toSet());
  expect(relic.skills.values.map((s)=>s.effect).toSet(),RelicEffect.values.toSet());
  for(final s in relic.skills.values){
   final x=expected[s.effect]!,r=relic.rules[s.effect]!;
   expect(s.id,'equipment_relic_skill:${x.suffix}');expect(s.name,x.name);expect(s.rarity,x.rarity);
   for(var level=1;level<=10;level++){
    expect(s.valueAt(level),(chanceBps:x.chance+x.chanceStep*level,magnitude:x.magnitude+x.magnitudeStep*level));
   }
   expect(r.stacking,x.stacking);expect(r.chanceCapBps,x.chanceCap);expect(r.magnitudeCap,x.magnitudeCap);expect(r.maxUses,x.uses);expect(r.hpThresholdBps,x.threshold);
   final snapshot=RelicEffectSnapshot.resolve(relic,List.filled(6,RelicSkillContribution(skillId:s.id,level:10)));
   expect(snapshot.effects[s.effect]!.chanceBps,x.chanceCap);
   expect(snapshot.effects[s.effect]!.magnitude,x.magnitudeCap);
   if(s.effect==RelicEffect.lowHpAttack){
    expect(snapshot.attackBonus(EquipmentEffect.physicalPercent,25000,30,100),30000);
    expect(snapshot.attackBonus(EquipmentEffect.magicPercent,25000,31,100),25000);
   }
  }
 });
 test('全プールの希少度70/25/5と均等候補',(){
  final odds=EquipmentSkillPoolOdds([
   for(final e in ordinary.entries)EquipmentSkillCandidate(id:e.id,pool:e.pool,rarity:e.rarity),
   for(final s in relic.skills.values)EquipmentSkillCandidate(id:s.id,pool:EquipmentSkillPool.relic,rarity:s.rarity),
  ]);
  const counts={EquipmentSkillPool.attack:[2,2,1],EquipmentSkillPool.defense:[2,2,1],EquipmentSkillPool.special:[1,2,1],EquipmentSkillPool.relic:[2,2,2]};
  for(final pool in EquipmentSkillPool.values){
   expect(odds.totalWeight(pool),100);
   final totals=<String,int>{};
   for(var roll=0;roll<100;roll++){
    final tier=roll<70?0:roll<95?1:2;
    for(var candidate=0;candidate<counts[pool]![tier];candidate++){
     final rolls=[roll,candidate];
     final chosen=odds.draw(pool,(_)=>rolls.removeAt(0));
     expect(chosen.rarity,EquipmentSkillRarity.values[tier]);
     totals[chosen.id]=(totals[chosen.id]??0)+1;
    }
   }
   for(final tier in EquipmentSkillRarity.values){
    final candidates=odds.candidatesFor(pool,tier);
    expect(candidates.length,counts[pool]![tier.index]);
    for(final c in candidates){expect(totals[c.id],EquipmentSkillPoolOdds.weights[tier]);}
   }
  }
 });
 test('RV-259: 独立計算済み固定seed/個体/段階golden・保存復元',(){
  // SHA-256 big-endian rejection sampling independently calculated using
  // Python hashlib; these are literals, not values generated by the code under test.
  void check(EquipmentSlot slot,EquipmentRarity rarity,int seed,List<(String,int)> expected){
   final inv=AbyssInventory();inv.activateEquipmentSkills(seed);inv.addStack(iron,20);
   final item=inv.addEquipment('equipment:golden',slot,rarity);
   expect(item.id,'eq_1');
   final isRelic=slot==EquipmentSlot.relic;
   for(var i=0;i<20;i++){
    final current=inv.equipment[item.id]!;
    final grant=isRelic?RelicEnhancementDraw.prepare(inv,current,relic):EquipmentEnhancementDraw.prepare(inv,current,ordinary);
    inv.enhanceWithMaterial(item.id,i,iron,1,skillGrant:grant,relicFingerprint:isRelic&&grant!=null?RelicEnhancementDraw.fingerprint(relic):null);
   }
   final restored=AbyssInventory.fromJson(jsonDecode(jsonEncode(inv.toJson())) as Map<String,dynamic>);
   final history=restored.equipmentSkillHistories[item.id]!;
   expect(history.grants.map((g)=>g.milestone),EquipmentSkillPolicy.milestones(rarity));
   final prefix=isRelic?'equipment_relic_skill:':'equipment_skill:';
   expect(history.grants.map((g)=>(g.skillId,g.level)),expected.map((x)=>('$prefix${x.$1}',x.$2)));
   expect(history.grants.every((g)=>g.ruleVersion==1),true);
   ordinary.validateInventory(restored,allowRelicHistory:isRelic);
   if(isRelic)RelicEnhancementDraw.validateInventory(restored,relic);
   expect(restored.toJson(),inv.toJson());
  }
  check(EquipmentSlot.hands,EquipmentRarity.r,36,[('magic_power',6)]);
  check(EquipmentSlot.body,EquipmentRarity.r,36,[('defense',6)]);
  check(EquipmentSlot.ring,EquipmentRarity.r,36,[('natural_recovery',6)]);
  check(EquipmentSlot.relic,EquipmentRarity.r,36,[('turn_end_magic_recovery',5)]);
  check(EquipmentSlot.hands,EquipmentRarity.gr,36,[('magic_power',5),('magic_power',7),('physical_power',5),('extra_attack',6),('extra_attack',9),('physical_power',7)]);
  check(EquipmentSlot.body,EquipmentRarity.gr,36,[('defense',5),('defense',7),('hp',5),('damage_reduction',6),('damage_reduction',9),('hp',7)]);
  check(EquipmentSlot.ring,EquipmentRarity.gr,36,[('natural_recovery',5),('natural_recovery',7),('natural_recovery',5),('reward',6),('reward',9),('natural_recovery',7)]);
  check(EquipmentSlot.relic,EquipmentRarity.gr,36,[('battle_start_heal',8),('low_hp_attack',1),('turn_end_magic_recovery',8),('victory_life_reward',1),('battle_start_heal',9),('turn_end_magic_recovery',1)]);
 });
 test('Q115: 正式定義は未接続・稼働master無効維持',(){
  expect(AbyssApprovedSkillCatalog.contentVersion,1);
  expect(AbyssApprovedSkillCatalog.productionEnabled,false);
  final data=jsonDecode(File('assets/master/abyss_master.json').readAsStringSync()) as Map<String,dynamic>;
  expect(data['enabled'],false);
  expect(data.containsKey('equipmentSkills'),false);
  expect(data.containsKey('relicSkills'),false);
 });
}
