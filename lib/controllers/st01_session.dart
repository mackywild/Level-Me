import '../world/world_engine.dart';
import 'app_controller.dart';

/// One ST01 view attachment. A reconnect gets a fresh session and snapshot.
/// The host serializes these maps with integer-preserving platform channels.
class St01Session {
  final AppController _app;
  final String _session;
  final int _generation;
  final int _battle;
  int _request = 0;
  bool _pending = false;
  bool _closed = false;

  St01Session._(this._app, this._session, this._generation, this._battle);

  factory St01Session.attach(AppController app, String session) {
    final battle = app.state.world.battle;
    if (!app.ready || session.isEmpty || battle == null ||
        battle.encounterId != 'p01_main') {
      throw StateError('Expected an active ST01 battle');
    }
    return St01Session._(app, session, app.restoreGeneration, battle.id);
  }

  void close() => _closed = true;

  Map<String, Object> snapshot() {
    final world = _app.state.world;
    final battle = world.battle;
    if (_closed || !_app.ready || _app.restoreGeneration != _generation ||
        (battle != null && battle.id != _battle)) {
      throw StateError('Detached ST01 session');
    }
    String cost(WorldCommand command, String resource) {
      if (battle == null || _app.worldCommandUnavailable(command) != null) {
        return 'Locked';
      }
      return '$resource ${_app.worldEngine.energyCost(world, command)}';
    }

    return {
      'heavyClaw': cost(WorldCommand.heavyClaw, 'PHY'),
      'magic': cost(WorldCommand.magic, 'MAG'),
      'session': _session,
      'generation': _generation,
      'battle': _battle,
      'request': _request,
      'turn': battle?.turn ?? 0,
      'hp': world.hp,
      'enemyHp': battle?.enemyHp ?? 0,
      'ended': battle == null,
    };
  }

  Future<Map<String, Object>> submit(Map<String, Object?> input) async {
    final current = snapshot();
    if (_pending || current['ended'] == true ||
        input['session'] != _session ||
        input['request'] is! int || input['request'] != _request + 1 ||
        ['generation', 'battle', 'turn'].any(
          (key) => input[key] is! int || input[key] != current[key],
        )) {
      throw StateError('Stale or duplicate ST01 command');
    }
    final command = switch (input['command']) {
      'claw' => WorldCommand.claw,
      'guard' => WorldCommand.guard,
      'heavyClaw' => WorldCommand.heavyClaw,
      'magic' => WorldCommand.magic,
      _ => throw ArgumentError('Unsupported ST01 command'),
    };
    _pending = true;
    try {
      await _app.worldCommand(command, _battle, current['turn'] as int,
          expectedGeneration: _generation);
      _request++;
      return snapshot();
    } finally {
      _pending = false;
    }
  }
}
