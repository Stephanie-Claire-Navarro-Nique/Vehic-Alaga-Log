import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/backup_codec.dart';

void main() {
  group('BackupCodec', () {
    test('a backup can be written and read back without losing anything', () {
      final date = Timestamp.fromDate(DateTime(2026, 10, 12));
      final data = <String, List<BackupDoc>>{
        'vehicles': [
          BackupDoc('v1', {
            'vehic_name': 'Click 150',
            'type': 'Motorcycle',
            'odometer': 20800,
            'isArchived': false,
          }),
        ],
        'service_records': [
          BackupDoc('s1', {
            'vehicleId': 'v1',
            'serviceName': 'Oil, change "5W-40"',
            'date': date,
            'cost': 450.5,
            'odometer': null,
          }),
        ],
        'check_sessions': [
          BackupDoc('c1', {
            'vehicleId': 'v1',
            'checklist': 'BLOW',
            'items': [
              {'code': 'B', 'label': 'Battery', 'status': 'ok', 'fixed': false},
            ],
          }),
        ],
      };

      final text = BackupCodec.encode(data, createdAt: DateTime(2026, 12, 1));
      final file = BackupCodec.decode(text);

      expect(file.total, 3);
      expect(file.count('vehicles'), 1);
      expect(file.of('fuel_logs'), isEmpty);

      final service = file.of('service_records').single;
      expect(service.id, 's1');
      expect(service.data['serviceName'], 'Oil, change "5W-40"');
      expect(service.data['cost'], 450.5);
      expect(service.data['odometer'], isNull);
      expect(service.data['date'], isA<Timestamp>());
      expect((service.data['date'] as Timestamp).millisecondsSinceEpoch,
          date.millisecondsSinceEpoch);

      final items = file.of('check_sessions').single.data['items'] as List;
      expect((items.first as Map)['label'], 'Battery');
    });

    test('a file that is not JSON is rejected', () {
      expect(() => BackupCodec.decode('not json'),
          throwsA(isA<BackupFormatException>()));
    });

    test('a file made by another app is rejected', () {
      expect(
        () => BackupCodec.decode(
            '{"app":"Other","version":1,"collections":{}}'),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('a backup from a newer version is rejected', () {
      expect(
        () => BackupCodec.decode(
            '{"app":"Vehic-Alaga Log","version":99,"collections":{}}'),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('a damaged backup is rejected', () {
      expect(
        () => BackupCodec.decode(
            '{"app":"Vehic-Alaga Log","version":1,"collections":{"vehicles":"oops"}}'),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('an empty but valid backup has no data', () {
      final file = BackupCodec.decode(
          '{"app":"Vehic-Alaga Log","version":1,"collections":{}}');
      expect(file.total, 0);
    });
  });

  group('RestorePlanner', () {
    test('records are linked to the new vehicle ids and orphans are skipped',
        () {
      final file = BackupFile(
        createdAt: DateTime(2026, 12, 1),
        collections: {
          'vehicles': [
            BackupDoc('v1', {'vehic_name': 'A'}),
            BackupDoc('v2', {'vehic_name': 'B'}),
          ],
          'service_records': [
            BackupDoc('s1', {'vehicleId': 'v2', 'serviceName': 'Oil'}),
            BackupDoc('s2', {'vehicleId': 'gone', 'serviceName': 'Other'}),
          ],
        },
      );

      var n = 0;
      final plan = RestorePlanner.plan(
        file,
        uid: 'U',
        newId: (collection) => '$collection-${++n}',
      );

      expect(plan.counts['vehicles'], 2);
      expect(plan.counts['service_records'], 1);
      expect(plan.skipped, 1);

      final vehicles =
          plan.writes.where((w) => w.collection == 'vehicles').toList();
      expect(vehicles.map((w) => w.id), ['vehicles-1', 'vehicles-2']);
      expect(vehicles.every((w) => w.data['userId'] == 'U'), isTrue);

      final service =
          plan.writes.singleWhere((w) => w.collection == 'service_records');
      expect(service.data['vehicleId'], 'vehicles-2');
      expect(service.data['userId'], 'U');
      expect(service.data['serviceName'], 'Oil');
    });
  });
}
