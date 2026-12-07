import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Small JSON key/value store for trip data that stays on this phone:
/// home point, settings, the recording in progress, routes, and uploads still waiting.
abstract class TripStorage {
  Future<Object?> read(String key);
  Future<void> write(String key, Object? value);
  Future<void> remove(String key);

  /// Every stored key (used to clean up old routes).
  Future<List<String>> keys();
}

/// One JSON file per key under the app's private support folder, separate per account.
class FileTripStorage implements TripStorage {
  FileTripStorage(this.userId);

  final String userId;
  Directory? _dir;

  Future<Directory> _folder() async {
    final cached = _dir;
    if (cached != null) return cached;
    final base = await getApplicationSupportDirectory();
    final safe = userId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final dir = Directory('${base.path}${Platform.pathSeparator}trips${Platform.pathSeparator}$safe');
    await dir.create(recursive: true);
    return _dir = dir;
  }

  Future<File> _file(String key) async =>
      File('${(await _folder()).path}${Platform.pathSeparator}${key.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.json');

  @override
  Future<Object?> read(String key) async {
    try {
      final file = await _file(key);
      if (!await file.exists()) return null;
      return jsonDecode(await file.readAsString());
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String key, Object? value) async {
    final file = await _file(key);
    // Write then rename so a crash mid-write never leaves a half file.
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(value), flush: true);
    await tmp.rename(file.path);
  }

  @override
  Future<void> remove(String key) async {
    final file = await _file(key);
    if (await file.exists()) await file.delete();
  }

  @override
  Future<List<String>> keys() async => [
    await for (final entity in (await _folder()).list())
      if (entity is File && entity.path.endsWith('.json'))
        entity.uri.pathSegments.last.replaceAll(RegExp(r'\.json$'), ''),
  ];
}

class MemoryTripStorage implements TripStorage {
  final values = <String, Object?>{};

  @override
  Future<Object?> read(String key) async => values[key] == null ? null : jsonDecode(jsonEncode(values[key]));

  @override
  Future<void> write(String key, Object? value) async => values[key] = jsonDecode(jsonEncode(value));

  @override
  Future<void> remove(String key) async => values.remove(key);

  @override
  Future<List<String>> keys() async => values.keys.toList();
}
