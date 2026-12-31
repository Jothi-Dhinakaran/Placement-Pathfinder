import 'package:flutter/services.dart';

/// Snapshot of the phone state, read from MainActivity.kt.
class DeviceState {
  DeviceState(Map<String, dynamic> m)
      : airplane = m['airplane'] as bool,
        wifi = m['wifi'] as bool,
        bluetooth = m['bluetooth'] as bool,
        multiWindow = m['multiWindow'] as bool,
        pinned = m['pinned'] as bool,
        focusLosses = m['focusLosses'] as int,
        pauses = m['pauses'] as int,
        online = m['online'] as bool,
        now = m['now'] as int;

  final bool airplane, wifi, bluetooth, multiWindow, pinned, online;
  final int focusLosses, pauses, now;

  List<String> get problems => [
        if (!airplane) 'Turn airplane mode on',
        if (wifi) 'Turn Wi-Fi off',
        if (bluetooth) 'Turn Bluetooth off',
        if (multiWindow) 'Close split screen or floating window',
      ];
}

const _channel = MethodChannel('pathfinder/guard');

Future<DeviceState> deviceState() async =>
    DeviceState((await _channel.invokeMapMethod<String, dynamic>('state'))!);

Future<void> pin() => _channel.invokeMethod('pin');

/// Pins the app and waits for the student to accept Android's prompt.
Future<DeviceState> pinAndWait() async {
  await pin();
  var state = await deviceState();
  for (var i = 0; i < 60 && !state.pinned; i++) {
    await Future.delayed(const Duration(milliseconds: 500));
    state = await deviceState();
  }
  return state;
}

Future<void> unpin() => _channel.invokeMethod('unpin');
