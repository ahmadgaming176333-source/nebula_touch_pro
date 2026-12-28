// Pure Dart. Implement StorageAdapter to back the app with Hive, Supabase, etc.
import 'dart:convert';

final class StorageException implements Exception {
  const StorageException(this.message);
  final String message;

  @override
  String toString() => 'StorageException: $message';
}

abstract interface class StorageAdapter {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class InMemoryStorageAdapter implements StorageAdapter {
  InMemoryStorageAdapter([Map<String, String>? seed]) : _data = {...?seed};

  final Map<String, String> _data;

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;

  @override
  Future<void> delete(String key) async => _data.remove(key);
}

/// Stores versioned JSON documents. Unreadable data raises FormatException and
/// is left in place, so the caller decides whether to overwrite it.
class JsonStore {
  const JsonStore(this.adapter);

  static const schemaVersion = 1;
  final StorageAdapter adapter;

  Future<Object?> load(String key) async {
    final raw = await adapter.read(key);
    if (raw == null) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, Object?> ||
        decoded['schema'] != schemaVersion ||
        !decoded.containsKey('data')) {
      throw FormatException('Unsupported saved data for "$key"');
    }
    return decoded['data'];
  }

  Future<void> save(String key, Object? data) => adapter.write(
        key,
        jsonEncode({'schema': schemaVersion, 'data': data}),
      );

  Future<void> remove(String key) => adapter.delete(key);
}
