import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/controllers/app_controller.dart';
import 'package:level_me/models/app_state.dart';
import 'package:level_me/services/local_store.dart';
import 'package:level_me/screens/abyss_forge_screen.dart';
import 'package:level_me/screens/abyss_inventory_screen.dart';
import 'package:level_me/screens/equipment_skill_details.dart';
import 'package:level_me/screens/relic_skill_details.dart';
import 'package:level_me/screens/world_screen.dart';
import 'package:level_me/world/abyss_inventory.dart';
import 'package:level_me/world/abyss_equipment.dart';
import 'package:level_me/world/abyss_enhancement.dart';
import 'package:level_me/world/abyss_equipment_skill_master.dart';
import 'package:level_me/world/abyss_consumable.dart';
import 'package:level_me/world/abyss_relic_trigger_runtime.dart';
import 'package:level_me/world/world_engine.dart';
import 'package:level_me/world/abyss_relic_enhancement_draw.dart';
import 'package:level_me/world/world_catalog.dart';
import 'abyss_relic_final_regression_test.dart' show mixedMaster;

class _Store extends LocalStore{
 String? data,backup;
 int saves=0;
 @override Future<AppStateData> load() async=>data==null?AppStateData.initial():AppStateData.fromJson(jsonDecode(data!) as Map<String,dynamic>);
 @override Future<void> save(AppStateData state) async{
  validatePlayer?.call(state);saves++;data=jsonEncode(state.toJson());
 }
 @override Future<void> restoreBackup() async{data=backup;}
}
void main(){
 const now=1700000000000,id='equipment:relic_ui',iron='item:iron';
 const potion='item:relic_limit_potion';
 final recovery=ConsumableCatalog(const [RecoveryItem(id:potion,name:'境界試験薬',target:RecoveryTarget.hp,percent:10)]);
 final master=mixedMaster();
 final catalog=EquipmentCatalog(const [EquipmentDefinition(id:id,name:'試験魔遺物',slot:EquipmentSlot.relic,rarity:EquipmentRarity.gr)]);
 final policy=EnhancementPolicy(const [EnhancementRecipe(rarity:EquipmentRarity.gr,materialId:iron,quantity:1,gold:1)]);
 setUpAll(()=>WorldCatalog.loadJson(File(WorldCatalog.assetPath).readAsStringSync()));
 Future<AppController> make(_Store store,{int level=3}) async{
  final c=AppController(store,equipmentCatalog:catalog,equipmentSkillMaster:EquipmentSkillMaster(const []),relicSkillMaster:master,enhancementPolicy:policy,consumableCatalog:recovery,clockMs:()=>now,equipmentSkillSeedRandom:Random(7));
  addTearDown(c.dispose);await c.initialize();
  final inv=c.state.inventory;inv.activateEquipmentSkills(36);
  final item=inv.addEquipment(id,EquipmentSlot.relic,EquipmentRarity.gr);
  inv.addStack(iron,30);c.state.world.gold=30;
  await store.save(c.state);
  for(var n=0;n<level;n++){await c.enhanceWorldItem(item.id,n,expectedGeneration:c.restoreGeneration);}
  return c;
 }
 testWidgets('所持品と鍛造の魔遺物詳細・解放枠・確率/効果量・読取専用・復元世代',(tester) async{
  final store=_Store(),c=await make(store);
  final item=c.state.inventory.equipment.values.single;
  final before=jsonEncode(c.state.toJson()),saves=store.saves;
  store.backup=store.data;
  for(final screen in [AbyssInventoryScreen(controller:c),AbyssForgeScreen(controller:c)]){
   await tester.pumpWidget(MaterialApp(home:screen));
   if(screen is AbyssForgeScreen){
    expect(find.text('魔遺物枠：1 / 6'),findsOneWidget);
    expect(find.text('次の付与段階：+6'),findsOneWidget);
   }
   await tester.ensureVisible(find.text('スキル詳細'));
   await tester.tap(find.text('スキル詳細'));await tester.pumpAndSettle();
   expect(find.text('魔遺物専用スキル'),findsOneWidget);
   expect(find.text('確定済み 1 / 6 枠'),findsOneWidget);
   expect(find.text('+6 未解放'),findsOneWidget);
   expect(find.text('個別確率 50% / 最大HPの10%回復'),findsOneWidget);
   expect(find.text('未装着のため戦闘効果は適用されません'),findsOneWidget);
   expect(find.text('実効確率 50% / 最大HPの10%回復'),findsOneWidget);
   await tester.tap(find.text('閉じる'));await tester.pumpAndSettle();
  }
  expect(jsonEncode(c.state.toJson()),before);expect(store.saves,saves);
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:EquipmentSkillDetails(controller:c,item:item,generation:c.restoreGeneration))));
  await c.restoreBackup();await tester.pumpAndSettle();
  expect(find.text('装備情報が更新されました。詳細を開き直してください。'),findsOneWidget);
 });
 testWidgets('RV-258: 最大turn直前の回復ボタン有効・到達後無効・撤退可能',(tester) async{
  final store=_Store(),c=await make(store,level:20);
  final item=c.state.inventory.equipment.values.single;
  await c.equipWorldItem(item.id,expectedGeneration:c.restoreGeneration);
  c.state.inventory.addStack(potion,2);
  c.state.world.hp=20;c.state.world.hpAt=now;
  await c.startWorldBattle('p01_main');
  const max=RelicRecoveryBattleRuntime.maxExpandedTurn;
  final raw=jsonDecode(store.data!) as Map<String,dynamic>;
  raw['world']['battle']['turn']=max-1;
  raw['world']['battle']['relicRecovery']['lastEvent']=2*(max-1)-1;
  store.backup=jsonEncode(raw);
  await c.restoreBackup();
  Widget screen()=>MaterialApp(home:Scaffold(body:WorldScreen(controller:c)));
  await tester.pumpWidget(screen());
  await tester.scrollUntilVisible(find.textContaining('境界試験薬 × 2'),300);
  final enabled=find.widgetWithText(OutlinedButton,'境界試験薬 × 2 / 回復予定：${c.evaluateBattleRecovery(potion).amount}');
  expect(tester.widget<OutlinedButton>(enabled).onPressed,isNotNull);
  final b=c.state.world.battle!;
  await c.useBattleRecoveryItem(potion,b.id,b.turn,c.state.world.itemUseSequence,expectedGeneration:c.restoreGeneration);
  expect(c.state.world.battle!.turn,max);
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.text('境界試験薬 × 1 / ターン上限'),300);
  final disabled=find.widgetWithText(OutlinedButton,'境界試験薬 × 1 / ターン上限');
  expect(tester.widget<OutlinedButton>(disabled).onPressed,isNull);
  final before=jsonEncode(c.state.toJson()),saves=store.saves;
  await tester.tap(disabled);await tester.pumpAndSettle();
  expect(jsonEncode(c.state.toJson()),before);expect(store.saves,saves);
  await c.worldCommand(WorldCommand.retreat,b.id,max,expectedGeneration:c.restoreGeneration);
  expect(c.state.world.battle,isNull);
 });
 testWidgets('実WorldScreenの魔遺物自動効果・開始判定済み・低HP条件・表示時乱数不変',(tester) async{
  final store=_Store(),c=await make(store,level:20);
  final item=c.state.inventory.equipment.values.single;
  expect(RelicEnhancementDraw.equipped(c.state.inventory,master),isNull);
  await c.equipWorldItem(item.id,expectedGeneration:c.restoreGeneration);
  c.state.world.hp=20;c.state.world.hpAt=now;c.state.world.magic=10;
  await c.startWorldBattle('p01_main');
  final b=c.state.world.battle!,before=jsonEncode(c.state.toJson()),saves=store.saves;
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:WorldScreen(controller:c))));
  await tester.scrollUntilVisible(find.text('RELIC / 魔遺物自動効果'),300);
  expect(find.byType(RelicBattlePanel),findsOneWidget);
  final panel=find.byType(RelicBattlePanel);
  expect(find.descendant(of:panel,matching:find.text('残り判定 0 回')),findsOneWidget);
  expect(find.descendant(of:panel,matching:find.text('実効確率 50% / 追加寿命 +7日')),findsOneWidget);
  expect(find.descendant(of:panel,matching:find.text('勝利確定時に判定')),findsOneWidget);
  final hp=b.stats.hp;
  // Panel is read-only; changing world HP for the test doesn't draw or spend a use.
  expect(jsonEncode(c.state.toJson()),before);expect(store.saves,saves);
  c.state.world.hp=hp*3~/10;
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:RelicBattlePanel(world:c.state.world)))));
  expect(find.text('条件成立中'),findsOneWidget);
  c.state.world.hp=hp;
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:RelicBattlePanel(world:c.state.world)))));
  expect(find.text('HP条件未達'),findsOneWidget);
  expect(store.saves,saves);
 });
}
