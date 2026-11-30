import 'abyss_dismantle.dart';
import 'abyss_enhancement.dart';
import 'abyss_inventory.dart';
import 'abyss_master.dart';
import 'abyss_shop.dart';
import 'abyss_summon.dart';
import 'world_engine.dart';

/// Q124–129, Q130: approved prologue economy, explicit trial only.
/// No production loader or release flag is changed.
class AbyssApprovedEconomy {
 AbyssApprovedEconomy._(this.master,this.enhancement,this.dismantle,this.shop);
 static const contentVersion=1;
 static const productionEnabled=false;
 static const primary=['item:iron','item:alloy','item:ancient_stone','item:spirit_crystal'];
 static const secondary=['item:leather','item:fang','item:sea_crystal','item:underworld_iron'];
 static const gold=[2,4,8,16],crystals=[1,2,4,8],equipmentPrice=[8,16,32,64];
 final AbyssMaster master;
 final EnhancementPolicy enhancement;
 final DismantlePolicy dismantle;
 final ShopCatalog shop;
 factory AbyssApprovedEconomy.trial(AbyssMaster master){
  if(!master.enabled)throw ArgumentError('Explicit enabled trial catalog required');
  final offers=<ShopOffer>[];
  for(var i=0;i<4;i++){
   final rank=EquipmentRarity.values[i];
   for(final id in [primary[i],secondary[i]]){
    final supply=master.supply(id);
    if(supply==null||supply.rarity!=rank||supply.category!='material')throw const FormatException('Approved material mismatch');
   }
   offers.add(ShopOffer(id:'shop:material_${rank.name}',materialId:primary[i],currency:ShopCurrency.gold,price:gold[i],quantity:1,requiredRarity:rank));
   offers.add(ShopOffer.materialExchange(id:'shop:exchange_${rank.name}',materialId:primary[i],costId:secondary[i],requiredRarity:rank));
   for(final pool in [SummonPool.equipment,SummonPool.relic]){
    final entries=master.summon.entries(pool,rank);
    if(entries.length!=(pool==SummonPool.equipment?10:1))throw const FormatException('Approved equipment lineup required');
    for(final entry in entries){
     final item=master.equipment.find(entry.masterId);
     if(item==null||item.rarity!=rank)throw const FormatException('Approved equipment mismatch');
     offers.add(ShopOffer.equipment(id:'shop:${entry.masterId.substring(10)}',equipmentId:entry.masterId,price:equipmentPrice[i],requiredRarity:rank));
    }
   }
  }
  final enhancement=EnhancementPolicy([
   for(var i=0;i<4;i++)EnhancementRecipe(rarity:EquipmentRarity.values[i],materialId:primary[i],quantity:1,gold:gold[i]),
  ],schedules:{for(final rank in EquipmentRarity.values.take(4))rank:EnhancementMaterialSchedule(List.generate(20,(i)=>i+1))});
  final dismantle=DismantlePolicy([
   for(var i=0;i<4;i++)DismantleRecipe(rarity:EquipmentRarity.values[i],materialId:primary[i],quantity:1,magicCrystals:crystals[i]),
  ]);
  return AbyssApprovedEconomy._(master,enhancement,dismantle,ShopCatalog(offers));
 }
 /// Snapshot reward rate, exact approved encounter IDs only.
 Map<String,int> materialReward(WorldBattle battle){
  final e=battle.encounter;
  if(e.main||e.stage<1||e.stage>3)return const {};
  final stage=e.stage.toString().padLeft(2,'0');
  final amount=switch(e.id){'p${stage}_hunt'||'p${stage}_explore'=>1,'p${stage}_elite'=>2,_=>0};
  if(amount==0)return const {};
  return {primary[e.stage-1]:WorldEngine.equipmentRewardAmount(amount,battle.equipmentEffects?.reward??0)};
 }
 void rewardVictory(AbyssInventory inventory,WorldBattle battle){
  if(battle.enemyHp!=0)throw StateError('Material reward requires victory');
  final rewards=materialReward(battle);
  for(final e in rewards.entries){
   if((inventory.stacks[e.key]??0)>WorldEngine.maxRewardResource-e.value)throw StateError('Material reward overflow');
  }
  for(final e in rewards.entries){inventory.addStack(e.key,e.value);}
 }
}
