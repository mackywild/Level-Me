import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:level_me/controllers/app_controller.dart';
import 'package:level_me/controllers/st01_session.dart';
import 'package:level_me/services/local_store.dart';
import 'package:level_me/world/world_catalog.dart';

void main() {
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
