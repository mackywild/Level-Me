import 'dart:math';

import 'package:flutter/services.dart';

import '../controllers/app_controller.dart';
import '../controllers/st01_session.dart';

/// Flutter end of the Android host channel. One active attachment per engine.
class St01Channel {
  St01Channel(this._app);

  static const enabled = bool.fromEnvironment("ST01_HOST", defaultValue: true);
  static const uePreview = bool.fromEnvironment('UE_PREVIEW');

  static Future<void> openStudy(String encounter) {
    if (!St01Session.encounters.contains(encounter)) {
      throw ArgumentError.value(encounter, 'encounter');
    }
    return channel.invokeMethod<void>('ueStudy', encounter);
  }

  static const channel = MethodChannel('com.mackywild.level_me/st01');
  final AppController _app;
  St01Session? _view;
  bool _writing = false;

  Future<Object?> handle(MethodCall call) async {
    try {
      return await _dispatch(call);
    } on StateError {
      throw PlatformException(code: 'refresh');
    } on ArgumentError {
      throw PlatformException(code: 'invalid');
    }
  }

  Future<Object?> _dispatch(MethodCall call) async {
    if (call.method == 'attach') {
      if (_writing || !_app.ready) {
        throw PlatformException(code: 'busy');
      }
      final random = Random.secure();
      final id = List.generate(16, (_) => random.nextInt(256)
          .toRadixString(16).padLeft(2, '0')).join();
      final next = St01Session.attach(_app, id);
      _view?.close();
      _view = next;
      return next.snapshot();
    }
    if (call.method != 'command' && call.method != 'detach') {
      throw MissingPluginException(call.method);
    }
    final args = call.arguments;
    final view = _view;
    if (view == null || args is! Map || args.keys.any((key) => key is! String) || args['session'] != view.snapshot()['session']) {
      throw PlatformException(code: 'stale');
    }
    if (call.method == 'detach') {
      view.close();
      _view = null;
      return null;
    }
    if (_writing) throw PlatformException(code: 'busy');
    _writing = true;
    try {
      return await view.submit(Map<String, Object?>.from(args));
    } finally {
      _writing = false;
    }
  }
}
