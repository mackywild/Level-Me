import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/controllers/app_controller.dart';
import 'package:level_me/controllers/st01_session.dart';
import 'package:level_me/services/local_store.dart';
import 'package:level_me/services/st01_channel.dart';
import 'package:level_me/world/world_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('UE study passes only a supported encounter ID', () async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(St01Channel.channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(St01Channel.channel, null));
    for (final id in St01Session.encounters) {
      await St01Channel.openStudy(id);
    }
    expect(() => St01Channel.openStudy('p02_hunt'), throwsArgumentError);
    expect(calls.map((c) => c.arguments), ['p01_main', 'p02_main', 'p03_main']);
    expect(calls.every((c) => c.method == 'ueStudy'), isTrue);
  });

  test('A cleared battle object does not imply victory', () async {
    WorldCatalog.loadJson(File(WorldCatalog.assetPath).readAsStringSync());
    final dir = await Directory.systemTemp.createTemp('defeat-');
    addTearDown(() => dir.delete(recursive: true));
    final app = AppController(LocalStore(directory: dir));
    addTearDown(app.dispose);
    await app.initialize();
    await app.startWorldBattle('p01_main');
    app.state.world.hp = 1;
    final view = St01Session.attach(app, 'defeat');
    final before = view.snapshot();
    expect(before.containsKey('won'), isFalse);
    final result = await view.submit({...before, 'command': 'guard', 'request': 1});
    expect(result['ended'], true);
    expect(result['won'], false);
    expect(result['enemyHp'], 0);
  });

  test('Main battles keep their encounter across reconnect and victory', () async {
    WorldCatalog.loadJson(File(WorldCatalog.assetPath).readAsStringSync());
    final dir = await Directory.systemTemp.createTemp('main-battles-');
    addTearDown(() => dir.delete(recursive: true));
    final app = AppController(LocalStore(directory: dir));
    addTearDown(app.dispose);
    await app.initialize();
    final host = St01Channel(app);
    for (final id in ['p01_main', 'p02_main', 'p03_main']) {
      await app.startWorldBattle(id);
      final first = await host.handle(const MethodCall('attach')) as Map;
      expect(first['encounter'], id);
      final guard = await host.handle(MethodCall('command', {
        ...first, 'command': 'guard', 'request': 1,
      })) as Map;
      expect(guard['encounter'], id);
      final next = await host.handle(const MethodCall('attach')) as Map;
      expect(next['turn'], guard['turn']);
      expect(next['encounter'], id);
      final result = await host.handle(MethodCall('command', {
        ...next, 'command': 'claw', 'request': 1,
      })) as Map;
      expect(result['ended'], true);
      expect(result['won'], true);
      expect(result['encounter'], id);
    }
    await app.startWorldBattle('p02_hunt');
    expect(() => St01Session.attach(app, 'free'), throwsStateError);
  });

  for (final action in ['heavyClaw', 'magic']) {
    test('ST01 commits $action once and reports its resource cost', () async {
      WorldCatalog.loadJson(File(WorldCatalog.assetPath).readAsStringSync());
      final dir = await Directory.systemTemp.createTemp('skill-');
      addTearDown(() => dir.delete(recursive: true));
      final app = AppController(LocalStore(directory: dir));
      addTearDown(app.dispose);
      await app.initialize();
      await app.startWorldBattle('p01_main');
      final view = St01Session.attach(app, 'skill');
      final before = view.snapshot();
      expect(before[action], action == 'magic' ? 'MAG 6' : 'PHY 9');
      final command = {...before, 'command': action, 'request': 1};
      final result = await view.submit(command);
      expect(result['request'], 1);
      expect(result['enemyHp'] as int, lessThan(before['enemyHp'] as int));
      await expectLater(view.submit(command), throwsStateError);
      expect(view.snapshot(), result);
    });
  }

  test('Android channel rejects late detach and waits for pending writes', () async {
    WorldCatalog.loadJson(File(WorldCatalog.assetPath).readAsStringSync());
    final dir = await Directory.systemTemp.createTemp('st01-channel-');
    addTearDown(() => dir.delete(recursive: true));
    final app = AppController(LocalStore(directory: dir));
    addTearDown(app.dispose);
    await app.initialize();
    await app.startWorldBattle('p01_main');
    final host = St01Channel(app);
    const attach = MethodCall('attach');
    final first = await host.handle(attach) as Map;
    final current = await host.handle(attach) as Map;
    expect(current['session'], isNot(first['session']));
    final rejected = throwsA(isA<PlatformException>());
    await expectLater(host.handle(MethodCall('detach', first)), rejected);
    final command = MethodCall('command', {
      ...current, 'command': 'guard', 'request': 1,
    });
    const codec = StandardMethodCodec();
    final pending = host.handle(codec.decodeMethodCall(codec.encodeMethodCall(command)));
    await expectLater(host.handle(attach), rejected);
    final reply = await pending as Map;
    expect(reply['request'], 1);
    expect(reply['turn'], (current['turn'] as int) + 1);
    await host.handle(MethodCall('detach', current));
    await expectLater(host.handle(command), rejected);
  });

  test('ST01 rejects stale commands and reconnects to committed state', () async {
    WorldCatalog.loadJson(File(WorldCatalog.assetPath).readAsStringSync());
    final dir = await Directory.systemTemp.createTemp('st01-');
    addTearDown(() => dir.delete(recursive: true));
    final app = AppController(LocalStore(directory: dir));
    addTearDown(app.dispose);
    await app.initialize();
    await app.startWorldBattle('p01_main');
    final view = St01Session.attach(app, 'first');
    final initial = view.snapshot();
    final input = {...initial, 'command': 'guard', 'request': 1};
    for (final key in ['turn', 'generation', 'battle', 'request']) {
      await expectLater(view.submit({...input, key: -1}), throwsStateError);
    }
    await expectLater(view.submit({...input, 'command': 'grant'}),
        throwsArgumentError);
    expect(view.snapshot(), initial);
    final pending = view.submit(input);
    await expectLater(view.submit(input), throwsStateError);
    final result = await pending;
    expect(result['request'], 1);
    expect(result['turn'], (initial['turn'] as int) + 1);
    await expectLater(view.submit(input), throwsStateError);
    view.close();
    expect(view.snapshot, throwsStateError);
    final next = St01Session.attach(app, 'second');
    expect(next.snapshot(), {...result, 'session': 'second', 'request': 0});
    await expectLater(next.submit({...input, 'turn': result['turn']}),
        throwsStateError);
  });
}
