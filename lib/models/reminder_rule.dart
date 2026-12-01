import 'package:cloud_firestore/cloud_firestore.dart';

/// MODEL: one reminder rule of a vehicle, for example engine oil every
/// 3,000 km or 6 months (one Firestore document in `reminder_rules`).
class ReminderRule {
  const ReminderRule({
    this.id,
    required this.vehicleId,
    required this.serviceName,
    this.intervalKm,
    this.intervalMonths,
    this.enabled = true,
  });

  final String? id;
  final String vehicleId;
  final String serviceName; // matches ServiceRecord.serviceName
  final int? intervalKm;
  final int? intervalMonths;
  final bool enabled;

  factory ReminderRule.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return ReminderRule(
      id: doc.id,
      vehicleId: (data['vehicleId'] as String?) ?? '',
      serviceName: (data['serviceName'] as String?) ?? '',
      intervalKm: (data['intervalKm'] as num?)?.toInt(),
      intervalMonths: (data['intervalMonths'] as num?)?.toInt(),
      enabled: data['enabled'] != false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'vehicleId': vehicleId,
      'serviceName': serviceName,
      'intervalKm': intervalKm,
      'intervalMonths': intervalMonths,
      'enabled': enabled,
    };
  }

  ReminderRule copyWith({bool? enabled}) {
    return ReminderRule(
      id: id,
      vehicleId: vehicleId,
      serviceName: serviceName,
      intervalKm: intervalKm,
      intervalMonths: intervalMonths,
      enabled: enabled ?? this.enabled,
    );
  }
}
