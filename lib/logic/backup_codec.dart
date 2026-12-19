import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;

/// Thrown when a file is not a backup made by this app.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// One saved Firestore document: its id and its fields.
class BackupDoc {
  const BackupDoc(this.id, this.data);
  final String id;
  final Map<String, dynamic> data;
}

/// The content of a backup file, read back into memory.
class BackupFile {
  const BackupFile({required this.createdAt, required this.collections});

  final DateTime createdAt;
  final Map<String, List<BackupDoc>> collections;

  List<BackupDoc> of(String collection) => collections[collection] ?? const [];
  int count(String collection) => of(collection).length;
  int get total => collections.values.fold(0, (sum, list) => sum + list.length);
}

/// Turns the owner's data into a JSON text and back (plain Dart, easy to test).
class BackupCodec {
  static const int version = 1;
  static const String appName = 'Vehic-Alaga Log';

  /// The Firestore collections that are saved. `vehicles` must come first.
  static const List<String> collections = [
    'vehicles',
    'service_records',
    'reminder_rules',
    'fuel_logs',
    'check_sessions',
    'documents',
    'choices', // the owner's own dropdown lists
  ];

  // A date is written as {"$ts": milliseconds} so it can come back exactly.
  static const String _timestampKey = r'$ts';

  static String encode(
    Map<String, List<BackupDoc>> data, {
    required DateTime createdAt,
  }) {
    final out = <String, dynamic>{
      'app': appName,
      'version': version,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'collections': {
        for (final name in collections)
          name: [
            for (final doc in data[name] ?? const <BackupDoc>[])
              {'id': doc.id, 'data': _encodeValue(doc.data)},
          ],
      },
    };
    return jsonEncode(out);
  }

  static BackupFile decode(String text) {
    const damaged = BackupFormatException(
        'This backup file is damaged or incomplete, so it cannot be restored.');

    dynamic root;
    try {
      root = jsonDecode(text.startsWith('\uFEFF') ? text.substring(1) : text);
    } on FormatException {
      throw const BackupFormatException(
          'This is not a backup file. Choose a .json backup made by this app.');
    }

    if (root is! Map || root['app'] != appName) {
      throw const BackupFormatException(
          'This file was not made by Vehic-Alaga Log.');
    }
    final fileVersion = root['version'];
    if (fileVersion is! num || fileVersion.toInt() > version) {
      throw const BackupFormatException(
          'This backup was made by a newer version of the app. Update the app first.');
    }
    final raw = root['collections'];
    if (raw is! Map) throw damaged;

    final result = <String, List<BackupDoc>>{};
    for (final name in collections) {
      final list = raw[name];
      if (list == null) {
        result[name] = const [];
        continue;
      }
      if (list is! List) throw damaged;
      final docs = <BackupDoc>[];
      for (final item in list) {
        if (item is! Map || item['id'] is! String || item['data'] is! Map) {
          throw damaged;
        }
        docs.add(BackupDoc(
          item['id'] as String,
          Map<String, dynamic>.from(_decodeValue(item['data']) as Map),
        ));
      }
      result[name] = docs;
    }

    final created = root['createdAt'];
    return BackupFile(
      createdAt: (created is String ? DateTime.tryParse(created) : null)
              ?.toLocal() ??
          DateTime.now(),
      collections: result,
    );
  }

  static dynamic _encodeValue(dynamic value) {
    if (value is Timestamp) return {_timestampKey: value.millisecondsSinceEpoch};
    if (value is Map) {
      return {for (final e in value.entries) e.key.toString(): _encodeValue(e.value)};
    }
    if (value is Iterable) return [for (final x in value) _encodeValue(x)];
    if (value == null || value is String || value is num || value is bool) {
      return value;
    }
    return value.toString();
  }

  static dynamic _decodeValue(dynamic value) {
    if (value is Map) {
      if (value.length == 1 && value[_timestampKey] is num) {
        return Timestamp.fromMillisecondsSinceEpoch(
            (value[_timestampKey] as num).toInt());
      }
      return {for (final e in value.entries) e.key.toString(): _decodeValue(e.value)};
    }
    if (value is List) return [for (final x in value) _decodeValue(x)];
    return value;
  }
}

/// One document to write when a backup is restored.
class RestoreWrite {
  const RestoreWrite(this.collection, this.id, this.data);
  final String collection;
  final String id;
  final Map<String, dynamic> data;
}

class RestorePlan {
  const RestorePlan(this.writes, this.counts, this.skipped,
      [this.duplicates = 0]);
  final List<RestoreWrite> writes;
  final Map<String, int> counts; // documents added per collection
  final int skipped; // records whose vehicle is not in the file
  final int duplicates; // records that were already saved, so not added again
}

/// Works out what to write when a backup is restored. A record that is
/// already saved in the account is left alone, so restoring the same file
/// twice adds nothing the second time. A new vehicle gets a new id, and its
/// records are linked to that id, so a restore never overwrites anything.
class RestorePlanner {
  /// [existing] is what the account already has (see BackupService.read).
  static RestorePlan plan(
    BackupFile file, {
    required String uid,
    required String Function(String collection) newId,
    Map<String, List<BackupDoc>> existing = const {},
  }) {
    final writes = <RestoreWrite>[];
    final counts = <String, int>{};
    final vehicleIds = <String, String>{};
    var skipped = 0;
    var duplicates = 0;

    // A vehicle that is already saved keeps its own id.
    final known = <String, String>{
      for (final v in existing['vehicles'] ?? const <BackupDoc>[])
        _vehicleKey(v.data): v.id,
    };
    var added = 0;
    for (final doc in file.of('vehicles')) {
      final key = _vehicleKey(doc.data);
      final saved = known[key];
      if (saved != null) {
        vehicleIds[doc.id] = saved;
        duplicates++;
        continue;
      }
      final id = newId('vehicles');
      vehicleIds[doc.id] = id;
      known[key] = id;
      writes.add(RestoreWrite('vehicles', id, {...doc.data, 'userId': uid}));
      added++;
    }
    counts['vehicles'] = added;

    final have = <String>{
      for (final name in BackupCodec.collections)
        if (name != 'vehicles' && name != 'choices')
          for (final d in existing[name] ?? const <BackupDoc>[])
            _recordKey(name, d.data, '${d.data['vehicleId'] ?? ''}'),
    };

    for (final name in BackupCodec.collections) {
      if (name == 'vehicles' || name == 'choices') continue;
      var written = 0;
      for (final doc in file.of(name)) {
        // The driver license belongs to the owner, not to a vehicle.
        final isLicense = name == 'documents' && doc.data['type'] == 'License';
        final newVehicle = isLicense ? '' : vehicleIds[doc.data['vehicleId']];
        if (newVehicle == null) {
          skipped++;
          continue;
        }
        if (!have.add(_recordKey(name, doc.data, newVehicle))) {
          duplicates++;
          continue;
        }
        writes.add(RestoreWrite(name, newId(name), {
          ...doc.data,
          'vehicleId': newVehicle,
          'userId': uid,
        }));
        written++;
      }
      counts[name] = written;
    }

    // Dropdown lists are merged: saved items stay, missing ones are added.
    // In a backup the id has no user id in front, so any account can use it.
    final lists = <String, List<dynamic>>{
      for (final d in existing['choices'] ?? const <BackupDoc>[])
        d.id: d.data['items'] as List? ?? const [],
    };
    var changedLists = 0;
    for (final doc in file.of('choices')) {
      final saved = lists[doc.id];
      final items = [...?saved];
      final seen = {for (final x in items) _part(x)};
      for (final x in doc.data['items'] as List? ?? const []) {
        if (seen.add(_part(x))) items.add(x);
      }
      if (saved != null && items.length == saved.length) continue;
      writes.add(RestoreWrite(
          'choices', '${uid}_${doc.id}', {'items': items, 'userId': uid}));
      lists[doc.id] = items;
      changedLists++;
    }
    counts['choices'] = changedLists;
    return RestorePlan(writes, counts, skipped, duplicates);
  }

  /// One value as text, so 450 and 450.0 and "Oil " and "oil" match.
  static String _part(Object? v) {
    if (v is Timestamp) return '${v.millisecondsSinceEpoch}';
    if (v is num) return v.toDouble().toString();
    return (v ?? '').toString().trim().toLowerCase();
  }

  /// A vehicle is the same when type, name, plate and year are the same.
  static String _vehicleKey(Map<String, dynamic> data) => [
        for (final f in const ['type', 'vehic_name', 'plate', 'year'])
          _part(data[f]),
      ].join('|');

  /// A record is the same when its vehicle and its main details are the same.
  static String _recordKey(
      String collection, Map<String, dynamic> data, String vehicleId) {
    const fields = {
      'service_records': ['serviceName', 'date', 'odometer', 'cost'],
      'fuel_logs': ['date', 'odometer', 'liters', 'totalCost'],
      'check_sessions': ['checklist', 'date'],
      'reminder_rules': ['serviceName'],
      'documents': ['type', 'title', 'expiresOn'],
    };
    return [
      collection,
      vehicleId,
      for (final f in fields[collection] ?? const <String>[]) _part(data[f]),
    ].join('|');
  }
}
