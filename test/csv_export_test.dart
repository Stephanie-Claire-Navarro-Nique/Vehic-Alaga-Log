import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/backup_codec.dart';
import 'package:vehic_alaga_log/logic/csv_export.dart';

void main() {
  test('cell quotes commas, quotes and new lines', () {
    expect(CsvExport.cell('plain'), 'plain');
    expect(CsvExport.cell('a,b'), '"a,b"');
    expect(CsvExport.cell('say "hi"'), '"say ""hi"""');
    expect(CsvExport.cell('two\nlines'), '"two\nlines"');
    expect(CsvExport.cell(null), '');
  });

  test('vehicle names are read from the vehicles', () {
    final names = CsvExport.vehicleNames([
      BackupDoc('v1', {'vehic_name': 'Click 150'}),
    ]);
    expect(names['v1'], 'Click 150');
  });

  test('the services CSV has a header and the newest service first', () {
    final names = {'v1': 'Click 150'};
    final csv = CsvExport.services([
      BackupDoc('s2', {
        'vehicleId': 'v1',
        'serviceName': 'Chain clean',
        'date': Timestamp.fromDate(DateTime(2026, 1, 5)),
        'cost': 100,
        'shop': '',
        'note': '',
      }),
      BackupDoc('s1', {
        'vehicleId': 'v1',
        'serviceName': 'Oil, filter',
        'date': Timestamp.fromDate(DateTime(2026, 10, 12)),
        'odometer': 20800,
        'cost': 450,
        'shop': 'DIY',
        'note': '',
      }),
    ], names);

    final lines = csv.replaceFirst('\uFEFF', '').trim().split('\n');
    expect(lines.first, 'Vehicle,Date,Service,Odometer (km),Cost,Shop,Note');
    expect(lines[1], 'Click 150,2026-10-12,"Oil, filter",20800,450.00,DIY,');
    expect(lines[2], startsWith('Click 150,2026-01-05,Chain clean,,100.00'));
  });

  test('the fuel CSV shows Yes or No for the full tank', () {
    final csv = CsvExport.fuel([
      BackupDoc('f1', {
        'vehicleId': 'v1',
        'date': Timestamp.fromDate(DateTime(2026, 10, 12)),
        'odometer': 1000,
        'liters': 8.5,
        'pricePerLiter': 60,
        'totalCost': 510,
        'fullTank': false,
      }),
    ], {'v1': 'Click 150'});

    final lines = csv.replaceFirst('\uFEFF', '').trim().split('\n');
    expect(lines.first,
        'Vehicle,Date,Odometer (km),Liters,Price per liter,Total cost,Full tank');
    expect(lines[1], 'Click 150,2026-10-12,1000,8.5,60.00,510.00,No');
  });
}
