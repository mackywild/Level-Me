import 'abyss_dismantle.dart';
import 'abyss_equipment.dart';
import 'abyss_ex_equipment_transaction.dart';
import 'abyss_approved_skill_catalog.dart';
import 'abyss_relic_skill_master.dart';
import 'abyss_relic_enhancement_draw.dart';
import 'abyss_equipment_enhancement_draw.dart';
import 'abyss_equipment_skill_master.dart';
import 'abyss_enhancement.dart';
import 'abyss_inventory.dart';
import 'abyss_master.dart';
import 'abyss_shop.dart';
import 'abyss_summon.dart';
import 'world_engine.dart';
import 'world_catalog.dart';

/// Q124–129, Q130: approved prologue economy, explicit trial only.
/// No production loader or release flag is changed.
class AbyssApprovedEconomy {
 AbyssApprovedEconomy._(this.master,this.enhancement,this.dismantle,this.shop);
 static const contentVersion=1;
 static const productionEnabled=false;
 // DEC-044 canonical ordered content; deliberate changes require a new revision.
 static const _approvedPrologue=r'''[2,[["equipment:cloth_cap","布の頭巾","head","n",0,0,1],["equipment:leather_vest","革の胴衣","body","n",0,0,2],["equipment:cloth_wrap","布の手甲","arms","n",1,0,0],["equipment:leather_boots","革の靴","legs","n",0,0,1],["equipment:iron_ring","鉄の指輪","ring","n",0,1,0],["equipment:simple_pendant","素朴な首飾り","necklace","n",0,1,0],["equipment:iron_helm","鉄の兜","head","r",0,0,3],["equipment:reinforced_vest","補強革の胴衣","body","r",0,0,4],["equipment:iron_bracer","鉄の腕甲","arms","r",3,0,1],["equipment:reinforced_boots","補強革の靴","legs","r",0,0,3],["equipment:crystal_ring","晶石の指輪","ring","r",0,3,0],["equipment:iron_pendant","鉄の首飾り","necklace","r",1,2,0],["equipment:beast_bracer","獣牙の腕甲","arms","sr",5,0,2],["equipment:ancient_ring","古代石の指輪","ring","sr",0,5,1],["equipment:alloy_vest","合金の胴衣","body","sr",0,0,6],["equipment:beast_boots","獣革の靴","legs","sr",1,0,4],["equipment:ancient_helm","太古の兜","head","ssr",0,2,7],["equipment:ancient_pendant","太古の首飾り","necklace","ssr",2,8,0],["equipment:underworld_vest","冥府鉄の胴衣","body","ssr",0,0,10],["equipment:beast_king_bracer","獣王の腕甲","arms","ssr",8,0,3],["equipment:fragment","魔石の欠片","relic","n",0,1,0],["equipment:iron_charm","鉄の護符","relic","r",1,1,1],["equipment:ancient_charm","古代の護符","relic","sr",2,3,2],["equipment:spirit_charm","霊晶の護符","relic","ssr",3,5,3],["equipment:rusted_sword","錆びた剣","hands","n",2,0,1],["equipment:ironwood_greatsword","木鉄の大剣","hands","n",3,0,0],["equipment:bone_dagger","骨の短剣","hands","n",1,2,0],["equipment:wooden_staff","木の魔杖","hands","n",0,3,0],["equipment:iron_sword","鉄の剣","hands","r",5,0,2],["equipment:iron_greatsword","鉄の大剣","hands","r",7,0,0],["equipment:fang_dagger","獣牙の短剣","hands","r",3,4,0],["equipment:crystal_staff","晶石の魔杖","hands","r",0,7,0],["equipment:alloy_sword","合金の剣","hands","sr",8,0,3],["equipment:beast_greatsword","獣断の大剣","hands","sr",11,0,0],["equipment:ancient_dagger","古代の短剣","hands","sr",5,7,0],["equipment:ancient_staff","古代石の魔杖","hands","sr",0,11,0],["equipment:underworld_sword","冥府鉄の剣","hands","ssr",12,0,4],["equipment:beast_king_greatsword","獣王の大剣","hands","ssr",16,0,0],["equipment:spirit_dagger","霊晶の短剣","hands","ssr",8,10,0],["equipment:spirit_staff","霊晶の魔杖","hands","ssr",0,16,0],["equipment:alloy_helm","合金の兜","head","sr",0,0,5],["equipment:ancient_charm_pendant","古代石の首飾り","necklace","sr",1,4,0],["equipment:spirit_ring","霊晶の指輪","ring","ssr",0,7,2],["equipment:beast_king_boots","獣王の靴","legs","ssr",2,0,6]],[["item:iron","鉄","n","material"],["item:leather","革","n","material"],["item:alloy","合金","r","material"],["item:fang","牙","r","material"],["item:ancient_stone","古代魔石","sr","material"],["item:sea_crystal","海晶","sr","material"],["item:spirit_crystal","霊晶","ssr","material"],["item:underworld_iron","冥府鉄","ssr","material"]],[["equipment","equipment:cloth_cap"],["equipment","equipment:leather_vest"],["equipment","equipment:cloth_wrap"],["equipment","equipment:leather_boots"],["equipment","equipment:iron_ring"],["equipment","equipment:simple_pendant"],["equipment","equipment:iron_helm"],["equipment","equipment:reinforced_vest"],["equipment","equipment:iron_bracer"],["equipment","equipment:reinforced_boots"],["equipment","equipment:crystal_ring"],["equipment","equipment:iron_pendant"],["equipment","equipment:beast_bracer"],["equipment","equipment:ancient_ring"],["equipment","equipment:alloy_vest"],["equipment","equipment:beast_boots"],["equipment","equipment:ancient_helm"],["equipment","equipment:ancient_pendant"],["equipment","equipment:underworld_vest"],["equipment","equipment:beast_king_bracer"],["relic","equipment:fragment"],["relic","equipment:iron_charm"],["relic","equipment:ancient_charm"],["relic","equipment:spirit_charm"],["supplies","item:iron"],["supplies","item:leather"],["supplies","item:alloy"],["supplies","item:fang"],["supplies","item:ancient_stone"],["supplies","item:sea_crystal"],["supplies","item:spirit_crystal"],["supplies","item:underworld_iron"],["equipment","equipment:rusted_sword"],["equipment","equipment:ironwood_greatsword"],["equipment","equipment:bone_dagger"],["equipment","equipment:wooden_staff"],["equipment","equipment:iron_sword"],["equipment","equipment:iron_greatsword"],["equipment","equipment:fang_dagger"],["equipment","equipment:crystal_staff"],["equipment","equipment:alloy_sword"],["equipment","equipment:beast_greatsword"],["equipment","equipment:ancient_dagger"],["equipment","equipment:ancient_staff"],["equipment","equipment:underworld_sword"],["equipment","equipment:beast_king_greatsword"],["equipment","equipment:spirit_dagger"],["equipment","equipment:spirit_staff"],["equipment","equipment:alloy_helm"],["equipment","equipment:ancient_charm_pendant"],["equipment","equipment:spirit_ring"],["equipment","equipment:beast_king_boots"]]]''';
 static const primary=['item:iron','item:alloy','item:ancient_stone','item:spirit_crystal'];
 static const secondary=['item:leather','item:fang','item:sea_crystal','item:underworld_iron'];
 static const gold=[2,4,8,16],crystals=[1,2,4,8],equipmentPrice=[8,16,32,64];
 final AbyssMaster master;
 final EnhancementPolicy enhancement;
 final DismantlePolicy dismantle;
 final ShopCatalog shop;
 factory AbyssApprovedEconomy.trial(AbyssMaster master){
  if(!master.enabled)throw ArgumentError('Explicit enabled trial catalog required');
  if(master.prologueContent!=_approvedPrologue)throw const FormatException('Approved prologue content mismatch');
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
 /// No automatic migration of old paid histories with unknown recipe provenance.
 void validateTrialCatalogs(EquipmentCatalog catalog,EquipmentSkillMaster skills,RelicSkillMaster relic,{ExEquipmentTransactionPolicy? ex}){
  final expected=AbyssApprovedSkillCatalog.ordinary().entries;
  final actual=skills.entries;
  if(actual.length!=expected.length)throw const FormatException('Approved ordinary skill mismatch');
  for(var i=0;i<expected.length;i++){
   final a=actual[i],b=expected[i];
   if(a.id!=b.id||a.effect!=b.effect||a.pool!=b.pool||a.rarity!=b.rarity||a.perLevel!=b.perLevel)throw const FormatException('Approved ordinary skill mismatch');
  }
  if(RelicEnhancementDraw.fingerprint(relic)!=RelicEnhancementDraw.fingerprint(AbyssApprovedSkillCatalog.relic()))throw const FormatException('Approved relic skill mismatch');
  for(final original in master.equipment.definitions){
   final item=catalog.find(original.id);
   if(item==null||item.name!=original.name||item.slot!=original.slot||item.rarity!=original.rarity||item.physical!=original.physical||item.magic!=original.magic||item.defense!=original.defense)throw const FormatException('Approved equipment definition mismatch');
  }
  for(final item in catalog.definitions){
   if(master.equipment.find(item.id)!=null)continue;
   if(item.rarity!=EquipmentRarity.ex||ex==null||ex.master.layouts[item.id]?.slot!=item.slot||ex.recipe(item.id)==null)throw const FormatException('Unregistered economy equipment');
  }
 }
 void validateInventory(AbyssInventory inventory,EquipmentSkillMaster skills,{ExEquipmentTransactionPolicy? ex}){

  for(final item in inventory.equipment.values){
   if(item.rarity==EquipmentRarity.ex){
    if(ex==null)throw const FormatException('EX economy policy missing');
    // EX histories and both material schedules are verified by the EX policy.
    continue;
   }
   final definition=master.equipment.find(item.masterId);
   if(definition==null||definition.rarity!=item.rarity||definition.slot!=item.slot)throw const FormatException('Approved economy equipment mismatch');
   final costs=inventory.enhancementCostsFor(item.id);
   if(costs.length!=item.enhancement)throw const FormatException('Approved economy cost history missing');
   for(var i=0;i<costs.length;i++){
    final recipe=enhancement.recipeFor(item.rarity,i)!;
    if(costs[i].length!=1||costs[i][recipe.materialId]!=recipe.quantity)throw const FormatException('Approved economy cost history mismatch');
   }
   if(item.slot!=EquipmentSlot.relic)EquipmentEnhancementDraw.validateNormalHistory(inventory,item,skills);
  }
 }
 /// Snapshot reward rate, exact approved encounter IDs only.
 Map<String,int> materialReward(WorldBattle battle){
  return materialRewardFor(battle.encounter,battle.equipmentEffects?.reward??0);
 }
 Map<String,int> materialRewardFor(WorldEncounter e,int bonus){
  if(e.main||e.stage<1||e.stage>3)return const {};
  final stage=e.stage.toString().padLeft(2,'0');
  final amount=e.id=='p${stage}_elite'?2:e.id=='p${stage}_hunt'||e.id=='p${stage}_explore'?1:0;
  if(amount==0)return const {};
  return {primary[e.stage-1]:WorldEngine.equipmentRewardAmount(amount,bonus)};
 }
 String? rewardUnavailable(AbyssInventory inventory,WorldEncounter encounter,int bonus){
  for(final e in materialRewardFor(encounter,bonus).entries){
   if((inventory.stacks[e.key]??0)>WorldEngine.maxRewardResource-e.value)return '素材報酬が所持上限を超えます';
  }
  return null;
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
