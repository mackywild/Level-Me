import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/controllers/app_controller.dart';
import 'package:level_me/controllers/st01_session.dart';
import 'package:level_me/services/local_store.dart';
import 'package:level_me/services/st01_channel.dart';
import 'package:level_me/world/world_catalog.dart';

void main() {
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
