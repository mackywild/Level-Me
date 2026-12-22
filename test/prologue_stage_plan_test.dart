import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:level_me/models/app_state.dart';
import 'package:level_me/services/local_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/world/world_catalog.dart';
import 'package:level_me/world/world_engine.dart';
import 'package:level_me/world/abyss_summon_transaction.dart';
import 'package:level_me/world/abyss_inventory.dart';

void main(){
 final original=File(WorldCatalog.assetPath).readAsStringSync();
 final plan=jsonDecode(File('test/fixtures/prologue_stage_plan.json').readAsStringSync()) as Map<String,dynamic>;
 final stages=(plan['stages'] as List).cast<Map<String,dynamic>>();
 String trialJson(){
  final root=jsonDecode(original) as Map<String,dynamic>;
  final entries=(root['encounters'] as List).cast<Map<String,dynamic>>();
  // Deliberately synthetic stats; not a proposal to change G, life or enemy AI.
  for(final stage in stages.take(17)){
   final n=stage['stage'] as int,prefix=WorldCatalog.mainId(n).split('_').first;
   for(final (suffix,name) in [('main','boss'),('hunt','hunt'),('explore','explore'),('elite','elite')]){
    entries.add({'id':'${prefix}_$suffix','stage':n,'title':suffix=='main'?stage['title']:suffix,'enemy':stage[name],
     'hp':stage['hp'],'attack':1,'defense':0,'gold':0,'main':suffix=='main','lifeDays':0,'rank':'F'});
   }
  }
  return jsonEncode(root);
 }
 tearDown(()=>WorldCatalog.loadJson(original));
 test('LM-01/02: ST04–21 proposal, survivor finale excluded from ordinary victory master',(){
  expect(plan['approved'],false);
  expect(stages.map((s)=>s['stage']),List.generate(18,(i)=>i+4));
  expect(stages.last['completion'],'survived');
  expect(stages.last['hp'],isNull);
  expect(stages.take(17).every((s)=>s['completion']=='victory'),true);
  WorldCatalog.loadJson(original);
  expect(WorldCatalog.encounters.length,12);
  expect(()=>WorldCatalog.byId('p21_main'),throwsArgumentError);
 });
 test('ST04–20 trial identity and progression, old encounter IDs and snapshots preserved',(){
  WorldCatalog.loadJson(original);
  final initial=WorldCatalog.encounters.map((e)=>e.toBattleJson()).toList();
  WorldCatalog.loadJson(trialJson());
  expect(WorldCatalog.encounters.length,80);
  expect(WorldCatalog.encounters.take(12).map((e)=>e.toBattleJson()),initial);
  for(final e in initial){expect(WorldEncounter.fromBattleJson(e,e['id'] as String).toBattleJson(),e);}
  final engine=WorldEngine(),w=WorldState();
  for(var n=1;n<=20;n++){
   final id=WorldCatalog.mainId(n),main=WorldCatalog.byId(id),prefix=id.split('_').first;
   expect(engine.isUnlocked(w,main),true);
   for(final suffix in ['hunt','explore','elite']){
    expect(engine.isUnlocked(w,WorldCatalog.byId('${prefix}_$suffix')),false);
   }
   w.cleared.add(id);
   expect(engine.isUnlocked(w,main),false);
   for(final suffix in ['hunt','explore','elite']){
    expect(engine.isUnlocked(w,WorldCatalog.byId('${prefix}_$suffix')),true);
   }
   if(n==11)expect(SummonEngine.highestUnlockedFor(w),EquipmentRarity.sr);
   if(n>=12)expect(SummonEngine.highestUnlockedFor(w),EquipmentRarity.ssr);
  }
  expect(()=>WorldCatalog.byId('p21_main'),throwsArgumentError);
 });
 test('ST04–20 trial actual victories, durable resume, first clear and repeat boundaries',() async {
  WorldCatalog.loadJson(original);
  final dir=await Directory.systemTemp.createTemp('prologue-plan-');
  addTearDown(()=>dir.delete(recursive:true));
  final store=LocalStore(directory:dir);
  final engine=WorldEngine(seedRandom:Random(131));
  // Synthetic overpowering stats isolate progression; not a balance target.
  const stats=WorldStats(hp:100,physical:10000,magic:10000,defense:100,physicalMax:1000,magicMax:1000,crit:0);
  const now=1700000000000;
  var player=AppStateData.initial();
  player.world.cleared.addAll(['p01_main','p02_main']);
  engine.start(player.world,stats,'p03_main',now);
  final oldBattle=jsonEncode(player.world.battle!.toJson());
  await store.save(player);
  WorldCatalog.loadJson(trialJson());
  player=await LocalStore(directory:dir).load();
  expect(jsonEncode(player.world.battle!.toJson()),oldBattle);
  final old=player.world.battle!;
  engine.act(player.world,WorldCommand.claw,old.id,old.turn,now);
  expect(player.world.battle,isNull);expect(player.world.cleared.contains('p03_main'),true);
  await store.save(player);
  for(var n=4;n<=20;n++){
   final id=WorldCatalog.mainId(n),prefix=id.split('_').first;
   final w=player.world,tickets=w.summonTickets,supplies=w.supplyTickets,gold=w.gold,life=w.lifespan;
   final previous=jsonEncode(w.toJson());
   if(n<20){
    expect(()=>engine.start(w,stats,WorldCatalog.mainId(n+1),now),throwsStateError);
    expect(jsonEncode(w.toJson()),previous);
   }
   for(final suffix in ['hunt','explore','elite']){
    expect(()=>engine.start(w,stats,'${prefix}_$suffix',now),throwsStateError);
   }
   expect(jsonEncode(w.toJson()),previous);
   engine.start(w,stats,id,now);
   final pending=jsonEncode(w.battle!.toJson());
   await store.save(player);
   if(n==4){
    final bytes=await File('${dir.path}/${LocalStore.fileName}').readAsString();
    WorldCatalog.loadJson(original);
    await expectLater(LocalStore(directory:dir).load(),throwsFormatException);
    expect(await File('${dir.path}/${LocalStore.fileName}').readAsString(),bytes);
    WorldCatalog.loadJson(trialJson());
   }
   player=await LocalStore(directory:dir).load();
   expect(jsonEncode(player.world.battle!.toJson()),pending);
   final b=player.world.battle!;
   engine.act(player.world,WorldCommand.claw,b.id,b.turn,now);
   expect(player.world.battle,isNull);expect(player.world.cleared.contains(id),true);
   expect(player.world.summonTickets,tickets+WorldEngine.mainFirstTickets);
   expect(player.world.gold,gold);expect(player.world.lifespan,life);
   await store.save(player);
   final after=jsonEncode(player.world.toJson());
   expect(()=>engine.act(player.world,WorldCommand.claw,b.id,b.turn,now),throwsStateError);
   expect(()=>engine.start(player.world,stats,id,now),throwsStateError);
   expect(jsonEncode(player.world.toJson()),after);
   for(final suffix in ['hunt','explore','elite']){
    final free='${prefix}_$suffix';
    final prior=player.world.supplyTickets;
    for(var repeat=0;repeat<2;repeat++){
     engine.start(player.world,stats,free,now);
     final encounter=player.world.battle!;
     engine.act(player.world,WorldCommand.claw,encounter.id,encounter.turn,now);
     expect(player.world.battle,isNull);expect(player.world.cleared.contains(free),true);
     expect(player.world.supplyTickets,prior+WorldEngine.freeFirstTickets);
    }
   }
   expect(player.world.supplyTickets,supplies+3*WorldEngine.freeFirstTickets);
   expect(player.world.summonTickets,tickets+WorldEngine.mainFirstTickets);
   await store.save(player);
   final persisted=jsonEncode(player.world.toJson());
   player=await LocalStore(directory:dir).load();
   expect(jsonEncode(player.world.toJson()),persisted);
   expect(SummonEngine.highestUnlockedFor(player.world),n<12?EquipmentRarity.sr:EquipmentRarity.ssr);
  }
  expect(player.world.cleared.where((id)=>RegExp(r'^p(0[4-9]|1[0-9]|20)_').hasMatch(id)).length,68);
  final finalState=jsonEncode(player.world.toJson());
  for(final suffix in ['main','hunt','explore','elite']){
   expect(()=>engine.start(player.world,stats,'p21_$suffix',now),throwsArgumentError);
  }
  expect(jsonEncode(player.world.toJson()),finalState);
 });
}
