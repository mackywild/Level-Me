import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/world/world_catalog.dart';
import 'package:level_me/world/world_engine.dart';
import 'package:level_me/world/abyss_summon_transaction.dart';
import 'package:level_me/world/abyss_inventory.dart';

void main(){
 final original=File(WorldCatalog.assetPath).readAsStringSync();
 final plan=jsonDecode(File('test/fixtures/prologue_stage_plan.json').readAsStringSync()) as Map<String,dynamic>;
 final stages=(plan['stages'] as List).cast<Map<String,dynamic>>();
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
  WorldCatalog.loadJson(jsonEncode(root));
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
}
