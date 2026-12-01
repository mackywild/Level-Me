import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/models/app_state.dart';
import 'package:level_me/models/quest.dart';
import 'package:level_me/models/stat_type.dart';
import 'package:level_me/controllers/app_controller.dart';
import 'package:level_me/world/abyss_equipment.dart';
import 'package:level_me/world/world_catalog.dart';
import 'package:level_me/world/abyss_inventory.dart';
import 'package:level_me/world/world_engine.dart';
import 'package:level_me/services/fe_progress_store.dart';
import 'package:level_me/services/local_store.dart';
import 'package:level_me/services/portable_backup.dart';

import 'package:level_me/world/abyss_summon.dart';
import 'package:level_me/world/abyss_summon_transaction.dart';

class _ChangingRandom implements Random {
 _ChangingRandom(this.offset);
 final int offset;
 int calls=0;
 @override int nextInt(int max)=>(offset+calls++*173)%max;
 @override double nextDouble()=>0.5;
 @override bool nextBool()=>false;
}
// Pause a post-commit restore or initialization I/O, then inject failure.
class _FailInitializeStore extends LocalStore {
 _FailInitializeStore(Directory directory):super(directory:directory);
 String? failAt;
 final entered=Completer<void>(),release=Completer<void>();
 int saveCalls=0,loadCalls=0;
 Future<void> _fault(String point) async {
  if(failAt!=point)return;
  failAt=null;
  entered.complete();
  await release.future;
  throw StateError('Injected initialization $point failure');
 }
 @override Future<AppStateData> load() async {
  loadCalls++;
  await _fault('load');
  return super.load();
 }
 @override Future<void> save(AppStateData state) async {
  saveCalls++;
  await _fault('save');
  await super.save(state);
 }
 @override Future<void> restoreBackup() async {
  await super.restoreBackup();
  await _fault('restore');
 }
}
class _FailCommitStore extends LocalStore {
 _FailCommitStore(Directory directory):super(directory:directory);
 bool failCommit=false;
 @override Future<void> save(AppStateData state) async {
  if(failCommit&&state.summon.sequence>0&&state.summon.pending==null)throw StateError('simulated commit failure');
  await super.save(state);
 }
}

void main() {
 setUpAll(()=>WorldCatalog.loadJson(File(WorldCatalog.assetPath).readAsStringSync()));
 late Directory dir;
 late LocalStore player;
 late FeProgressStore fe;
 late PortableBackup backup;
 File file(String name)=>File('${dir.path}/$name');
 setUp(() async {
  dir=await Directory.systemTemp.createTemp('level-me-backup-test-');
  player=LocalStore(directory:dir);
  fe=FeProgressStore(directory:dir);
  backup=PortableBackup(directory:dir);
 });
 tearDown(() async {await dir.delete(recursive:true);});

 test('Concurrent writes across FE stores preserve every answer',() async {
  final second=FeProgressStore(directory:dir);
  await Future.wait(List.generate(40,(i)=>(i.isEven?fe:second).record('q',i.isEven)));
  expect((await fe.load())['q'],List.generate(40,(i)=>i.isEven));
 });
 test('Concurrent flag operations preserve distinct IDs and ordering',() async {
  final second=FeProgressStore(directory:dir);
  await Future.wait(List.generate(20,(i)=>(i.isEven?fe:second).setFlag('q$i',true)));
  await Future.wait([fe.setFlag('q0',false),second.setFlag('q0',true),fe.setFlag('q1',false)]);
  expect(await fe.loadFlags(),{for(var i=0;i<20;i++)if(i!=1)'q$i'});
 });
 test('Corrupt FE progress is not replaced',() async {
  await fe.record('q',true);
  await fe.record('q',false);
  final before=await file('${PortableBackup.progressName}.bak').readAsString();
  await file(PortableBackup.progressName).writeAsString('not json');
  await expectLater(fe.record('q',true),throwsFormatException);
  expect(await file(PortableBackup.progressName).readAsString(),'not json');
  expect(await file('${PortableBackup.progressName}.bak').readAsString(),before);
 });
 test('Portable round trip restores player, learning and flags together',() async {
  final initial=AppStateData.initial()..totalExp=50;
  await player.save(initial);
  await fe.record('q',true);
  await fe.setFlag('q',true);
  final raw=await backup.export();
  initial.totalExp=90;
  await player.save(initial);
  await fe.record('q',false);
  await fe.setFlag('q',false);
  await backup.restore(raw);
  expect((await player.load()).totalExp,50);
  expect(await fe.load(),{'q':[true]});
  expect(await fe.loadFlags(),{'q'});
  expect(await file(PortableBackup.journalName).exists(),false);
  expect(await dir.list().any((e)=>e.path.contains('level_me_before_import_')),true);
 });
 test('Reject malformed or unknown version without overwriting',() async {
  await player.save(AppStateData.initial());
  final raw=await backup.export();
  final original=await file(PortableBackup.playerName).readAsString();
  final invalid=jsonDecode(raw) as Map<String,dynamic>;
  invalid['version']=999;
  await expectLater(backup.restore(jsonEncode(invalid)),throwsFormatException);
  expect(await file(PortableBackup.playerName).readAsString(),original);
  expect(await file(PortableBackup.journalName).exists(),false);
 });
 test('Interrupted restore resumes from journal before loading',() async {
  final state=AppStateData.initial()..totalExp=70;
  await player.save(state);
  await fe.record('q',true);
  final raw=await backup.export();
  state.totalExp=100;
  await player.save(state);
  await fe.record('q',false);
  await file(PortableBackup.journalName).writeAsString(raw,flush:true);
  await backup.resumePendingRestore();
  expect((await player.load()).totalExp,70);
  expect(await fe.load(),{'q':[true]});
  expect(await file(PortableBackup.journalName).exists(),false);
  await backup.resumePendingRestore();
  expect((await player.load()).totalExp,70);
 });
 for(final target in [PortableBackup.progressName,'${PortableBackup.flagsName}.bak']){
  test('実ファイル障害 $target: journal継続まで通常読書きと操作を拒否',() async{
   final c=AppController(player,portableBackup:backup);
   addTearDown(c.dispose);await c.initialize();
   c.state.world.gold=70;await player.save(c.state);
   await fe.record('q',true);await fe.setFlag('q',true);
   final raw=await c.exportPortableBackup();
   c.state.world.gold=90;await player.save(c.state);
   await fe.record('q',false);await fe.setFlag('q',false);
   final blocked=await Directory(file('$target.tmp').path).create();
   await expectLater(c.importPortableBackup(raw),throwsA(isA<FileSystemException>()));
   expect(c.ready,false);
   final journal=file(PortableBackup.journalName);
   expect(await journal.readAsString(),raw);
   final primary=file(PortableBackup.playerName),bytes=await primary.readAsString();
   expect((jsonDecode(bytes)['world'] as Map)['gold'],70);
   await expectLater(player.load(),throwsStateError);
   await expectLater(player.save(c.state),throwsStateError);
   await expectLater(player.restoreBackup(),throwsStateError);
   expect(await player.hasBackup(),false);
   await expectLater(fe.load(),throwsStateError);
   await expectLater(fe.loadFlags(),throwsStateError);
   await expectLater(fe.record('q',false),throwsStateError);
   await expectLater(fe.setFlag('q',false),throwsStateError);
   await expectLater(c.exportPortableBackup(),throwsStateError);
   expect(await primary.readAsString(),bytes);
   expect(await journal.readAsString(),raw);
   await blocked.delete();
   await c.initialize();
   expect(c.ready,true);expect(c.state.world.gold,70);
   expect(await fe.load(),{'q':[true]});
   expect(await fe.loadFlags(),{'q'});
   expect(await journal.exists(),false);
   expect(await file('${PortableBackup.playerName}${LocalStore.markerSuffix}').exists(),true);
   await fe.record('q',false);
   expect(await fe.load(),{'q':[true,false]});
  });
 }
 for(final fault in ['load','save']){
  test('RV-279: post-journal initialize $fault failure blocks queued and direct mutations until retry',() async {
   final store=_FailInitializeStore(dir),rng=_ChangingRandom(0);
   final c=AppController(store,portableBackup:backup,legacyRewardRandom:rng);
   addTearDown(c.dispose);await c.initialize();
   c.state.world.gold=70;c.state.gachaTickets=2;c.state.attackEnergy=50;
   await store.save(c.state);
   await fe.record('q',true);await fe.setFlag('q',true);
   final raw=await c.exportPortableBackup();
   c.state.world.gold=90;c.state.gachaTickets=4;
   await store.save(c.state);
   await fe.record('q',false);await fe.setFlag('q',false);
   final old=jsonEncode(c.state.toJson()),quest=c.state.quests.first;
   final gen=c.restoreGeneration;
   store.failAt=fault;
   final failed=expectLater(c.importPortableBackup(raw),throwsStateError);
   await store.entered.future;
   expect(await file(PortableBackup.journalName).exists(),false);
   expect(c.ready,false);
   final bytes=<String,String>{};
   for(final name in PortableBackup.names){
    for(final suffix in ['', '.bak']){
     final f=file('$name$suffix');
     bytes['$name$suffix']=await f.readAsString();
    }
   }
   expect((jsonDecode(bytes[PortableBackup.playerName]!)['world'] as Map)['gold'],70);
   Future<void> rejected(Future<dynamic> action)=>expectLater(action,throwsA(isA<StateError>().having((e)=>e.message,'message','Player not ready')));
   Future<void> add()=>c.addQuest(title:'blocked quest',rewards:const [QuestReward(stat:StatType.fitness,exp:1)]);
   final saves=store.saveCalls,loads=store.loadCalls;
   final queued=[
    rejected(c.saveSession(quest.id,{'sessionId':'blocked-queued'})),
    rejected(add()),
    rejected(c.completeQuest(quest,activeSeconds:60,sessionId:'blocked-queued')),
    rejected(c.attackBoss()),
    rejected(c.drawBattleReward()),
    c.refreshDay(),
   ];
   store.release.complete();
   await failed;await Future.wait(queued);
   expect(c.ready,false);expect(c.restoreGeneration,greaterThan(gen));
   expect(jsonEncode(c.state.toJson()),old);
   await rejected(c.saveSession(quest.id,{'sessionId':'blocked-direct'}));
   await rejected(add());
   await rejected(c.completeQuest(quest,activeSeconds:60,sessionId:'blocked-direct'));
   await rejected(c.attackBoss());await rejected(c.drawBattleReward());
   await c.refreshDay();
   expect(store.saveCalls,saves);expect(store.loadCalls,loads);
   expect(rng.calls,0);expect(jsonEncode(c.state.toJson()),old);
   for(final entry in bytes.entries){expect(await file(entry.key).readAsString(),entry.value);}
   expect(await fe.load(),{'q':[true]});expect(await fe.loadFlags(),{'q'});
   await c.initialize();
   expect(c.ready,true);expect(c.state.world.gold,70);expect(c.state.gachaTickets,2);
   await c.saveSession(quest.id,{'sessionId':'after-retry'});
   await c.drawBattleReward();
   expect(rng.calls,1);expect(c.state.gachaTickets,1);
   expect((await player.load()).sessions[quest.id]['sessionId'],'after-retry');
   expect((await player.load()).gachaTickets,1);
  });
 }
 test('RV-281: local restore committed then threw; queued/direct mutations blocked until reload',() async {
  final store=_FailInitializeStore(dir),rng=_ChangingRandom(0);
  final c=AppController(store,portableBackup:backup,legacyRewardRandom:rng);
  addTearDown(c.dispose);await c.initialize();
  c.state.world.gold=70;c.state.gachaTickets=2;c.state.attackEnergy=50;
  await store.save(c.state);
  c.state.world.gold=90;c.state.gachaTickets=4;
  await store.save(c.state);
  await fe.record('q',true);await fe.setFlag('q',true);
  final primary=file(PortableBackup.playerName),bak=file('${PortableBackup.playerName}.bak');
  final expected=await bak.readAsString(),old=jsonEncode(c.state.toJson()),quest=c.state.quests.first;
  final generation=c.restoreGeneration;
  final readiness=<bool>[];
  c.addListener(()=>readiness.add(c.ready));
  store.failAt='restore';
  final failed=expectLater(c.restoreBackup(),throwsStateError);
  await store.entered.future;
  expect(c.ready,false);expect(readiness,isNotEmpty);expect(readiness.last,false);
  expect(await file(PortableBackup.journalName).exists(),false);
  expect(await primary.readAsString(),expected);expect(await bak.readAsString(),expected);
  expect((jsonDecode(expected)['world'] as Map)['gold'],70);
  final saves=store.saveCalls,loads=store.loadCalls;
  Future<void> rejected(Future<dynamic> action)=>expectLater(action,throwsA(isA<StateError>().having((e)=>e.message,'message','Player not ready')));
  Future<void> add()=>c.addQuest(title:'blocked quest',rewards:const [QuestReward(stat:StatType.fitness,exp:1)]);
  Future<void> checkBlocked(String label) async {
   await Future.wait([
    rejected(c.saveSession(quest.id,{'sessionId':label})),
    rejected(add()),
    rejected(c.completeQuest(quest,activeSeconds:60,sessionId:label)),
    rejected(c.attackBoss()),rejected(c.drawBattleReward()),
    c.refreshDay(),
   ]);
  }
  final queued=checkBlocked('queued');
  store.release.complete();
  await failed;await queued;
  expect(c.ready,false);expect(c.restoreGeneration,greaterThan(generation));
  await checkBlocked('direct');
  expect(store.saveCalls,saves);expect(store.loadCalls,loads);
  expect(rng.calls,0);expect(jsonEncode(c.state.toJson()),old);
  expect(await primary.readAsString(),expected);expect(await bak.readAsString(),expected);
  expect(await fe.load(),{'q':[true]});expect(await fe.loadFlags(),{'q'});
  await c.initialize();
  expect(c.ready,true);expect(c.state.world.gold,70);expect(c.state.gachaTickets,2);
  await c.saveSession(quest.id,{'sessionId':'after-retry'});
  await c.drawBattleReward();
  expect(rng.calls,1);expect(c.state.gachaTickets,1);
  expect((await player.load()).sessions[quest.id]['sessionId'],'after-retry');
  expect((await player.load()).gachaTickets,1);
 });
 test('v1 external backup is migrated to v2 without altering legacy file',() async {
  final old=AppStateData.initial()..totalExp=120;
  final raw=jsonEncode({'format':'level-me-backup','version':1,'files':{PortableBackup.legacyPlayerName:old.toJson()..remove('world'),PortableBackup.progressName:{'q':[true]},PortableBackup.flagsName:['q']}});
  await backup.restore(raw);
  expect((await player.load()).totalExp,120);
  expect(await fe.loadFlags(),{'q'});
  expect(jsonDecode(await backup.export())['version'],2);
 });
 test('portable backup roundtrip retains active world battle',() async {
  final state=AppStateData.initial();
  final engine=WorldEngine();
  final stats=WorldStats.fromRanks(level:1,fitness:1,intelligence:1,discipline:1,creativity:1);
  engine.start(state.world,stats,'p01_main',10000000);
  await player.save(state);
  final raw=await backup.export();
  engine.act(state.world,WorldCommand.claw,1,1,10000000);
  await player.save(state);
  await backup.restore(raw);
  final restored=await player.load();
  expect(restored.world.battle!.encounterId,'p01_main');
  expect(restored.world.battle!.turn,1);
  expect(restored.world.gold,0);
 });
 test('portable inventory restores stacks, equipment, discovery, sequence and currencies',() async {
  final state=AppStateData.initial()..totalExp=500..gachaTickets=4;
  state.world.gold=123;
  state.world.summonTickets=3;
  state.world.supplyTickets=2;
  state.world.lifespan=BigInt.from(365);
  state.inventory.addStack('test_material',5);
  state.inventory.addStack('test_consumed',1);
  state.inventory.removeStack('test_consumed',1);
  state.inventory.addEquipment('test_ring',EquipmentSlot.ring,EquipmentRarity.r);
  state.inventory.addEquipment('test_ring',EquipmentSlot.ring,EquipmentRarity.r);
  final expected=jsonEncode(state.inventory.toJson());
  await player.save(state);
  await fe.record('q',true);
  await fe.setFlag('q',true);
  final raw=await backup.export();
  state.inventory.removeStack('test_material',5);
  state.inventory.addEquipment('test_ring',EquipmentSlot.ring,EquipmentRarity.r);
  state.world.gold=999;
  await player.save(state);
  await fe.record('q',false);
  await fe.setFlag('q',false);
  await backup.restore(raw);
  final restored=await LocalStore(directory:dir).load();
  expect(jsonEncode(restored.inventory.toJson()),expected);
  expect(restored.inventory.stacks['test_material'],5);
  expect(restored.inventory.equipment.length,2);
  expect(restored.inventory.discovered,contains('test_consumed'));
  expect(restored.inventory.stacks.containsKey('test_consumed'),false);
  expect(restored.totalExp,500);
  expect(restored.gachaTickets,4);
  expect(restored.world.gold,123);
  expect(restored.world.summonTickets,3);
  expect(restored.world.supplyTickets,2);
  expect(restored.world.lifespan,BigInt.from(365));
  expect(await fe.load(),{'q':[true]});
  expect(await fe.loadFlags(),{'q'});
  expect(restored.inventory.addEquipment('test_ring',EquipmentSlot.ring,EquipmentRarity.r).id,'eq_3');
  await player.save(restored);
  expect((await player.load()).inventory.equipment.length,3);
 });
 test('invalid inventory import leaves all existing files and recovery state unchanged',() async {
  final state=AppStateData.initial()..totalExp=100;
  state.inventory.addStack('test_material',5);
  state.inventory.addEquipment('test_ring',EquipmentSlot.ring,EquipmentRarity.r);
  await player.save(state);
  state.world.gold=123;
  await player.save(state);
  await fe.record('q',true);
  await fe.record('q',false);
  await fe.setFlag('q',true);
  final raw=await backup.export();
  final before=<String,String>{};
  for(final name in PortableBackup.names){
   for(final suffix in ['', '.bak']){
    final f=file('$name$suffix');
    if(await f.exists())before['$name$suffix']=await f.readAsString();
   }
  }
  final entries=(await dir.list().map((e)=>e.path).toList())..sort();
  for(final invalidVersion in [true,false]){
   final envelope=jsonDecode(raw) as Map<String,dynamic>;
   final files=envelope['files'] as Map<String,dynamic>;
   final imported=files[PortableBackup.playerName] as Map<String,dynamic>;
   imported['totalExp']=999;
   final inventory=imported['inventory'] as Map<String,dynamic>;
   if(invalidVersion){inventory['version']=999;}else{(inventory['stacks'] as Map)['test_material']=0;}
   await expectLater(backup.restore(jsonEncode(envelope)),throwsFormatException);
   for(final entry in before.entries){
    expect(await file(entry.key).readAsString(),entry.value);
   }
   expect((await dir.list().map((e)=>e.path).toList())..sort(),entries);
   expect(await file(PortableBackup.journalName).exists(),false);
  }
  final restored=await player.load();
  expect(restored.totalExp,100);
  expect(restored.world.gold,123);
  expect(restored.inventory.stacks['test_material'],5);
 });
 test('controller rejects incompatible equipped masters before touching files or readiness',() async {
  final catalog=EquipmentCatalog(const [
   EquipmentDefinition(id:'equipment:ring',name:'Ring',slot:EquipmentSlot.ring,rarity:EquipmentRarity.r,physical:5,magic:2,defense:1),
   EquipmentDefinition(id:'equipment:head',name:'Head',slot:EquipmentSlot.head,rarity:EquipmentRarity.sr,physical:3,magic:4,defense:6),
  ]);
  final controller=AppController(player,portableBackup:backup,equipmentCatalog:catalog);
  addTearDown(controller.dispose);
  await controller.initialize();
  final initial=controller.state;
  final base=controller.worldStats;
  await fe.record('q',true);
  await fe.setFlag('q',true);
  final raw=await controller.exportPortableBackup();
  final original=jsonEncode(initial.toJson());
  final before=<String,String>{};
  for(final name in PortableBackup.names){
   for(final suffix in ['', '.bak']){
    final f=file('$name$suffix');
    if(await f.exists())before['$name$suffix']=await f.readAsString();
   }
  }
  final paths=(await dir.list().map((e)=>e.path).toList())..sort();
  for(final variant in [0,1,2]){
   final imported=AppStateData.initial()..totalExp=999;
   final item=imported.inventory.addEquipment(variant==0?'equipment:missing':'equipment:ring',variant==1?EquipmentSlot.head:EquipmentSlot.ring,variant==2?EquipmentRarity.ssr:EquipmentRarity.r);
   imported.inventory.equip(item.id);
   final envelope=jsonDecode(raw) as Map<String,dynamic>;
   (envelope['files'] as Map)[PortableBackup.playerName]=imported.toJson();
   await expectLater(controller.importPortableBackup(jsonEncode(envelope)),throwsStateError);
   expect(controller.ready,true);
   expect(identical(controller.state,initial),true);
   expect(jsonEncode(controller.state.toJson()),original);
   for(final entry in before.entries){
    expect(await file(entry.key).readAsString(),entry.value);
   }
   expect((await dir.list().map((e)=>e.path).toList())..sort(),paths);
  }
  final valid=AppStateData.fromJson(jsonDecode(original) as Map<String,dynamic>);
  final ring=valid.inventory.addEquipment('equipment:ring',EquipmentSlot.ring,EquipmentRarity.r);
  final head=valid.inventory.addEquipment('equipment:head',EquipmentSlot.head,EquipmentRarity.sr);
  valid.inventory.equip(ring.id);
  valid.inventory.equip(head.id);
  final envelope=jsonDecode(raw) as Map<String,dynamic>;
  (envelope['files'] as Map)[PortableBackup.playerName]=valid.toJson();
  await controller.importPortableBackup(jsonEncode(envelope));
  expect(controller.ready,true);
  expect(controller.state.inventory.equipped.length,2);
  expect(controller.worldStats.physical,base.physical+8);
  expect(controller.worldStats.magic,base.magic+6);
  expect(controller.worldStats.defense,base.defense+7);
  expect((await player.load()).inventory.equipped,valid.inventory.equipped);
 });
 test('incompatible local backup and pending journal are preserved without publication',() async {
  final controller=AppController(player,portableBackup:backup);
  addTearDown(controller.dispose);
  await controller.initialize();
  final original=await file(PortableBackup.playerName).readAsString();
  final raw=await backup.export();
  final invalid=AppStateData.initial();
  final item=invalid.inventory.addEquipment('equipment:missing',EquipmentSlot.ring,EquipmentRarity.r);
  invalid.inventory.equip(item.id);
  final badPlayer=jsonEncode(invalid.toJson());
  await file('${PortableBackup.playerName}.bak').writeAsString(badPlayer);
  expect(await controller.hasBackup(),false);
  await expectLater(controller.restoreBackup(),throwsStateError);
  // All local restore failures require a verified reload, including preflight rejection.
  expect(controller.ready,false);
  expect(await file(PortableBackup.playerName).readAsString(),original);
  expect(await file('${PortableBackup.playerName}.bak').readAsString(),badPlayer);
  await expectLater(controller.saveSession('starter-study',{'sessionId':'blocked'}),throwsStateError);
  await controller.initialize();
  expect(controller.ready,true);
  expect(await file(PortableBackup.playerName).readAsString(),original);
  expect(await file('${PortableBackup.playerName}.bak').readAsString(),badPlayer);
  final envelope=jsonDecode(raw) as Map<String,dynamic>;
  (envelope['files'] as Map)[PortableBackup.playerName]=invalid.toJson();
  final journal=jsonEncode(envelope);
  await file(PortableBackup.journalName).writeAsString(journal);
  await expectLater(controller.initialize(),throwsStateError);
  expect(controller.ready,false);
  expect(await file(PortableBackup.journalName).readAsString(),journal);
  expect(await file(PortableBackup.playerName).readAsString(),original);
  expect(await file('${PortableBackup.playerName}.bak').readAsString(),badPlayer);
 });
 test('durable summon plan survives failed commit and restart with different RNG',() async {
  final defs=[for(final rarity in EquipmentRarity.values.take(4))EquipmentDefinition(id:'equipment:ring_${rarity.name}',name:'Ring',slot:EquipmentSlot.ring,rarity:rarity)];
  final catalog=EquipmentCatalog(defs);
  final pool=SummonCatalog([
   for(final def in defs)SummonEntry(pool:SummonPool.equipment,masterId:def.id,rarity:def.rarity),
   for(final rarity in EquipmentRarity.values.take(4))SummonEntry(pool:SummonPool.supplies,masterId:'item:test_${rarity.name}',rarity:rarity),
  ]);
  final failing=_FailCommitStore(dir);
  final random=_ChangingRandom(0);
  final c=AppController(failing,equipmentCatalog:catalog,summonCatalog:pool,summonRandom:random);
  addTearDown(c.dispose);
  await c.initialize();
  c.state.world.cleared.addAll(['p01_main','p12_main']);
  c.state.world.summonTickets=20;
  c.state.world.supplyTickets=2;
  await failing.save(c.state);
  failing.failCommit=true;
  await expectLater(c.summonWorldItems(SummonPool.equipment,10,0),throwsStateError);
  final pending=c.state.summon.pending!;
  expect(random.calls,20);
  expect(c.state.world.summonTickets,20);
  expect(c.state.inventory.equipment,isEmpty);
  expect(c.state.summon.sequence,0);
  expect((await player.load()).summon.pending!.toJson(),pending.toJson());
  final otherRandom=_ChangingRandom(9000);
  final restarted=AppController(player,portableBackup:backup,equipmentCatalog:catalog,summonCatalog:pool,summonRandom:otherRandom);
  addTearDown(restarted.dispose);
  await restarted.initialize();
  final before=jsonEncode(restarted.state.toJson());
  await expectLater(restarted.summonWorldItems(SummonPool.supplies,1,0),throwsStateError);
  await expectLater(restarted.summonWorldItems(SummonPool.equipment,1,0),throwsStateError);
  expect(jsonEncode(restarted.state.toJson()),before);
  expect(otherRandom.calls,0);
  final receipt=await restarted.summonWorldItems(SummonPool.equipment,10,0);
  expect(receipt.rewards.map((r)=>r.masterId),pending.rewards.map((r)=>r.masterId));
  expect(otherRandom.calls,0);
  expect(restarted.state.world.summonTickets,10);
  expect(restarted.state.inventory.equipment.length,10);
  expect(restarted.state.summon.pending,isNull);
  await expectLater(restarted.summonWorldItems(SummonPool.equipment,10,0),throwsStateError);
  await restarted.summonWorldItems(SummonPool.supplies,1,1);
  final saved=await player.load();
  final exported=await restarted.exportPortableBackup();
  await restarted.summonWorldItems(SummonPool.equipment,1,2);
  await restarted.importPortableBackup(exported);
  expect(restarted.state.summon.toJson(),saved.summon.toJson());
  expect(restarted.state.inventory.toJson(),saved.inventory.toJson());
  expect(restarted.state.world.summonTickets,saved.world.summonTickets);
  expect(restarted.state.world.supplyTickets,saved.world.supplyTickets);
  final primary=await file(PortableBackup.playerName).readAsString();
  final invalid=jsonDecode(exported) as Map<String,dynamic>;
  ((invalid['files'] as Map)[PortableBackup.playerName]['summon'] as Map)['sequence']=999;
  await expectLater(restarted.importPortableBackup(jsonEncode(invalid)),throwsFormatException);
  expect(await file(PortableBackup.playerName).readAsString(),primary);
  expect(restarted.ready,true);
 });
 test('pending summon backup restores the original plan despite unlock progression',() async {
  final defs=[for(final rarity in EquipmentRarity.values.take(2))EquipmentDefinition(id:'equipment:ring_${rarity.name}',name:'Ring',slot:EquipmentSlot.ring,rarity:rarity)];
  final catalog=EquipmentCatalog(defs);
  final pool=SummonCatalog([for(final def in defs)SummonEntry(pool:SummonPool.equipment,masterId:def.id,rarity:def.rarity)]);
  final failing=_FailCommitStore(dir);
  final rng=_ChangingRandom(0);
  final c=AppController(failing,portableBackup:backup,equipmentCatalog:catalog,summonCatalog:pool,summonRandom:rng);
  addTearDown(c.dispose);
  await c.initialize();
  c.state.world.summonTickets=20;
  await failing.save(c.state);
  failing.failCommit=true;
  await expectLater(c.summonWorldItems(SummonPool.equipment,10,0),throwsStateError);
  final plan=c.state.summon.pending!;
  final exported=await c.exportPortableBackup();
  final nextRng=_ChangingRandom(9000);
  final restored=AppController(player,portableBackup:backup,equipmentCatalog:catalog,summonCatalog:pool,summonRandom:nextRng);
  addTearDown(restored.dispose);
  await restored.initialize();
  await restored.summonWorldItems(SummonPool.equipment,10,0);
  expect(restored.state.summon.pending,isNull);
  await restored.importPortableBackup(exported);
  expect(restored.state.summon.pending!.toJson(),plan.toJson());
  expect(restored.state.inventory.equipment,isEmpty);
  expect(restored.state.world.summonTickets,20);
  expect(restored.state.summon.sequence,0);
  restored.state.world.cleared.add('p01_main');
  await player.save(restored.state);
  // SR候補が未整備でも、N/R時代に確定した保留計画の再開には不要。
  expect(restored.summonRates(SummonPool.equipment),isEmpty);
  expect(restored.summonUnavailable(SummonPool.equipment,10),isNull);
  final receipt=await restored.summonWorldItems(SummonPool.equipment,10,0);
  expect(receipt.rewards.map((r)=>r.masterId),plan.rewards.map((r)=>r.masterId));
  expect(restored.state.summon.misses(SummonPool.equipment),plan.misses);
  expect(restored.state.world.summonTickets,10);
  expect(restored.state.inventory.equipment.length,10);
  expect(nextRng.calls,0);
  await expectLater(restored.summonWorldItems(SummonPool.equipment,10,0),throwsStateError);
  expect(restored.state.inventory.equipment.length,10);
 });
 test('pending master mismatch rejects import before touching any file',() async {
  final defs=[for(final rarity in EquipmentRarity.values.take(2))EquipmentDefinition(id:'equipment:ring_${rarity.name}',name:'Ring',slot:EquipmentSlot.ring,rarity:rarity)];
  final catalog=EquipmentCatalog(defs);
  final pool=SummonCatalog([for(final def in defs)SummonEntry(pool:SummonPool.equipment,masterId:def.id,rarity:def.rarity)]);
  final failing=_FailCommitStore(dir);
  final c=AppController(failing,portableBackup:backup,equipmentCatalog:catalog,summonCatalog:pool,summonRandom:_ChangingRandom(0));
  addTearDown(c.dispose);
  await c.initialize();
  c.state.world.summonTickets=2;
  failing.failCommit=true;
  await expectLater(c.summonWorldItems(SummonPool.equipment,1,0),throwsStateError);
  final raw=await c.exportPortableBackup();
  final before=jsonEncode(c.state.toJson());
  Future<Map<String,String>> files() async=>{for(final entry in await dir.list().toList())if(entry is File)entry.path:await entry.readAsString()};
  final original=await files();
  final invalid=jsonDecode(raw) as Map<String,dynamic>;
  final imported=(invalid['files'] as Map)[PortableBackup.playerName] as Map;
  final rewards=((imported['summon'] as Map)['pending'] as Map)['rewards'] as List;
  rewards.first['masterId']='equipment:removed';
  await expectLater(c.importPortableBackup(jsonEncode(invalid)),throwsStateError);
  expect(await files(),original);
  expect(jsonEncode(c.state.toJson()),before);
  expect(c.ready,true);
  final incompatible=AppController(LocalStore(directory:dir),portableBackup:PortableBackup(directory:dir));
  addTearDown(incompatible.dispose);
  await expectLater(incompatible.initialize(),throwsStateError);
  expect(incompatible.ready,false);
  expect(await files(),original);
 });
}
