import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'abyss_inventory.dart';
import 'abyss_equipment_skill_policy.dart';
import 'abyss_equipment_skill_pool.dart';
import 'abyss_equipment_skill_odds.dart';
import 'abyss_relic_skill_master.dart';
import 'abyss_relic_trigger_runtime.dart';

/// A distinct deterministic draw domain; no reroll when a save is retried.
class RelicEnhancementDraw {
 const RelicEnhancementDraw._();
 // Keep existing v1 fingerprints byte-for-byte. Refuse a future change to
 // the shared draw tables unless a new domain and migration are introduced.
 static void _requireV1Rules(){
  const tiers=[70,25,5];
  const weights=[[6500,2900,590,10],[5500,3500,970,30],[4500,4000,1440,60],[3500,4300,2100,100],[2500,4500,2800,200],[1500,4000,4200,300]];
  const stages=[[5],[5,10],[5,10,15],[5,10,15,20],[4,8,12,16,20],[3,6,9,12,16,20]];
  const rarities=[EquipmentRarity.r,EquipmentRarity.sr,EquipmentRarity.ssr,EquipmentRarity.ur,EquipmentRarity.lr,EquipmentRarity.gr];
  bool same(List<int> a,List<int> b)=>a.length==b.length&&List.generate(a.length,(i)=>a[i]==b[i]).every((v)=>v);
  if(RelicSkillMaster.version!=1||EquipmentSkillOdds.version!=1||EquipmentSkillPoolOdds.version!=1||
     EquipmentSkillOdds.rollCount!=10000||
     !same(EquipmentSkillRarity.values.map((v)=>EquipmentSkillPoolOdds.weights[v]!).toList(),tiers)||
     EquipmentSkillLevelBand.values.map((v)=>'${v.minimum}:${v.maximum}').join(',')!='1:3,4:6,7:9,10:10'||
     EquipmentSkillPolicy.milestones(EquipmentRarity.n).isNotEmpty||
     EquipmentSkillPolicy.maxEnhancement!=20||EquipmentSkillPolicy.minSkillLevel!=1||EquipmentSkillPolicy.maxSkillLevel!=10){
   throw StateError('Relic draw v1 rules changed');
  }
  for(var i=0;i<rarities.length;i++){
   if(!same(EquipmentSkillOdds.weights(rarities[i]),weights[i])||!same(EquipmentSkillPolicy.milestones(rarities[i]),stages[i]))throw StateError('Relic draw v1 rules changed');
  }
 }
 static String fingerprint(RelicSkillMaster master){
  _requireV1Rules();
  final skills=master.skills.values.toList()..sort((a,b)=>a.id.compareTo(b.id));
  final rules=master.rules.values.toList()..sort((a,b)=>a.effect.name.compareTo(b.effect.name));
  return sha256.convert(utf8.encode(jsonEncode(['relic-master',RelicSkillMaster.version,
   for(final r in rules)[r.effect.name,r.stacking.name,r.chanceCapBps,r.magnitudeCap,r.maxUses,r.hpThresholdBps],
   for(final s in skills)[s.id,s.name,s.rarity.name,s.effect.name,s.chanceBpsByLevel,s.magnitudeByLevel],
  ]))).toString();
 }
 static StoredEquipmentSkill? prepare(AbyssInventory inventory,EquipmentInstance item,RelicSkillMaster master){
  if(item.slot!=EquipmentSlot.relic||item.rarity==EquipmentRarity.ex||inventory.equipmentSkillSeed==null||!identical(inventory.equipment[item.id],item))throw StateError('Invalid relic draw owner');
  final history=inventory.equipmentSkillHistories[item.id];
  if(history==null)throw StateError('Relic history missing');
  _requireV1Rules();
  validateHistory(inventory,item,master);
  final milestone=EquipmentSkillPolicy.nextGrant(item.rarity,item.enhancement,item.enhancement+1);
  return milestone==null?null:_draw(inventory.equipmentSkillSeed!,item,master,milestone);
 }
 static StoredEquipmentSkill _draw(int seed,EquipmentInstance item,RelicSkillMaster master,int milestone){
  final serial=int.parse(item.id.substring(3));
  const purposes=['rarity','candidate','levelBand','levelWithinBand'];
  var index=0;
  int nextInt(int bound){
   const range=0x100000000;
   if(bound<=0||bound>range||index>=purposes.length)throw StateError('Invalid relic draw bound');
   final purpose=purposes[index++],limit=range-range%bound;
   for(var attempt=0;;attempt++){
    final bytes=sha256.convert(utf8.encode('relic-skill-draw:v1:$seed:$serial:$milestone:$purpose:$attempt')).bytes;
    final value=((bytes[0]*256+bytes[1])*256+bytes[2])*256+bytes[3];
    if(value<limit)return value%bound;
   }
  }
  final result=master.draw(item,nextInt);
  return StoredEquipmentSkill(milestone:milestone,skillId:result.skill.id,level:result.level,ruleVersion:RelicSkillMaster.version);
 }
 static void validateHistory(AbyssInventory inventory,EquipmentInstance item,RelicSkillMaster master){
  final history=inventory.equipmentSkillHistories[item.id];
  if(history==null||history.grants.isEmpty)return;
  final seed=inventory.equipmentSkillSeed;
  if(item.slot!=EquipmentSlot.relic||item.rarity==EquipmentRarity.ex||seed==null||history.relicFingerprint!=fingerprint(master))throw const FormatException('Relic master mismatch');
  for(final grant in history.grants){
   final expected=_draw(seed,item,master,grant.milestone);
   if(expected.skillId!=grant.skillId||expected.level!=grant.level||expected.ruleVersion!=grant.ruleVersion)throw const FormatException('Relic deterministic grant mismatch');
  }
 }
 static void validateInventory(AbyssInventory inventory,RelicSkillMaster master){
  for(final entry in inventory.equipmentSkillHistories.entries){
   if(entry.value.relicFingerprint!=null)validateHistory(inventory,inventory.equipment[entry.key]!,master);
  }
 }
 static RelicEffectSnapshot? equipped(AbyssInventory inventory,RelicSkillMaster master){
  validateInventory(inventory,master);
  final id=inventory.equipped[EquipmentSlot.relic],history=inventory.equipmentSkillHistories[id];
  if(history?.relicFingerprint==null)return null;
  return RelicEffectSnapshot.resolve(master,history!.grants.map((g)=>RelicSkillContribution(skillId:g.skillId,level:g.level)));
 }
}
