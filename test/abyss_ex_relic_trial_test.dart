import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/world/abyss_approved_skill_catalog.dart';
import 'package:level_me/world/abyss_equipment.dart';
import 'package:level_me/world/abyss_equipment_skill_pool.dart';
import 'package:level_me/world/abyss_ex_equipment_master.dart';
import 'package:level_me/world/abyss_ex_equipment_skill.dart';
import 'package:level_me/world/abyss_inventory.dart';
import 'package:level_me/world/abyss_relic_skill_master.dart';
import 'package:level_me/world/abyss_relic_trigger_runtime.dart';

void main(){
 final relic=AbyssApprovedSkillCatalog.relic(),ordinary=AbyssApprovedSkillCatalog.ordinary();
 const id='equipment:trial_soul_core';
 final candidate=EquipmentCatalog(const [EquipmentDefinition(id:id,name:'魂葬の聖核（試験）',slot:EquipmentSlot.relic,rarity:EquipmentRarity.ex)]);
 final pool=RelicEquipmentSkillPool(relic.skills.values.map((s)=>EquipmentSkillCandidate(id:s.id,pool:EquipmentSkillPool.relic,rarity:s.rarity)));
 test('EX relic remains isolated: normal EX and relic acquisition paths reject it',(){
  final effect=ExEffectRule.special(id:'equipment_ex_effect:trial_soul',stacking:ExEffectStacking.additive,cap:1000);
  final fixed=ExFixedSkillDefinition(id:'equipment_ex_skill:trial_soul',name:'試験固有',activation:ExSkillActivation.automatic,effects:[ExFixedEffect(ruleId:effect.id,valuesByLevel:{1:100})]);
  expect(()=>ExEquipmentMaster(equipment:candidate,randomMaster:ordinary,layouts:[
   ExEquipmentSkillLayout(masterId:id,slot:EquipmentSlot.relic,fixedSkills:[ExFixedEquipmentSkill(id:fixed.id,level:1)],randomMilestones:[3,6,9,12,16,20]),
  ],fixedSkills:[fixed],effectRules:[effect]),throwsArgumentError);
  final item=EquipmentInstance(id:'preview',masterId:id,slot:EquipmentSlot.relic,rarity:EquipmentRarity.ex);
  expect(()=>relic.draw(item,(_)=>0),throwsStateError);
  expect(()=>pool.drawWithLevelBand(EquipmentRarity.ex,(_)=>0),throwsUnsupportedError);
 });
 test('prototype only: six GR-band relic rolls plus fixed contribution respect existing caps',(){
  final fixed=relic.skills.values.singleWhere((s)=>s.effect==RelicEffect.victoryLifeReward);
  final contributions=[RelicSkillContribution(skillId:fixed.id,level:10)];
  for(final roll in [0,69,70,94,95,99]){
   final values=[roll,0,9999];
   final result=pool.drawWithLevelBand(EquipmentRarity.gr,(bound){final v=values.removeAt(0);expect(v,inInclusiveRange(0,bound-1));return v;});
   expect(result.band.minimum,10);
   expect(relic.skills.containsKey(result.skill.id),true);
   contributions.add(RelicSkillContribution(skillId:result.skill.id,level:10));
  }
  final snapshot=RelicEffectSnapshot.resolve(relic,contributions);
  expect(snapshot.effects[RelicEffect.victoryLifeReward]!.chanceBps,1000);
  expect(snapshot.effects[RelicEffect.victoryLifeReward]!.magnitude,3);
  for(final entry in snapshot.effects.entries){
   final rule=relic.rules[entry.key]!;
   expect(entry.value.chanceBps,lessThanOrEqualTo(rule.chanceCapBps));
   expect(entry.value.magnitude,lessThanOrEqualTo(rule.magnitudeCap));
  }
 });
}
