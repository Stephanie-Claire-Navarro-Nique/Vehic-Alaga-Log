// Plain Dart (no Flutter code): document types and expiry status.

enum DocStatus { ok, soon, expired }

class DocumentTypes {
  static const String registration = 'Registration';
  static const String insurance = 'Insurance';
  static const String license = 'License';
  static const String emission = 'Emission';
  static const String other = 'Other';

  static const List<String> all = [
    registration,
    insurance,
    license,
    emission,
    other,
  ];

  /// A ready-made title for each type ("Other" has none).
  static String defaultTitle(String type) {
    switch (type) {
      case registration:
        return 'Registration';
      case insurance:
        return 'Insurance';
      case license:
        return 'Driver license';
      case emission:
        return 'Emission test';
      default:
        return '';
    }
  }
}

class DocumentStatus {
  const DocumentStatus(this.status, this.daysLeft);

  final DocStatus status;

  /// Days until the expiry date. Negative once the document has expired.
  final int daysLeft;

  /// Short text for a chip, for example "21 days" or "Expired".
  String get chipText {
    if (status == DocStatus.expired) return 'Expired';
    if (daysLeft == 0) return 'Today';
    if (daysLeft == 1) return '1 day';
    return '$daysLeft days';
  }

  /// Full sentence, for example "21 days left" or "Expired 3 days ago".
  String get longText {
    if (status == DocStatus.expired) {
      return daysLeft == -1
          ? 'Expired yesterday'
          : 'Expired ${-daysLeft} days ago';
    }
    if (daysLeft == 0) return 'Expires today';
    if (daysLeft == 1) return '1 day left';
    return '$daysLeft days left';
  }
}

/// Works out how close a document is to its expiry date.
/// A document is "soon" from [soonDays] days before the date (and on the day).
DocumentStatus documentStatus({
  required DateTime expiresOn,
  required DateTime today,
  int soonDays = 30,
}) {
  final days = DateTime.utc(expiresOn.year, expiresOn.month, expiresOn.day)
      .difference(DateTime.utc(today.year, today.month, today.day))
      .inDays;
  if (days < 0) return DocumentStatus(DocStatus.expired, days);
  if (days <= soonDays) return DocumentStatus(DocStatus.soon, days);
  return DocumentStatus(DocStatus.ok, days);
}
