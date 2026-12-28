import 'package:shared_preferences/shared_preferences.dart';

import 'storage_adapter.dart';

class SharedPrefsStorageAdapter implements StorageAdapter {
  SharedPrefsStorageAdapter({
    SharedPreferencesAsync? preferences,
    this.namespace = 'nebula.',
  }) : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;
  final String namespace;

  @override
  Future<String?> read(String key) =>
      _guard('read', key, () => _preferences.getString('$namespace$key'));

  @override
  Future<void> write(String key, String value) => _guard(
        'write',
        key,
        () => _preferences.setString('$namespace$key', value),
      );

  @override
  Future<void> delete(String key) =>
      _guard('delete', key, () => _preferences.remove('$namespace$key'));

  /// Turns plugin and type errors into one exception the app can handle.
  Future<T> _guard<T>(
    String action,
    String key,
    Future<T> Function() run,
  ) async {
    try {
      return await run();
    } on Exception catch (error) {
      throw StorageException('Could not $action "$key": $error');
    } on TypeError {
      throw StorageException('Saved value for "$key" has the wrong type');
    }
  }
}
