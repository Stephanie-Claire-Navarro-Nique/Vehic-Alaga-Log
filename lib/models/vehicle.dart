import 'package:cloud_firestore/cloud_firestore.dart';

import '../logic/document_status.dart';
import '../utils/app_constants.dart';
import '../utils/formatters.dart';

/// MODEL: one vehicle (one Firestore document in `vehicles`).
class Vehicle {
  const Vehicle({
    this.id,
    required this.type,
    required this.vehicName,
    this.make = '',
    this.model = '',
    this.year,
    this.plate = '',
    this.odometer = 0,
    this.isArchived = false,
    this.odometerResetAt,
    this.odometerResetNote = '',
    this.trackDistance,
    this.trackFuel,
    this.trackDocuments,
    this.trackedPapers,
    this.checkItems,
    this.checklistNames,
  });

  final String? id;
  final String type; // Motorcycle, Car, Bicycle or Other
  final String vehicName;
  final String make;
  final String model;
  final int? year;
  final String plate;
  final int odometer; // latest known reading, in km
  final bool isArchived;

  /// When the odometer was replaced or rolled over (null if never). Readings
  /// from before this day belong to the old odometer.
  final DateTime? odometerResetAt;
  final String odometerResetNote;

  // What this vehicle keeps track of. null means "by type": everything except
  // for a bicycle. A vehicle of type Other lets the owner choose.
  final bool? trackDistance;
  final bool? trackFuel;
  final bool? trackDocuments;

  /// Which papers an "Other" vehicle has, chosen by the owner. null means
  /// all of them (also for vehicles saved before this choice existed).
  final List<String>? trackedPapers;

  /// The document types that can be added to this vehicle.
  List<String> get documentTypes {
    if (!usesDocuments) return const [];
    final chosen = type == AppConstants.typeOther ? trackedPapers : null;
    if (chosen == null) return DocumentTypes.forVehicles;
    return [
      for (final t in DocumentTypes.forVehicles)
        if (t == DocumentTypes.other || chosen.contains(t)) t,
    ];
  }

  /// What an "Other" vehicle gets checked for, chosen by the owner.
  final List<String>? checkItems;

  /// The built-in checklists the owner uses. null means not chosen yet.
  final List<String>? checklistNames;

  bool get _byType => type != AppConstants.typeBicycle;

  /// No odometer means reminders use time only.
  bool get usesOdometer => trackDistance ?? _byType;

  /// Whether the Fuel tab is shown for this vehicle.
  bool get usesFuel => trackFuel ?? _byType;

  /// Whether registration, insurance and other papers apply to this vehicle.
  bool get usesDocuments => trackDocuments ?? _byType;

  String get subtitle =>
      usesOdometer ? '$type · ${Formatters.km(odometer)}' : type;

  factory Vehicle.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return Vehicle(
      id: doc.id,
      type: (data['type'] as String?) ?? AppConstants.typeOther,
      vehicName: (data['vehic_name'] as String?) ??
          (data['name'] as String?) ??
          '',
      make: (data['make'] as String?) ?? '',
      model: (data['model'] as String?) ?? '',
      year: (data['year'] as num?)?.toInt(),
      plate: (data['plate'] as String?) ?? '',
      odometer: (data['odometer'] as num?)?.toInt() ?? 0,
      isArchived: data['isArchived'] == true,
      odometerResetAt: data['odometerResetAt'] is Timestamp
          ? (data['odometerResetAt'] as Timestamp).toDate()
          : null,
      odometerResetNote: (data['odometerResetNote'] as String?) ?? '',
      trackDistance: data['usesOdometer'] as bool?,
      trackFuel: data['usesFuel'] as bool?,
      trackDocuments: data['usesDocuments'] as bool?,
      trackedPapers: (data['documentTypes'] as List?)?.cast<String>(),
      checkItems: (data['checkItems'] as List?)?.cast<String>(),
      checklistNames: (data['checklists'] as List?)?.cast<String>(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type,
      'vehic_name': vehicName,
      'make': make,
      'model': model,
      'year': year,
      'plate': plate,
      'odometer': odometer,
      'isArchived': isArchived,
      'usesOdometer': usesOdometer,
      'usesFuel': usesFuel,
      'usesDocuments': usesDocuments,
      'documentTypes': documentTypes,
      if (checkItems != null) 'checkItems': checkItems,
      if (checklistNames != null) 'checklists': checklistNames,
    };
  }
}
