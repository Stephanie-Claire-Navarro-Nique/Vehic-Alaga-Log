import 'package:cloud_firestore/cloud_firestore.dart';

enum CheckStatus { unchecked, ok, problem }

/// One line of a checklist (for example "B · Battery") with its result.
class CheckItem {
  const CheckItem({
    required this.code,
    required this.label,
    this.status = CheckStatus.unchecked,
    this.note = '',
    this.fixed = false,
    this.imageUrl,
  });

  final String code; // one letter, for example B
  final String label; // for example Battery
  final CheckStatus status;
  final String note; // what is wrong (for a problem)
  final bool fixed; // a problem that was marked fixed
  final String? imageUrl; // photo of the problem (Cloudinary link), optional

  bool get hasImage => imageUrl != null && imageUrl!.isNotEmpty;

  bool get isOpenProblem => status == CheckStatus.problem && !fixed;

  CheckItem copyWith({CheckStatus? status, String? note, bool? fixed}) {
    return CheckItem(
      code: code,
      label: label,
      status: status ?? this.status,
      note: note ?? this.note,
      fixed: fixed ?? this.fixed,
      imageUrl: imageUrl,
    );
  }

  factory CheckItem.fromMap(Map<String, dynamic> map) {
    final raw = map['status'] as String?;
    return CheckItem(
      code: (map['code'] as String?) ?? '',
      label: (map['label'] as String?) ?? '',
      status: CheckStatus.values.firstWhere(
        (s) => s.name == raw,
        orElse: () => CheckStatus.unchecked,
      ),
      note: (map['note'] as String?) ?? '',
      fixed: map['fixed'] == true,
      imageUrl: ((map['imageUrl'] as String?) ?? '').isEmpty
          ? null
          : map['imageUrl'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'code': code,
        'label': label,
        'status': status.name,
        'note': note,
        'fixed': fixed,
        'imageUrl': imageUrl,
      };
}

/// MODEL: one pre-trip check done on a vehicle (one Firestore document in
/// `check_sessions`).
class CheckSession {
  const CheckSession({
    this.id,
    required this.vehicleId,
    required this.checklist,
    required this.date,
    required this.items,
  });

  final String? id;
  final String vehicleId;
  final String checklist; // BLOWBAGETS, POWDER, BLOW or ABC
  final DateTime date;
  final List<CheckItem> items;

  int get problemCount =>
      items.where((i) => i.status == CheckStatus.problem).length;
  int get openProblemCount => items.where((i) => i.isOpenProblem).length;
  int get checkedCount =>
      items.where((i) => i.status != CheckStatus.unchecked).length;

  CheckSession copyWith({List<CheckItem>? items}) {
    return CheckSession(
      id: id,
      vehicleId: vehicleId,
      checklist: checklist,
      date: date,
      items: items ?? this.items,
    );
  }

  factory CheckSession.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final rawDate = data['date'];
    final rawItems = data['items'];
    return CheckSession(
      id: doc.id,
      vehicleId: (data['vehicleId'] as String?) ?? '',
      checklist: (data['checklist'] as String?) ?? '',
      date: rawDate is Timestamp ? rawDate.toDate() : DateTime.now(),
      items: rawItems is List
          ? [
              for (final e in rawItems)
                if (e is Map) CheckItem.fromMap(Map<String, dynamic>.from(e)),
            ]
          : <CheckItem>[],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'vehicleId': vehicleId,
      'checklist': checklist,
      'date': Timestamp.fromDate(date),
      'items': [for (final i in items) i.toMap()],
    };
  }
}
