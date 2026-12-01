import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/controllers/app_controller.dart';
import 'package:level_me/models/app_state.dart';
import 'package:level_me/services/local_store.dart';
import 'package:level_me/world/abyss_approved_economy.dart';
import 'package:level_me/world/abyss_approved_skill_catalog.dart';
import 'package:level_me/world/abyss_equipment.dart';
import 'package:level_me/world/abyss_inventory.dart';
import 'package:level_me/world/abyss_master.dart';
import 'package:level_me/world/abyss_relic_trigger_runtime.dart';
import 'package:level_me/world/world_catalog.dart';
import 'package:level_me/world/world_engine.dart';

class _FailStore extends LocalStore{
 _FailStore(Directory directory):super(directory:directory);
 bool fail=false;
 @override Future<void> save(AppStateData state)async{
  if(fail)throw StateError('Injected pre-write failure');
  await super.save(state);
 }
}
class _Seed implements Random{
 @override int nextInt(int max)=>5%max;
 @override double nextDouble()=>0.5;
 @override bool nextBool()=>false;
}
void main(){
 const start=1700000000000;
 final raw=jsonDecode(File(AbyssMaster.assetPath).readAsStringSync()) as Map<String,dynamic>;
 final master=AbyssMaster.fromJson(jsonEncode({...raw,'enabled':true}));
 final economy=AbyssApprovedEconomy.trial(master);
 final ordinary=AbyssApprovedSkillCatalog.ordinary(),relic=AbyssApprovedSkillCatalog.relic();
 AppController make(LocalStore store,int Function() now)=>AppController(store,equipmentCatalog:master.equipment,summonCatalog:master.summon,equipmentSkillMaster:ordinary,relicSkillMaster:relic,trialEconomy:economy,enhancementScaling:const EnhancementScaling.approved(),equipmentSkillSeedRandom:_Seed(),clockMs:now);
 setUpAll(()=>WorldCatalog.loadJson(File(WorldCatalog.assetPath).readAsStringSync()));
 test('Q124–129: 4希少度全20段階/52商品/交換解放/還元/非増殖',(){
  expect(AbyssApprovedEconomy.productionEnabled,false);
  expect(()=>AbyssApprovedEconomy.trial(AbyssMaster.fromJson(jsonEncode(raw))),throwsArgumentError);
  expect(economy.shop.offers.length,52);
  for(var i=0;i<4;i++){
   final rank=EquipmentRarity.values[i],id=AbyssApprovedEconomy.primary[i];
   final w=WorldState(gold:10000,magicCrystals:100),inv=AbyssInventory();
   if(i==2)w.cleared.add('p01_main');
   if(i==3)w.cleared.add('p12_main');
   final offer=economy.shop.offers.firstWhere((o)=>o.isEquipment&&o.requiredRarity==rank);
   economy.shop.purchase(world:w,inventory:inv,offerId:offer.id,expectedSequence:0,equipmentCatalog:master.equipment);
   final item=inv.equipment.values.single;
   expect(item.enhancement,0);
   inv.addStack(id,210);
   for(var level=0;level<20;level++){
    final recipe=economy.enhancement.recipeFor(rank,level)!;
    expect(recipe.quantity,level+1);expect(recipe.gold,2<<i);
    economy.enhancement.enhance(world:w,inventory:inv,catalog:master.equipment,id:item.id,expectedLevel:level);
   }
   expect(inv.stacks[id]??0,0);expect(w.gold,10000-20*(2<<i));
   final reward=economy.dismantle.dismantle(world:w,inventory:inv,catalog:master.equipment,id:item.id,expectedLevel:20);
   expect(reward.refundedMaterials,{id:21});expect(inv.stacks[id],22);
   expect(w.magicCrystals,100-(8<<i)+(1<<i));
   inv.addStack(AbyssApprovedEconomy.secondary[i],1);
   final before=w.gold;
   economy.shop.purchase(world:w,inventory:inv,offerId:'shop:exchange_${rank.name}',expectedSequence:1,equipmentCatalog:master.equipment);
   expect(inv.stacks[id],23);expect(w.gold,before);expect(inv.stacks[AbyssApprovedEconomy.secondary[i]]??0,0);
   economy.shop.purchase(world:w,inventory:inv,offerId:'shop:material_${rank.name}',expectedSequence:2,equipmentCatalog:master.equipment);
   expect(inv.stacks[id],24);expect(w.gold,before-(2<<i));
  }
  final locked=WorldState(gold:1000,magicCrystals:100),inv=AbyssInventory();
  for(final id in ['shop:material_sr','shop:exchange_sr','shop:spirit_staff']){
   expect(()=>economy.shop.purchase(world:locked,inventory:inv,offerId:id,expectedSequence:0,equipmentCatalog:master.equipment),throwsStateError);
  }
  expect(locked.shopSequence,0);expect(locked.gold,1000);expect(locked.magicCrystals,100);
 });
 test('RV-273: canonical装備値・素材名・召喚順の差替えを拒否',(){
  for(final change in <void Function(Map<String,dynamic>)>[
   (j)=>j['equipment'][0]['physical']=999,
   (j)=>j['supplies'][0]['name']='異なる素材',
   (j){final list=j['summon'] as List;final first=list.removeAt(0);list.insert(1,first);},
  ]){
   final copy=jsonDecode(jsonEncode(raw)) as Map<String,dynamic>;
   change(copy);copy['enabled']=true;
   expect(()=>AbyssApprovedEconomy.trial(AbyssMaster.fromJson(jsonEncode(copy))),throwsFormatException);
  }
 });
 test('RV-268: 全52商品の実ファイル取引、世代/再試行/排他支払',()async{
  final dir=await Directory.systemTemp.createTemp('all-shop-');addTearDown(()=>dir.delete(recursive:true));
  final store=_FailStore(dir),c=make(store,()=>start);addTearDown(c.dispose);await c.initialize();
  c.state.world.gold=10000;c.state.world.magicCrystals=10000;
  for(final id in AbyssApprovedEconomy.secondary){c.state.inventory.addStack(id,1);}
  await store.save(c.state);
  final file=File('${dir.path}/${LocalStore.fileName}');
  for(final offer in economy.shop.offers){
   final seq=c.state.world.shopSequence,gen=c.restoreGeneration;
   if(offer.requiredRarity!.index>EquipmentRarity.r.index){
    final before=await file.readAsString();
    await expectLater(c.purchaseWorldOffer(offer.id,seq,expectedGeneration:gen),throwsStateError);
    expect(await file.readAsString(),before);
   }
  }
  c.state.world.cleared.addAll(['p01_main','p12_main']);await store.save(c.state);
  for(final offer in economy.shop.offers){
   final seq=c.state.world.shopSequence,gen=c.restoreGeneration,before=await file.readAsString();
   final gold=c.state.world.gold,crystals=c.state.world.magicCrystals;
   await expectLater(c.purchaseWorldOffer(offer.id,seq),throwsStateError);
   await expectLater(c.purchaseWorldOffer(offer.id,seq,expectedGeneration:gen+1),throwsStateError);
   store.fail=true;
   await expectLater(c.purchaseWorldOffer(offer.id,seq,expectedGeneration:gen),throwsStateError);
   expect(await file.readAsString(),before);
   store.fail=false;
   await c.purchaseWorldOffer(offer.id,seq,expectedGeneration:gen);
   expect(c.state.world.shopSequence,seq+1);
   expect(c.state.world.gold,gold-(offer.isEquipment||offer.materialCostId!=null?0:offer.price));
   expect(c.state.world.magicCrystals,crystals-(offer.isEquipment?offer.price:0));
   await expectLater(c.purchaseWorldOffer(offer.id,seq,expectedGeneration:gen),throwsStateError);
  }
  expect(c.state.inventory.equipment.length,44);
  expect(c.state.inventory.equipment.values.every((e)=>e.enhancement==0),true);
  expect(c.state.world.shopSequence,52);
  for(final id in AbyssApprovedEconomy.primary){expect(c.state.inventory.stacks[id],2);}
  for(final id in AbyssApprovedEconomy.secondary){expect(c.state.inventory.stacks[id],isNull);}
  final restarted=make(LocalStore(directory:dir),()=>start);addTearDown(restarted.dispose);await restarted.initialize();
  expect(restarted.state.inventory.toJson(),c.state.inventory.toJson());
  expect(restarted.state.world.shopSequence,52);
 });
 test('RV-268/269: 実書込途中の障害・素材上限で開始拒否・復元後の旧世代拒否',()async{
  final dir=await Directory.systemTemp.createTemp('approved-write-fault-');addTearDown(()=>dir.delete(recursive:true));
  final store=LocalStore(directory:dir),c=make(store,()=>start);addTearDown(c.dispose);await c.initialize();
  c.state.world.gold=100;c.state.world.cleared.add('p01_main');
  c.state.inventory.addStack('item:iron',WorldEngine.maxRewardResource);
  await store.save(c.state);
  final primary=File('${dir.path}/${LocalStore.fileName}'),before=await primary.readAsString();
  expect(c.worldVictoryRewardUnavailable(WorldCatalog.byId('p01_hunt')),'素材報酬が所持上限を超えます');
  await expectLater(c.startWorldBattle('p01_hunt'),throwsStateError);
  expect(await primary.readAsString(),before);
  final sequence=c.state.world.shopSequence,generation=c.restoreGeneration;
  await expectLater(c.purchaseWorldOffer('shop:material_n',sequence,expectedGeneration:generation),throwsStateError);
  expect(await primary.readAsString(),before);
  // A directory at the primary staging path fails the actual file write
  // after the previous primary has been copied to the backup.
  final obstacle=Directory('${primary.path}.tmp');await obstacle.create();
  await expectLater(c.purchaseWorldOffer('shop:material_r',sequence,expectedGeneration:generation),throwsA(isA<FileSystemException>()));
  expect(await primary.readAsString(),before);
  expect(await File('${primary.path}.bak').readAsString(),before);
  expect(c.state.world.shopSequence,sequence);
  await obstacle.delete();
  await c.purchaseWorldOffer('shop:material_r',sequence,expectedGeneration:generation);
  expect(c.state.inventory.stacks['item:alloy'],1);
  await c.restoreBackup();
  expect(c.state.world.shopSequence,sequence);
  expect(c.state.inventory.stacks['item:alloy'],isNull);
  await expectLater(c.purchaseWorldOffer('shop:material_r',sequence,expectedGeneration:generation),throwsStateError);
  await c.purchaseWorldOffer('shop:material_r',sequence,expectedGeneration:c.restoreGeneration);
  expect(c.state.inventory.stacks['item:alloy'],1);
 });
 test('RV-269: 無消費紅爪で100連勝可能な高物攻境界・連続資源保持',(){
  final engine=WorldEngine(seedRandom:Random(112));
  const stats=WorldStats(hp:100,physical:120,magic:45,defense:10,physicalMax:27,magicMax:38,crit:0);
  final snapshot=RelicEffectSnapshot.resolve(relic,[RelicSkillContribution(skillId:'equipment_relic_skill:victory_life_reward',level:10)]);
  final world=WorldState(cleared:{'p01_main','p01_hunt'},hp:100,physical:0,magic:0,hpAt:start,energyAt:start);
  final inv=AbyssInventory();
  for(var i=0;i<100;i++){
   engine.start(world,stats,'p01_hunt',start,trialRelicEffects:snapshot);
   final battle=world.battle!;
   engine.act(world,WorldCommand.claw,battle.id,battle.turn,start);
   expect(world.battle,isNull);
   economy.rewardVictory(inv,battle);
  }
  expect(world.physical,0);expect(world.magic,0);expect(world.hp,100);
  expect(world.gold,1500);expect(inv.stacks['item:iron'],100);
  expect(world.lifespan%BigInt.from(3),BigInt.zero);
  expect(world.lifespan,greaterThan(BigInt.zero));
  expect(world.supplyTickets,0);
 });
 test('Q128: 全12戦の素材報酬と福運整数境界',(){
  final stats=WorldStats.fromRanks(level:1,fitness:1,intelligence:1,discipline:1,creativity:1);
  for(var stage=1;stage<=3;stage++){
   final prefix='p0$stage';
   for(final (suffix,base) in [('main',0),('hunt',1),('explore',1),('elite',2)]){
    for(final bonus in [0,4999,5000,9999,10000]){
     final id='${prefix}_$suffix',encounter=WorldCatalog.byId(id);
     final b=WorldBattle(id:1,encounterId:id,stats:stats,enemyHp:0,encounterSnapshot:encounter,equipmentEffects:BattleEquipmentEffects(reward:bonus));
     final expected=base*(10000+bonus)~/10000;
     final inv=AbyssInventory();
     economy.rewardVictory(inv,b);
     expect(inv.stacks,expected==0?{}:{AbyssApprovedEconomy.primary[stage-1]:expected});
    }
   }
  }
 });
 test('Q130: 共有30分・実回復時だけ消費・撤退/復元/時計逆行・境界',()async{
  var now=start;
  final dir=await Directory.systemTemp.createTemp('approved-economy-');addTearDown(()=>dir.delete(recursive:true));
  final store=_FailStore(dir),c=make(store,()=>now);addTearDown(c.dispose);await c.initialize();
  expect(c.state.world.approvedEconomyVersion,1);
  expect(c.state.world.toJson()['version'],2);
  c.state.world.magicCrystals=32;c.state.world.gold=100;
  c.state.inventory.addStack('item:alloy',30);
  await store.save(c.state);
  await c.purchaseWorldOffer('shop:iron_charm',0,expectedGeneration:c.restoreGeneration);
  final item=c.state.inventory.equipment.values.single;
  for(var level=0;level<5;level++){await c.enhanceWorldItem(item.id,level,expectedGeneration:c.restoreGeneration);}
  expect(c.state.inventory.equipmentSkillHistories[item.id]!.grants.single.skillId,'equipment_relic_skill:battle_start_heal');
  await c.equipWorldItem(item.id,expectedGeneration:c.restoreGeneration);
  await c.startWorldBattle('p01_main'); // full HP does not consume the timer.
  expect(c.state.world.lastRelicHealAt,isNull);
  var b=c.state.world.battle!;
  await c.worldCommand(WorldCommand.retreat,b.id,b.turn,expectedGeneration:c.restoreGeneration);
  c.state.world.hp=20;c.state.world.hpAt=now;await store.save(c.state);
  final file=File('${dir.path}/${LocalStore.fileName}'),before=await file.readAsString();
  store.fail=true;
  await expectLater(c.startWorldBattle('p01_main'),throwsStateError);
  expect(await file.readAsString(),before);expect(c.state.world.lastRelicHealAt,isNull);
  store.fail=false;
  await c.startWorldBattle('p01_main');
  final hp=c.state.world.hp;
  expect(hp,greaterThan(20));expect(c.state.world.lastRelicHealAt,start);
  b=c.state.world.battle!;await c.worldCommand(WorldCommand.retreat,b.id,b.turn,expectedGeneration:c.restoreGeneration);
  final reopened=make(LocalStore(directory:dir),()=>now);addTearDown(reopened.dispose);await reopened.initialize();
  for(final at in [start,start-1,start+WorldEngine.hpInterval-1]){
   now=at;
   // Fix natural-recovery timestamp to isolate the relic cooldown.
   reopened.state.world.hp=20;reopened.state.world.hpAt=now;
   await reopened.startWorldBattle('p01_main');
   expect(reopened.state.world.hp,20);expect(reopened.state.world.lastRelicHealAt,start);
   b=reopened.state.world.battle!;await reopened.worldCommand(WorldCommand.retreat,b.id,b.turn,expectedGeneration:reopened.restoreGeneration);
  }
  now=start+WorldEngine.hpInterval;
  reopened.state.world.hp=20;reopened.state.world.hpAt=now;
  await reopened.startWorldBattle('p01_main');
  expect(reopened.state.world.hp,hp);expect(reopened.state.world.lastRelicHealAt,now);
  final saved=await file.readAsString();
  final disabled=AppController(LocalStore(directory:dir),equipmentCatalog:master.equipment,summonCatalog:master.summon,equipmentSkillMaster:ordinary,relicSkillMaster:relic,clockMs:()=>now);
  addTearDown(disabled.dispose);await expectLater(disabled.initialize(),throwsFormatException);
  expect(await file.readAsString(),saved);
 });
 test('Q131: 正式魂の収奪Lv10の固定乱数1000勝、基礎0/再戦・費用差引',(){
  final engine=WorldEngine(seedRandom:Random(112));
  final stats=WorldStats.fromRanks(level:1,fitness:1,intelligence:1,discipline:1,creativity:1);
  final snapshot=RelicEffectSnapshot.resolve(relic,[RelicSkillContribution(skillId:'equipment_relic_skill:victory_life_reward',level:10)]);
  var success=0;
  for(var i=0;i<1000;i++){
   final w=WorldState(cleared:{'p01_main','p01_hunt'},hp:stats.hp,physical:stats.physicalMax,magic:stats.magicMax,hpAt:start,energyAt:start);
   engine.start(w,stats,'p01_hunt',start,trialRelicEffects:snapshot);
   final b=w.battle!;
   engine.act(w,WorldCommand.claw,b.id,b.turn,start);
   expect(w.battle,isNull);
   expect(w.physical,stats.physicalMax-4);
   expect(w.lifespan,anyOf(BigInt.zero,BigInt.from(3)));
   if(w.lifespan==BigInt.from(3))success++;
   expect(w.gold,15);expect(w.supplyTickets,0);
  }
  // Wide fixed-seed statistical regression, not a guaranteed player outcome.
  expect(success,inInclusiveRange(60,140));
 });
 test('RV-271: 9個体の分解と8:1交換で反復装備供給は枯渇する',(){
  for(var i=0;i<4;i++){
   final rank=EquipmentRarity.values[i],unit=AbyssApprovedEconomy.crystals[i];
   final w=WorldState(cleared:{'p01_main','p12_main'}),inv=AbyssInventory();
   final offer=economy.shop.offers.firstWhere((o)=>o.isEquipment&&o.requiredRarity==rank);
   final def=master.equipment.find(offer.rewardId)!;
   for(var j=0;j<9;j++){inv.addEquipment(def.id,def.slot,def.rarity);}
   int potential()=>w.magicCrystals+inv.equipment.length*unit;
   expect(potential(),9*unit);
   for(final item in inv.equipment.values.toList()){
    economy.dismantle.dismantle(world:w,inventory:inv,catalog:master.equipment,id:item.id,expectedLevel:0);
   }
   expect(inv.equipment,isEmpty);expect(w.magicCrystals,9*unit);
   economy.shop.purchase(world:w,inventory:inv,offerId:offer.id,expectedSequence:0,equipmentCatalog:master.equipment);
   expect(potential(),2*unit);
   final item=inv.equipment.values.single;
   economy.dismantle.dismantle(world:w,inventory:inv,catalog:master.equipment,id:item.id,expectedLevel:0);
   expect(w.magicCrystals,2*unit);expect(inv.equipment,isEmpty);
   expect(()=>economy.shop.purchase(world:w,inventory:inv,offerId:offer.id,expectedSequence:1,equipmentCatalog:master.equipment),throwsStateError);
   expect(w.magicCrystals,2*unit);expect(w.shopSequence,1);expect(inv.equipment,isEmpty);
  }
 });
 test('RV-271: R9個体の実ファイル循環・交換失敗・再起動後の全装備交換枯渇',()async{
  final dir=await Directory.systemTemp.createTemp('approved-finite-circulation-');
  addTearDown(()=>dir.delete(recursive:true));
  final store=_FailStore(dir),c=make(store,()=>start);
  addTearDown(c.dispose);await c.initialize();
  c.state.world.gold=100;
  c.state.world.cleared.addAll(['p01_main','p12_main']);
  // Artificial starting stock; not a guarantee of nine R summons.
  final definition=master.equipment.find('equipment:iron_sword')!;
  expect(definition.rarity,EquipmentRarity.r);
  for(var i=0;i<9;i++){c.state.inventory.addEquipment(definition.id,definition.slot,definition.rarity);}
  await store.save(c.state);
  final primary=File('${dir.path}/${LocalStore.fileName}');
  for(final item in c.state.inventory.equipment.values.toList()){
   await c.dismantleWorldItem(item.id,0,expectedGeneration:c.restoreGeneration,expectedItem:item);
  }
  expect(c.state.inventory.equipment,isEmpty);
  expect(c.state.world.magicCrystals,18);expect(c.state.inventory.stacks,{'item:alloy':9});
  final before=await primary.readAsString(),stateBefore=jsonEncode(c.state.toJson());
  store.fail=true;
  await expectLater(c.purchaseWorldOffer('shop:iron_sword',0,expectedGeneration:c.restoreGeneration),throwsStateError);
  expect(await primary.readAsString(),before);expect(jsonEncode(c.state.toJson()),stateBefore);
  store.fail=false;
  await c.purchaseWorldOffer('shop:iron_sword',0,expectedGeneration:c.restoreGeneration);
  expect(c.state.world.magicCrystals,2);expect(c.state.world.shopSequence,1);
  final bought=c.state.inventory.equipment.values.single;
  await c.dismantleWorldItem(bought.id,0,expectedGeneration:c.restoreGeneration,expectedItem:bought);
  expect(c.state.inventory.equipment,isEmpty);expect(c.state.world.magicCrystals,4);
  expect(c.state.world.gold,100);expect(c.state.inventory.stacks,{'item:alloy':10});
  final reopened=make(LocalStore(directory:dir),()=>start);
  addTearDown(reopened.dispose);await reopened.initialize();
  expect(reopened.state.world.magicCrystals,4);expect(reopened.state.world.shopSequence,1);
  final saved=await primary.readAsString(),published=jsonEncode(reopened.state.toJson());
  final offers=economy.shop.offers.where((o)=>o.isEquipment).toList();
  expect(offers.length,44);
  for(final offer in offers){
   await expectLater(reopened.purchaseWorldOffer(offer.id,1,expectedGeneration:reopened.restoreGeneration),throwsStateError);
  }
  expect(await primary.readAsString(),saved);expect(jsonEncode(reopened.state.toJson()),published);
  expect(reopened.state.inventory.equipment,isEmpty);
  expect(reopened.state.inventory.stacks,{'item:alloy':10});
  expect(reopened.state.world.gold,100);expect(reopened.state.world.magicCrystals,4);
 });
 test('RV-271: 初期能力・自然回復のみ40分間隔の仮想24時間周回',(){
  final engine=WorldEngine(seedRandom:Random(112));
  final stats=WorldStats.fromRanks(level:1,fitness:1,intelligence:1,discipline:1,creativity:1);
  final snapshot=RelicEffectSnapshot.resolve(relic,[RelicSkillContribution(skillId:'equipment_relic_skill:victory_life_reward',level:10)]);
  final w=WorldState(cleared:{'p01_main','p01_hunt'},hp:stats.hp,physical:0,magic:0,hpAt:start,energyAt:start,approvedEconomyVersion:1);
  final inv=AbyssInventory();
  const cadence=4*WorldEngine.energyInterval;
  const wins=24*60*60*1000~/cadence;
  expect(wins,36);
  for(var i=1;i<=wins;i++){
   final now=start+i*cadence;
   engine.start(w,stats,'p01_hunt',now,trialRelicEffects:snapshot,limitRelicStartHeal:true);
   final b=w.battle!;
   expect(w.physical,4);
   engine.act(w,WorldCommand.claw,b.id,b.turn,now);
   expect(w.battle,isNull);expect(w.physical,0);
   economy.rewardVictory(inv,b);
  }
  expect(w.hp,stats.hp);expect(w.gold,540);expect(inv.stacks,{'item:iron':36});
  expect(w.summonTickets,0);expect(w.supplyTickets,0);expect(w.magicCrystals,0);
  expect(w.lifespan%BigInt.from(3),BigInt.zero);
  expect(w.lifespan>=BigInt.zero&&w.lifespan<=BigInt.from(108),isTrue);
 });
 test('RV-271: 現行30分制限は戦闘中経過も含む（自然回復とは別）',(){
  final engine=WorldEngine(seedRandom:Random(112));
  final stats=WorldStats.fromRanks(level:1,fitness:1,intelligence:1,discipline:1,creativity:1);
  final snapshot=RelicEffectSnapshot.resolve(relic,[RelicSkillContribution(skillId:'equipment_relic_skill:battle_start_heal',level:10)]);
  final w=WorldState(hp:20,hpAt:start,energyAt:start,approvedEconomyVersion:1);
  engine.start(w,stats,'p01_main',start,trialRelicEffects:snapshot,limitRelicStartHeal:true);
  final after=w.hp;
  expect(after,30);expect(w.lastRelicHealAt,start);
  final b=w.battle!,now=start+WorldEngine.hpInterval;
  expect(engine.refresh(w,stats,now),false);
  engine.act(w,WorldCommand.retreat,b.id,b.turn,now);
  expect(w.hp,after);
  engine.start(w,stats,'p01_main',now,trialRelicEffects:snapshot,limitRelicStartHeal:true);
  expect(w.hp,40);expect(w.lastRelicHealAt,now);
 });
 test('Q128: Controller勝利素材の保存前障害・再起動・重複要求拒否',()async{
  final dir=await Directory.systemTemp.createTemp('approved-reward-');addTearDown(()=>dir.delete(recursive:true));
  final store=_FailStore(dir),c=make(store,()=>start);addTearDown(c.dispose);await c.initialize();
  await c.startWorldBattle('p01_main');
  var b=c.state.world.battle!;await c.worldCommand(WorldCommand.claw,b.id,b.turn,expectedGeneration:c.restoreGeneration);
  expect(c.state.inventory.stacks,isEmpty);
  await c.startWorldBattle('p01_hunt');b=c.state.world.battle!;
  final file=File('${dir.path}/${LocalStore.fileName}'),before=await file.readAsString();
  store.fail=true;
  await expectLater(c.worldCommand(WorldCommand.claw,b.id,b.turn,expectedGeneration:c.restoreGeneration),throwsStateError);
  expect(await file.readAsString(),before);expect(c.state.inventory.stacks,isEmpty);
  store.fail=false;
  await c.worldCommand(WorldCommand.claw,b.id,b.turn,expectedGeneration:c.restoreGeneration);
  expect(c.state.inventory.stacks,{'item:iron':1});
  await expectLater(c.worldCommand(WorldCommand.claw,b.id,b.turn,expectedGeneration:c.restoreGeneration),throwsStateError);
  final restarted=make(LocalStore(directory:dir),()=>start);addTearDown(restarted.dispose);await restarted.initialize();
  expect(restarted.state.inventory.stacks,{'item:iron':1});
  expect(restarted.state.world.gold,55);
 });
}
