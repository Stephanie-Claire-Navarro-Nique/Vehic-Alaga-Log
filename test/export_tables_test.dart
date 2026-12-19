import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/backup_codec.dart';
import 'package:vehic_alaga_log/logic/csv_export.dart';
import 'package:vehic_alaga_log/logic/export_tables.dart';
import 'package:vehic_alaga_log/logic/pdf_export.dart';

void main() {
  final names = {'v1': 'Click 150'};

  test('the checks report counts OK and problem items', () {
    final table = ExportTables.checks([
      BackupDoc('c1', {
        'vehicleId': 'v1',
        'checklist': 'BLOWBAGETS',
        'date': Timestamp.fromDate(DateTime(2026, 12, 13)),
        'items': [
          {'label': 'Battery', 'status': 'ok'},
          {'label': 'Lights', 'status': 'problem', 'note': 'Left signal dim'},
          {'label': 'Oil', 'status': 'problem', 'note': 'Low', 'fixed': true},
          {'label': 'Water', 'status': 'unchecked'},
        ],
      }),
    ], names);

    expect(table.rows.single, [
      'Click 150',
      '2026-12-13',
      'BLOWBAGETS',
      '3 of 4',
      '1',
      '2',
      '1',
      'Lights: Left signal dim; Oil: Low (fixed)',
    ]);
    expect(table.summary, contains('1 check'));
  });

  test('the vehicles report lists make, model, year and plate', () {
    final csv = CsvExport.vehicles([
      BackupDoc('v1', {
        'vehic_name': 'Click 150',
        'type': 'Motorcycle',
        'make': 'Honda',
        'model': 'Click',
        'year': 2021,
        'plate': 'ABC 1234',
        'odometer': 20800,
        'isArchived': false,
      }),
    ]);
    final lines = csv.replaceFirst('\uFEFF', '').trim().split('\n');
    expect(lines.first,
        'Name,Type,Make / Brand,Model,Year,Plate,Odometer (km),Archived');
    expect(lines[1], 'Click 150,Motorcycle,Honda,Click,2021,ABC 1234,20800,No');
  });

  test('the documents report shows the expiry status', () {
    final table = ExportTables.documents([
      BackupDoc('d1', {
        'vehicleId': 'v1',
        'type': 'Insurance',
        'title': 'Insurance',
        'expiresOn': Timestamp.fromDate(DateTime(2026, 12, 1)),
        'note': '',
      }),
      BackupDoc('d2', {
        'vehicleId': 'v1',
        'type': 'Registration',
        'title': 'Registration',
        'expiresOn': Timestamp.fromDate(DateTime(2027, 6, 1)),
        'note': '',
      }),
    ], names, today: DateTime(2026, 12, 13));

    expect(table.rows[0][4], 'Expired'); // the earliest expiry comes first
    expect(table.rows[1][4], 'Valid');
    expect(table.summary, contains('Expired: 1'));
  });

  test('a report table becomes a real PDF', () async {
    final table = ExportTables.vehicles(const []);
    final bytes = await PdfExport.report(
        [PdfExport.table(table, const [], subtitle: 'December 2026')]);
    expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
  });
}
