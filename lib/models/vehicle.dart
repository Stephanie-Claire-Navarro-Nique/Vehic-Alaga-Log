import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/app_constants.dart';
import '../utils/formatters.dart';

/// MODEL: one vehicle (one Firestore document in `vehicles`).
class Vehicle {
  const Vehicle({
    this.id,
    required this.type,
    required this.nickname,
    this.make = '',
    this.model = '',
    this.year,
    this.plate = '',
    this.odometer = 0,
    this.isArchived = false,
  });

  final String? id;
  final String type; // Motorcycle, Car, Bicycle or Other
  final String nickname;
  final String make;
  final String model;
  final int? year;
  final String plate;
  final int odometer; // latest known reading, in km
  final bool isArchived;

  /// A bicycle has no odometer, so its reminders use time only.
  bool get usesOdometer => type != AppConstants.typeBicycle;

  String get subtitle =>
      usesOdometer ? '$type · ${Formatters.km(odometer)}' : type;

  factory Vehicle.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return Vehicle(
      id: doc.id,
      type: (data['type'] as String?) ?? AppConstants.typeOther,
      nickname: (data['vehic_name'] as String?) ??
          (data['name'] as String?) ??
          (data['nickname'] as String?) ??
          '',
      make: (data['make'] as String?) ?? '',
      model: (data['model'] as String?) ?? '',
      year: (data['year'] as num?)?.toInt(),
      plate: (data['plate'] as String?) ?? '',
      odometer: (data['odometer'] as num?)?.toInt() ?? 0,
      isArchived: data['isArchived'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type,
      'vehic_name': nickname,
      'make': make,
      'model': model,
      'year': year,
      'plate': plate,
      'odometer': odometer,
      'isArchived': isArchived,
    };
  }
}
