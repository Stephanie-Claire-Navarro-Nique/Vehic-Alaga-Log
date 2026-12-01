import 'package:cloud_firestore/cloud_firestore.dart';

/// MODEL: one fill-up of a vehicle (one Firestore document in `fuel_logs`).
class FuelLog {
  const FuelLog({
    this.id,
    required this.vehicleId,
    required this.date,
    required this.odometer,
    required this.liters,
    required this.pricePerLiter,
    required this.totalCost,
    this.fullTank = true,
    this.imageUrl,
  });

  final String? id;
  final String vehicleId;
  final DateTime date;
  final int odometer; // reading at the pump, in km
  final double liters;
  final double pricePerLiter;
  final double totalCost;
  final bool fullTank; // km/L is worked out between two full tanks
  final String? imageUrl; // receipt or pump photo from Cloudinary, optional

  bool get hasImage => imageUrl != null && imageUrl!.isNotEmpty;

  factory FuelLog.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final rawDate = data['date'];
    final rawImage = data['imageUrl'] as String?;
    return FuelLog(
      id: doc.id,
      vehicleId: (data['vehicleId'] as String?) ?? '',
      date: rawDate is Timestamp ? rawDate.toDate() : DateTime.now(),
      odometer: (data['odometer'] as num?)?.toInt() ?? 0,
      liters: (data['liters'] as num?)?.toDouble() ?? 0,
      pricePerLiter: (data['pricePerLiter'] as num?)?.toDouble() ?? 0,
      totalCost: (data['totalCost'] as num?)?.toDouble() ?? 0,
      fullTank: data['fullTank'] != false,
      imageUrl: (rawImage == null || rawImage.isEmpty) ? null : rawImage,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'vehicleId': vehicleId,
      'date': Timestamp.fromDate(date),
      'odometer': odometer,
      'liters': liters,
      'pricePerLiter': pricePerLiter,
      'totalCost': totalCost,
      'fullTank': fullTank,
      'imageUrl': imageUrl,
    };
  }
}
