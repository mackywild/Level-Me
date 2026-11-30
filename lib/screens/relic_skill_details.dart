import 'package:flutter/material.dart';
import '../controllers/app_controller.dart';
import '../world/abyss_inventory.dart';
import '../world/abyss_equipment_skill_policy.dart';
import '../world/abyss_equipment_skill_pool.dart';
import '../world/abyss_relic_skill_master.dart';
import '../world/abyss_relic_trigger_runtime.dart';
import '../world/abyss_relic_enhancement_draw.dart';
import '../world/world_engine.dart';

String relicPercent(int bps)=>bps%100==0?'${bps~/100}%':'${bps~/100}.${(bps%100).toString().padLeft(2,'0')}%';
String relicEffectName(RelicEffect effect)=>switch(effect){
 RelicEffect.battleStartHeal=>'生命の残響',
 RelicEffect.turnEndMagicRecovery=>'魔力循環',
 RelicEffect.lowHpAttack=>'窮地覚醒',
 RelicEffect.statusCleanse=>'浄化の刻印',
 RelicEffect.lethalSurvival=>'不滅の魂',
 RelicEffect.victoryLifeReward=>'魂の収奪',
};
String _rarity(EquipmentSkillRarity rarity)=>switch(rarity){
 EquipmentSkillRarity.common=>'一般',EquipmentSkillRarity.rare=>'希少',EquipmentSkillRarity.ultraRare=>'超希少',
};
String relicMagnitude(RelicEffect effect,int magnitude)=>switch(effect){
 RelicEffect.battleStartHeal=>'最大HPの${relicPercent(magnitude)}回復',
 RelicEffect.turnEndMagicRecovery=>'魔法エネルギー +$magnitude',
 RelicEffect.lowHpAttack=>'物攻・魔攻補正 +${relicPercent(magnitude)}',
 RelicEffect.statusCleanse=>'毒を解除',
 RelicEffect.lethalSurvival=>'HP1で生存',
 RelicEffect.victoryLifeReward=>'追加寿命 +$magnitude日',
};
String relicCondition(RelicEffect effect,int? threshold)=>switch(effect){
 RelicEffect.battleStartHeal=>'戦闘開始時・HP欠損あり',
 RelicEffect.turnEndMagicRecovery=>'生存ターン終了時・魔法欠損あり',
 RelicEffect.lowHpAttack=>'HP ${relicPercent(threshold!)}以下（生存中）',
 RelicEffect.statusCleanse=>'毒処理後に残存する毒',
 RelicEffect.lethalSurvival=>'敵の致死反撃・致死耐性薬がない場合',
 RelicEffect.victoryLifeReward=>'勝利確定時（再戦含む）',
};
String _limit(RelicEffect e,int? limit)=>e==RelicEffect.lowHpAttack?'条件中常時':limit==null?'回数無制限':'戦闘内成功 $limit 回まで';

/// View saved grants, never roll a new grant or mutate inventory/RNG.
class RelicSkillDetails extends StatelessWidget{
 const RelicSkillDetails({super.key,required this.controller,required this.item});
 final AppController controller;
 final EquipmentInstance item;
 @override Widget build(BuildContext context){
  final inv=controller.state.inventory,master=controller.relicSkillMaster,history=inv.equipmentSkillHistories[item.id];
  final milestones=EquipmentSkillPolicy.milestones(item.rarity),equipped=inv.equipped[EquipmentSlot.relic]==item.id;
  final grants={for(final g in history?.grants??const <StoredEquipmentSkill>[])g.milestone:g};
  RelicEffectSnapshot? snapshot;
  var verified=false;
  if(master!=null&&history!=null&&identical(inv.equipment[item.id],item)){
   try{
    RelicEnhancementDraw.validateHistory(inv,item,master);
    snapshot=RelicEffectSnapshot.resolve(master,history.grants.map((g)=>RelicSkillContribution(skillId:g.skillId,level:g.level)));
    verified=true;
   }catch(_){/* display no unverified power */}
  }
  return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   const Text('魔遺物専用スキル',style:TextStyle(fontWeight:FontWeight.bold)),
   if(milestones.isEmpty)const Text('スキル付与枠なし'),
   Text('確定済み ${grants.length} / ${milestones.length} 枠'),
   if(master==null||inv.equipmentSkillSeed==null)const Text('魔遺物スキル未有効化'),
   if(master!=null)const Text('試験マスター・正式性能未確定'),
   if(!equipped)const Text('未装着のため戦闘効果は適用されません'),
   if(history!=null&&history.startEnhancement>0)Text('履歴開始：+${history.startEnhancement}（過去枠の再抽選なし）'),
   for(final stage in milestones)
    Padding(padding:const EdgeInsets.symmetric(vertical:4),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     if(grants[stage] case final grant?)...[
      Text('+$stage 確定済み：Lv${grant.level}'),
      if(verified&&master!=null)...[
       Text('${master.require(grant.skillId).name} / ${_rarity(master.require(grant.skillId).rarity)}'),
       Text('個別確率 ${relicPercent(master.require(grant.skillId).valueAt(grant.level).chanceBps)} / ${relicMagnitude(master.require(grant.skillId).effect,master.require(grant.skillId).valueAt(grant.level).magnitude)}'),
      ]else...[
       Text(grant.skillId),const Text('性能定義・履歴未確認'),
      ],
     ]else if(stage<=item.enhancement)
      Text('+$stage ${history==null||stage<=history.startEnhancement?'旧枠・抽選対象外':'履歴不整合'}')
     else Text('+$stage 未解放'),
    ])),
   if(verified&&snapshot!=null&&snapshot.effects.isNotEmpty)...[
    const Divider(),
    Text(equipped?'装着時の集計効果':'装着した場合の集計効果',style:const TextStyle(fontWeight:FontWeight.bold)),
    for(final e in RelicEffect.values)
     if(snapshot.effects[e] case final effect?)...[
      Text(relicEffectName(e)),
      Text('実効確率 ${relicPercent(effect.chanceBps)} / ${relicMagnitude(e,effect.magnitude)}'),
      Text(relicCondition(e,effect.rule.hpThresholdBps)),
      Text('${effect.rule.stacking==RelicStacking.additive?'加算':'最高値'} / ${_limit(e,effect.rule.maxUses)}'),
      if(e==RelicEffect.lowHpAttack)const Text('通常装備補正との合計上限 +300%（戦闘時）'),
     ],
   ],
  ]);
 }
}

class RelicForgeSummary extends StatelessWidget{
 const RelicForgeSummary({super.key,required this.controller,required this.item});
 final AppController controller;
 final EquipmentInstance item;
 @override Widget build(BuildContext context){
  final stages=EquipmentSkillPolicy.milestones(item.rarity);
  final history=controller.state.inventory.equipmentSkillHistories[item.id];
  final next=stages.where((s)=>s>item.enhancement).firstOrNull;
  return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text('魔遺物枠：${history?.grants.length??0} / ${stages.length}'),
   if(next!=null)Text('次の付与段階：+$next') else const Text('今後の付与枠なし'),
   if(controller.relicSkillMaster?.hasCandidates!=true)const Text('魔遺物候補未承認・未接続'),
  ]);
 }
}

/// The immutable resolved battle snapshot, not a new aggregation of live gear.
class RelicBattlePanel extends StatelessWidget{
 const RelicBattlePanel({super.key,required this.world});
 final WorldState world;
 String _state(WorldBattle b,RelicResolvedEffect e){
  final used=b.relicUses[e.effect]??0;
  if(e.effect==RelicEffect.battleStartHeal)return '開始時判定終了（成功 $used 回）';
  if(e.rule.maxUses!=null&&used>=e.rule.maxUses!)return '使用回数上限';
  if(b.turnLimitReached)return 'ターン上限・撤退のみ';
  return switch(e.effect){
   RelicEffect.battleStartHeal=>'開始時判定終了',
   RelicEffect.turnEndMagicRecovery=>world.magic>=b.stats.magicMax?'現在は魔法満タン（終了時に再判定）':'ターン終了時に判定',
   RelicEffect.lowHpAttack=>world.hp>0&&BigInt.from(world.hp)*BigInt.from(10000)<=BigInt.from(b.stats.hp)*BigInt.from(e.rule.hpThresholdBps!)?'条件成立中':'HP条件未達',
   RelicEffect.statusCleanse=>b.statuses.containsKey(BattleStatus.poison)?'毒処理後に判定':'現在は毒なし',
   RelicEffect.lethalSurvival=>b.buffs.containsKey(BattleBuff.lethalProtection)?'致死耐性薬を優先':'致死反撃時に判定',
   RelicEffect.victoryLifeReward=>'勝利確定時に判定',
  };
 }
 @override Widget build(BuildContext context){
  final b=world.battle;
  if(b==null||b.relicEffects.isEmpty)return const SizedBox.shrink();
  return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   const Text('RELIC / 魔遺物自動効果',style:TextStyle(fontWeight:FontWeight.bold)),
   for(final kind in RelicEffect.values)
    if(b.relicEffects[kind] case final e?)...[
     const Divider(),
     Text(relicEffectName(kind)),
     Text('実効確率 ${relicPercent(e.chanceBps)} / ${relicMagnitude(kind,e.magnitude)}'),
     Text(relicCondition(kind,e.rule.hpThresholdBps)),
     Text(_state(b,e)),
     if(kind==RelicEffect.lowHpAttack)
      Text('現在の装備補正後攻撃値：物攻 ${b.attackStat(physical:true,hp:world.hp)} / 魔攻 ${b.attackStat(physical:false,hp:world.hp)}')
     else if(e.rule.maxUses!=null)
      Text(kind==RelicEffect.battleStartHeal?'残り判定 0 回':'残り成功回数 ${e.rule.maxUses!-(b.relicUses[kind]??0)} / ${e.rule.maxUses}')
     else Text('成功 ${b.relicUses[kind]??0} 回 / 回数無制限'),
    ],
  ])));
 }
}
