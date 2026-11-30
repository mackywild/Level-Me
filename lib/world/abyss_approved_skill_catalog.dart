import 'abyss_equipment_effects.dart';
import 'abyss_equipment_skill_master.dart';
import 'abyss_equipment_skill_pool.dart';
import 'abyss_relic_skill_master.dart';

/// DEC-043 / Q106–115. Approved content revision 1 is a definition-only
/// catalog. It is deliberately not loaded by the production controller.
/// Content revision is distinct from the existing v1 draw/save formats.
/// A future revision needs an explicit migration and release gate.
class AbyssApprovedSkillCatalog {
 const AbyssApprovedSkillCatalog._();
 static const contentVersion=1;
 static const productionEnabled=false;

 static const ordinaryNames=<String,String>{
  'equipment_skill:physical_power':'剛力',
  'equipment_skill:magic_power':'魔導',
  'equipment_skill:critical':'急所看破',
  'equipment_skill:penetration':'破甲',
  'equipment_skill:extra_attack':'連撃',
  'equipment_skill:defense':'鉄壁',
  'equipment_skill:hp':'生命力',
  'equipment_skill:evasion':'身かわし',
  'equipment_skill:resistance':'抗魔',
  'equipment_skill:damage_reduction':'堅守',
  'equipment_skill:natural_recovery':'活力',
  'equipment_skill:energy_discount':'節制',
  'equipment_skill:cooldown':'迅速',
  'equipment_skill:reward':'福運',
 };
 static const ordinaryEntries=<EquipmentSkillMasterEntry>[
  EquipmentSkillMasterEntry(id:'equipment_skill:physical_power',rarity:EquipmentSkillRarity.common,pool:EquipmentSkillPool.attack,effect:EquipmentEffect.physicalPercent,perLevel:200),
  EquipmentSkillMasterEntry(id:'equipment_skill:magic_power',rarity:EquipmentSkillRarity.common,pool:EquipmentSkillPool.attack,effect:EquipmentEffect.magicPercent,perLevel:200),
  EquipmentSkillMasterEntry(id:'equipment_skill:critical',rarity:EquipmentSkillRarity.rare,pool:EquipmentSkillPool.attack,effect:EquipmentEffect.criticalChance,perLevel:100),
  EquipmentSkillMasterEntry(id:'equipment_skill:penetration',rarity:EquipmentSkillRarity.rare,pool:EquipmentSkillPool.attack,effect:EquipmentEffect.penetration,perLevel:100),
  EquipmentSkillMasterEntry(id:'equipment_skill:extra_attack',rarity:EquipmentSkillRarity.ultraRare,pool:EquipmentSkillPool.attack,effect:EquipmentEffect.extraAttackChance,perLevel:200),
  EquipmentSkillMasterEntry(id:'equipment_skill:defense',rarity:EquipmentSkillRarity.common,pool:EquipmentSkillPool.defense,effect:EquipmentEffect.defensePercent,perLevel:200),
  EquipmentSkillMasterEntry(id:'equipment_skill:hp',rarity:EquipmentSkillRarity.common,pool:EquipmentSkillPool.defense,effect:EquipmentEffect.hpPercent,perLevel:200),
  EquipmentSkillMasterEntry(id:'equipment_skill:evasion',rarity:EquipmentSkillRarity.rare,pool:EquipmentSkillPool.defense,effect:EquipmentEffect.evasionChance,perLevel:50),
  EquipmentSkillMasterEntry(id:'equipment_skill:resistance',rarity:EquipmentSkillRarity.rare,pool:EquipmentSkillPool.defense,effect:EquipmentEffect.resistance,perLevel:100),
  EquipmentSkillMasterEntry(id:'equipment_skill:damage_reduction',rarity:EquipmentSkillRarity.ultraRare,pool:EquipmentSkillPool.defense,effect:EquipmentEffect.damageReduction,perLevel:100),
  EquipmentSkillMasterEntry(id:'equipment_skill:natural_recovery',rarity:EquipmentSkillRarity.common,pool:EquipmentSkillPool.special,effect:EquipmentEffect.naturalRecovery,perLevel:1000),
  EquipmentSkillMasterEntry(id:'equipment_skill:energy_discount',rarity:EquipmentSkillRarity.rare,pool:EquipmentSkillPool.special,effect:EquipmentEffect.energyDiscount,perLevel:100),
  EquipmentSkillMasterEntry(id:'equipment_skill:cooldown',rarity:EquipmentSkillRarity.rare,pool:EquipmentSkillPool.special,effect:EquipmentEffect.cooldownReduction,perLevel:100),
  EquipmentSkillMasterEntry(id:'equipment_skill:reward',rarity:EquipmentSkillRarity.ultraRare,pool:EquipmentSkillPool.special,effect:EquipmentEffect.rewardPercent,perLevel:200),
 ];
 static EquipmentSkillMaster ordinary()=>EquipmentSkillMaster(ordinaryEntries);

 static List<int> _linear(int perLevel)=>List.generate(10,(i)=>perLevel*(i+1));
 static List<int> _flat(int value)=>List.filled(10,value);
 static RelicSkillDefinition _relic(String id,String name,EquipmentSkillRarity rarity,RelicEffect effect,List<int> chance,List<int> magnitude)=>
  RelicSkillDefinition(id:'equipment_relic_skill:$id',name:name,rarity:rarity,effect:effect,chanceBpsByLevel:chance,magnitudeByLevel:magnitude);
 static RelicSkillMaster relic()=>RelicSkillMaster(rules:[
  RelicEffectRule(effect:RelicEffect.battleStartHeal,stacking:RelicStacking.additive,chanceCapBps:10000,magnitudeCap:3000,maxUses:1),
  RelicEffectRule(effect:RelicEffect.turnEndMagicRecovery,stacking:RelicStacking.additive,chanceCapBps:4000,magnitudeCap:4,maxUses:2),
  RelicEffectRule(effect:RelicEffect.lowHpAttack,stacking:RelicStacking.additive,chanceCapBps:10000,magnitudeCap:9000,hpThresholdBps:3000),
  RelicEffectRule(effect:RelicEffect.statusCleanse,stacking:RelicStacking.additive,chanceCapBps:6000,magnitudeCap:0,maxUses:2),
  RelicEffectRule(effect:RelicEffect.lethalSurvival,stacking:RelicStacking.highestOnly,chanceCapBps:5000,magnitudeCap:0,maxUses:1),
  RelicEffectRule(effect:RelicEffect.victoryLifeReward,stacking:RelicStacking.highestOnly,chanceCapBps:1000,magnitudeCap:3,maxUses:1),
 ],skills:[
  _relic('battle_start_heal','生命の残響',EquipmentSkillRarity.common,RelicEffect.battleStartHeal,_flat(10000),_linear(100)),
  _relic('turn_end_magic_recovery','魔力循環',EquipmentSkillRarity.common,RelicEffect.turnEndMagicRecovery,_linear(200),_flat(2)),
  _relic('low_hp_attack','窮地覚醒',EquipmentSkillRarity.rare,RelicEffect.lowHpAttack,_flat(10000),_linear(300)),
  _relic('status_cleanse','浄化の刻印',EquipmentSkillRarity.rare,RelicEffect.statusCleanse,_linear(300),_flat(0)),
  _relic('lethal_survival','不滅の魂',EquipmentSkillRarity.ultraRare,RelicEffect.lethalSurvival,_linear(500),_flat(0)),
  _relic('victory_life_reward','魂の収奪',EquipmentSkillRarity.ultraRare,RelicEffect.victoryLifeReward,_linear(100),_flat(3)),
 ]);
}
