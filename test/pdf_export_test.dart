import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/backup_codec.dart';
import 'package:vehic_alaga_log/logic/pdf_export.dart';

void main() {
  test('clean keeps Latin-1 text and replaces other characters', () {
    expect(PdfExport.clean('Oil change'), 'Oil change');
    expect(PdfExport.clean('two\nlines'), 'two lines');
    expect(PdfExport.clean('ok \u{1F697}'), 'ok ?');
    expect(PdfExport.clean(null), '');
  });

  test('the services PDF is a real PDF file', () async {
    final bytes = await PdfExport.report([PdfExport.services(
      [
        BackupDoc('s1', {
          'vehicleId': 'v1',
          'serviceName': 'Oil, filter',
          'date': Timestamp.fromDate(DateTime(2026, 10, 12)),
          'odometer': 20800,
          'cost': 450,
          'shop': 'DIY',
          'note': '',
        }),
      ],
      {'v1': 'Click 150'},
    )], createdAt: DateTime(2026, 12, 6));
    expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
  });

  test('the fuel PDF works even with no entries', () async {
    final bytes = await PdfExport.report([PdfExport.fuel(const [], const {})]);
    expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
  });
}
