import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/backup_codec.dart';

void main() {
  final day = Timestamp.fromDate(DateTime(2026, 10, 12));

  Map<String, dynamic> vehicle({
    String name = 'Click 150',
    String plate = 'ABC 1234',
    int year = 2023,
  }) =>
      {
        'type': 'Motorcycle',
        'vehic_name': name,
        'plate': plate,
        'year': year,
        'odometer': 20900,
      };

  Map<String, dynamic> service({
    String vehicleId = 'v1',
    String name = 'Engine oil',
    Timestamp? date,
    num odometer = 18200,
    num cost = 450,
  }) =>
      {
        'vehicleId': vehicleId,
        'serviceName': name,
        'date': date ?? day,
        'odometer': odometer,
        'cost': cost,
      };

  BackupFile file({
    List<BackupDoc> vehicles = const [],
    List<BackupDoc> services = const [],
    List<BackupDoc> documents = const [],
  }) =>
      BackupFile(createdAt: DateTime(2026, 12, 1), collections: {
        'vehicles': vehicles,
        'service_records': services,
        'documents': documents,
      });

  RestorePlan plan(BackupFile f, {Map<String, List<BackupDoc>> existing = const {}}) {
    var n = 0;
    return RestorePlanner.plan(f,
        uid: 'U', newId: (c) => '$c-${++n}', existing: existing);
  }

  /// What an account holds after the writes of a plan (as BackupService.read
  /// would return it): same data, no userId.
  Map<String, List<BackupDoc>> saved(RestorePlan p) {
    final out = <String, List<BackupDoc>>{};
    for (final w in p.writes) {
      out.putIfAbsent(w.collection, () => []).add(
          BackupDoc(w.id, {...w.data}..remove('userId')));
    }
    return out;
  }

  final full = file(
    vehicles: [BackupDoc('v1', vehicle())],
    services: [
      BackupDoc('s1', service()),
      BackupDoc('s2', service(name: 'Spark plug', odometer: 19900, cost: 600)),
    ],
  );

  test('restoring into an empty account adds everything', () {
    final p = plan(full);
    expect(p.counts['vehicles'], 1);
    expect(p.counts['service_records'], 2);
    expect(p.writes, hasLength(3));
    expect(p.duplicates, 0);
  });

  test('restoring the same file again adds nothing', () {
    final first = plan(full);
    final second = plan(full, existing: saved(first));
    expect(second.writes, isEmpty);
    expect(second.counts['vehicles'], 0);
    expect(second.counts['service_records'], 0);
    expect(second.duplicates, 3);
  });

  test('a new service for a saved vehicle is added to that same vehicle', () {
    final first = plan(full);
    final more = file(
      vehicles: [BackupDoc('v1', vehicle())],
      services: [
        BackupDoc('s1', service()),
        BackupDoc('s3', service(name: 'Tire check', odometer: 20500, cost: 80)),
      ],
    );
    final second = plan(more, existing: saved(first));
    expect(second.writes, hasLength(1));
    final w = second.writes.single;
    expect(w.collection, 'service_records');
    expect(w.data['serviceName'], 'Tire check');
    // linked to the vehicle that was already saved, not to a new one
    expect(w.data['vehicleId'], 'vehicles-1');
    expect(second.counts['vehicles'], 0);
  });

  test('the same name with a different plate is a different vehicle', () {
    final first = plan(full);
    final other = file(vehicles: [BackupDoc('v9', vehicle(plate: 'XYZ 999'))]);
    final second = plan(other, existing: saved(first));
    expect(second.counts['vehicles'], 1);
    expect(second.duplicates, 0);
  });

  test('capital letters and spaces do not make a vehicle different', () {
    final first = plan(full);
    final same = file(
        vehicles: [BackupDoc('v1', vehicle(name: ' click 150 ', plate: 'abc 1234'))]);
    final second = plan(same, existing: saved(first));
    expect(second.writes, isEmpty);
    expect(second.duplicates, 1);
  });

  test('the same service on another date is a different record', () {
    final first = plan(full);
    final later = file(
      vehicles: [BackupDoc('v1', vehicle())],
      services: [
        BackupDoc('s5',
            service(date: Timestamp.fromDate(DateTime(2026, 11, 20)))),
      ],
    );
    final second = plan(later, existing: saved(first));
    expect(second.counts['service_records'], 1);
  });

  test('450 and 450.0 are the same cost', () {
    final first = plan(full);
    final again = file(
      vehicles: [BackupDoc('v1', vehicle())],
      services: [BackupDoc('s1', service(cost: 450.0))],
    );
    final second = plan(again, existing: saved(first));
    expect(second.counts['service_records'], 0);
    expect(second.duplicates, 2); // the vehicle and the service
  });

  test('a record repeated inside the file is added once', () {
    final twice = file(
      vehicles: [BackupDoc('v1', vehicle()), BackupDoc('v2', vehicle())],
      services: [BackupDoc('s1', service()), BackupDoc('s2', service())],
    );
    final p = plan(twice);
    expect(p.counts['vehicles'], 1);
    expect(p.counts['service_records'], 1);
    expect(p.duplicates, 2);
  });

  test('the driver license is added once and has no vehicle', () {
    final license = {
      'vehicleId': '',
      'type': 'License',
      'title': 'Driver license',
      'expiresOn': day,
    };
    final f = file(documents: [BackupDoc('d1', license)]);
    final first = plan(f);
    expect(first.counts['documents'], 1);
    expect(first.writes.single.data['vehicleId'], '');

    final second = plan(f, existing: saved(first));
    expect(second.writes, isEmpty);
    expect(second.duplicates, 1);
  });

  test('records whose vehicle is not in the file are still skipped', () {
    final orphan = file(services: [BackupDoc('s1', service(vehicleId: 'gone'))]);
    final p = plan(orphan);
    expect(p.skipped, 1);
    expect(p.writes, isEmpty);
  });

  test('dropdown lists are merged and not added twice', () {
    final backup = BackupFile(createdAt: DateTime(2026, 12, 1), collections: {
      'choices': [
        BackupDoc('make_Motorcycle', {
          'items': ['Honda', 'Rusi'],
        }),
      ],
    });

    final empty = plan(backup);
    expect(empty.writes.single.id, 'U_make_Motorcycle');
    expect(empty.writes.single.data['items'], ['Honda', 'Rusi']);

    final merged = plan(backup, existing: {
      'choices': [
        BackupDoc('make_Motorcycle', {
          'items': ['honda', 'Yamaha'],
        }),
      ],
    });
    expect(merged.writes.single.data['items'], ['honda', 'Yamaha', 'Rusi']);

    final again = plan(backup, existing: {
      'choices': [
        BackupDoc('make_Motorcycle', {
          'items': ['Honda', 'Rusi'],
        }),
      ],
    });
    expect(again.writes, isEmpty);
    expect(again.counts['choices'], 0);
  });
}
