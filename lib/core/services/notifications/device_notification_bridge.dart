import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../models/app_notification.dart';

enum OsNotificationPermissionStatus {
  granted,
  notDetermined,
  denied,
}

/// Thin MethodChannel wrapper forwarding local notification scheduling and
/// immediate alerts to iOS (`UNUserNotificationCenter`) and Android
/// (`NotificationManager` / `AlarmManager`).
class DeviceNotificationBridge {
  static const MethodChannel _channel =
      MethodChannel('com.hofchurch.app/notifications');

  void Function(String? payload)? _onTap;
  bool _handlerBound = false;

  void setTapHandler(void Function(String? payload) onTap) {
    _onTap = onTap;
    if (_handlerBound || kIsWeb) return;
    _handlerBound = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onNotificationTap') {
        final payload = call.arguments as String?;
        _onTap?.call(payload);
      }
    });
  }

  Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    try {
      final granted = await _channel.invokeMethod<bool>('requestPermission');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> hasPermission() async {
    if (kIsWeb) return false;
    try {
      final granted = await _channel.invokeMethod<bool>('hasPermission');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<OsNotificationPermissionStatus> getPermissionStatus() async {
    if (kIsWeb) return OsNotificationPermissionStatus.denied;
    try {
      final raw = await _channel.invokeMethod<String>('getPermissionStatus');
      switch (raw) {
        case 'granted':
          return OsNotificationPermissionStatus.granted;
        case 'denied':
          return OsNotificationPermissionStatus.denied;
        default:
          return OsNotificationPermissionStatus.notDetermined;
      }
    } on MissingPluginException {
      return (await hasPermission())
          ? OsNotificationPermissionStatus.granted
          : OsNotificationPermissionStatus.notDetermined;
    } catch (_) {
      return (await hasPermission())
          ? OsNotificationPermissionStatus.granted
          : OsNotificationPermissionStatus.notDetermined;
    }
  }

  Future<bool> openNotificationSettings() async {
    if (kIsWeb) return false;
    try {
      final opened =
          await _channel.invokeMethod<bool>('openNotificationSettings');
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<String?> consumeInitialPayload() async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<String>('consumeInitialPayload');
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('showNow', {
        'id': id,
        'title': title,
        'body': body,
        'payload': ?payload,
      });
    } on MissingPluginException {
      // No native handler in widget tests.
    } catch (e) {
      debugPrint('showNow failed cleanly: $e');
    }
  }

  Future<void> syncScheduledReminders(List<ScheduledReminder> reminders) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('syncScheduledReminders', {
        'reminders': reminders.map((r) => r.toChannelMap()).toList(),
      });
    } on MissingPluginException {
      // No native handler in widget tests.
    } catch (e) {
      debugPrint('syncScheduledReminders failed cleanly: $e');
    }
  }
}
