import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/world/abyss_approved_skill_catalog.dart';
import 'package:level_me/world/abyss_equipment.dart';
import 'package:level_me/world/abyss_equipment_effects.dart';
import 'package:level_me/world/abyss_equipment_skill_master.dart';
import 'package:level_me/world/abyss_ex_battle_attack.dart';
import 'package:level_me/world/abyss_ex_equipment_master.dart';
import 'package:level_me/world/abyss_ex_equipment_skill.dart';
import 'package:level_me/world/abyss_ex_equipment_transaction.dart';
import 'package:level_me/world/abyss_enhancement.dart';
import 'package:level_me/world/abyss_inventory.dart';
import 'package:level_me/world/world_engine.dart';

void main(){
 const sword='equipment:trial_demon_sword',armor='equipment:trial_underworld_armor',ring='equipment:trial_abyss_ring';
 const iron='item:trial_normal',ex='item:trial_ex';
 final ordinary=AbyssApprovedSkillCatalog.ordinary();
 final catalog=EquipmentCatalog(const [
  EquipmentDefinition(id:sword,name:'魔人の大剣（試験）',slot:EquipmentSlot.hands,rarity:EquipmentRarity.ex,physical:40),
  EquipmentDefinition(id:armor,name:'冥王の鎧（試験）',slot:EquipmentSlot.body,rarity:EquipmentRarity.ex,defense:30),
  EquipmentDefinition(id:ring,name:'深淵の環（試験）',slot:EquipmentSlot.ring,rarity:EquipmentRarity.ex,magic:10),
 ]);
 ExEffectRule shared(EquipmentEffect e)=>ExEffectRule.normal(effect:e,stacking:ExEffectStacking.additive,capScope:ExEffectCapScope.sharedWithNormal,cap:EquipmentSkillMaster.approvedCaps[e]!);
 final rules=[shared(EquipmentEffect.physicalPercent),shared(EquipmentEffect.defensePercent),shared(EquipmentEffect.energyDiscount)];
 final attackRule=ExEffectRule.special(id:'equipment_ex_effect:manual_attack',stacking:ExEffectStacking.additive,cap:1000000);
 ExEquipmentMaster build({int power=1000}){
  final fixed=[
   for(var i=0;i<3;i++)ExFixedSkillDefinition(id:'equipment_ex_skill:individual_$i',name:'試験固定$i',activation:ExSkillActivation.automatic,effects:[ExFixedEffect(ruleId:rules[i].id,valuesByLevel:{1:i==0?power:1000})]),
  ];
  final attack=ExFixedSkillDefinition(id:'equipment_ex_skill:individual_attack',name:'試験大剣技',activation:ExSkillActivation.manual,manualSpec:ExManualSkillSpec(physicalCost:2,cooldown:2,maxUses:2,attackAttribute:ExAttackAttribute.physical),effects:[ExFixedEffect(ruleId:attackRule.id,valuesByLevel:{1:15000})]);
  return ExEquipmentMaster(equipment:catalog,randomMaster:ordinary,layouts:[
   for(var i=0;i<3;i++)ExEquipmentSkillLayout(masterId:catalog.definitions[i].id,slot:catalog.definitions[i].slot,fixedSkills:[ExFixedEquipmentSkill(id:fixed[i].id,level:1),if(i==0)ExFixedEquipmentSkill(id:attack.id,level:1)],randomMilestones:[3,6,9,12,16,20]),
  ],fixedSkills:[...fixed,attack],effectRules:[...rules,attackRule]);
 }
 test('three EX trial layouts: acquisition, +20, material ledger, shared effects and tampered master rejection',(){
  final master=build(),schedule=EnhancementMaterialSchedule(List.filled(20,1));
  final policy=ExEquipmentTransactionPolicy(master:master,enableAutomaticEffects:true,enableManualPlanning:true,enableManualExecution:true,normalMaterials:[iron],exMaterials:[ex],recipes:[
   for(final id in [sword,armor,ring])ExEnhancementRecipe(masterId:id,materials:ExEnhancementMaterialPlan(normalMaterialId:iron,exMaterialId:ex,normalSchedule:schedule,exSchedule:schedule),gold:1),
  ],offers:[for(var i=0;i<3;i++)ExAcquisitionOffer(id:'ex_offer:individual_$i',masterId:catalog.definitions[i].id,magicCrystals:1)]);
  final inv=AbyssInventory();inv.activateEquipmentSkills(36);inv.addStack(iron,60);inv.addStack(ex,60);
  final world=WorldState()..gold=60..magicCrystals=3;
  for(var i=0;i<3;i++){
   final item=policy.acquire(world,inv,catalog,'ex_offer:individual_$i',i);
   expect(master.resolveFixedSkills(item).length,i==0?2:1);
   for(var level=0;level<20;level++){policy.enhance(world,inv,catalog,item.id,level);}
   final current=inv.equipment[item.id]!;
   expect(inv.equipmentSkillHistories[item.id]!.grants.map((g)=>g.milestone),[3,6,9,12,16,20]);
   policy.requireEquippable(inv,current);inv.equip(item.id);
  }
  expect(world.gold,0);expect(world.magicCrystals,0);expect(world.shopSequence,3);
  expect(inv.stacks[iron]??0,0);expect(inv.stacks[ex]??0,0);
  final snapshot=policy.snapshot(inv);
  for(final rule in rules){expect(snapshot.value(rule.normalEffect!),inInclusiveRange(1000,rule.cap));}
  final restored=AbyssInventory.fromJson(jsonDecode(jsonEncode(inv.toJson())) as Map<String,dynamic>);
  policy.validateInventory(restored,catalog);
  expect(restored.toJson(),inv.toJson());
  expect(()=>build(power:1001).validateInventory(restored),throwsFormatException);
  expect(policy.battleAttacks(restored,0),isEmpty);
 });
}
