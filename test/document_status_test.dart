import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/document_status.dart';

void main() {
  final today = DateTime(2026, 10, 28);

  test('a document far from its date is OK', () {
    final info = documentStatus(expiresOn: DateTime(2027, 3, 2), today: today);
    expect(info.status, DocStatus.ok);
    expect(info.chipText, '125 days');
    expect(info.longText, '125 days left');
  });

  test('a document within 30 days is due soon', () {
    final info = documentStatus(expiresOn: DateTime(2026, 11, 18), today: today);
    expect(info.status, DocStatus.soon);
    expect(info.daysLeft, 21);
  });

  test('30 days is still soon and 31 days is OK', () {
    expect(
      documentStatus(expiresOn: DateTime(2026, 11, 27), today: today).status,
      DocStatus.soon,
    );
    expect(
      documentStatus(expiresOn: DateTime(2026, 11, 28), today: today).status,
      DocStatus.ok,
    );
  });

  test('on the day itself it is soon, not expired', () {
    final info = documentStatus(expiresOn: today, today: today);
    expect(info.status, DocStatus.soon);
    expect(info.chipText, 'Today');
    expect(info.longText, 'Expires today');
  });

  test('a past date is expired', () {
    final info = documentStatus(expiresOn: DateTime(2026, 10, 1), today: today);
    expect(info.status, DocStatus.expired);
    expect(info.chipText, 'Expired');
    expect(info.longText, 'Expired 27 days ago');
    expect(
      documentStatus(expiresOn: DateTime(2026, 10, 27), today: today).longText,
      'Expired yesterday',
    );
  });

  test('every type has a title, except Other', () {
    expect(DocumentTypes.defaultTitle(DocumentTypes.license), 'Driver license');
    expect(DocumentTypes.defaultTitle(DocumentTypes.other), '');
  });
}
