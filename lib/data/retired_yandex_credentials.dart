import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'sleep_database.dart';

/// One-way removal of obsolete credentials; climate history stays intact.
Future<void> clearRetiredYandexCredentials() async {
  try {
    const storage = FlutterSecureStorage(
      iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
    );
    for (final key in [
      'yandex_smart_home_access_token', 'yandex_smart_home_refresh_token',
      'yandex_smart_home_token_expiry', 'yandex_smart_home_oauth_device_id',
    ]) {
      await storage.delete(key: key);
    }
    await SleepDatabase.instance.setAppMetadata('yandex_connected', 'false');
  } catch (_) {
    // No network access remains; retry local removal on the next launch.
    debugPrint('Obsolete smart-home credential cleanup will be retried.');
  }
}
