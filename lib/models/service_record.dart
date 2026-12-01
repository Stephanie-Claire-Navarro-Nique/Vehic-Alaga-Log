import 'package:cloud_firestore/cloud_firestore.dart';

/// MODEL: one service done on a vehicle (one Firestore document).
class ServiceRecord {
  const ServiceRecord({
    this.id,
    required this.vehicleId,
    required this.serviceName,
    required this.date,
    this.odometer,
    required this.cost,
    this.shop = '',
    this.note = '',
    this.imageUrl,
  });

  final String? id;
  final String vehicleId;
  final String serviceName;
  final DateTime date;
  final int? odometer; // optional, in km
  final double cost;
  final String shop; // empty means DIY
  final String note;
  final String? imageUrl; // photo link from Cloudinary, optional

  bool get hasImage => imageUrl != null && imageUrl!.isNotEmpty;

  bool get isDiy =>
      shop.trim().isEmpty || shop.trim().toLowerCase() == 'diy';

  factory ServiceRecord.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final rawDate = data['date'];
    final rawImage = data['imageUrl'] as String?;
    return ServiceRecord(
      id: doc.id,
      vehicleId: (data['vehicleId'] as String?) ?? '',
      serviceName: (data['serviceName'] as String?) ?? '',
      date: rawDate is Timestamp ? rawDate.toDate() : DateTime.now(),
      odometer: (data['odometer'] as num?)?.toInt(),
      cost: (data['cost'] as num?)?.toDouble() ?? 0,
      shop: (data['shop'] as String?) ?? '',
      note: (data['note'] as String?) ?? '',
      imageUrl: (rawImage == null || rawImage.isEmpty) ? null : rawImage,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'vehicleId': vehicleId,
      'serviceName': serviceName,
      'date': Timestamp.fromDate(date),
      'odometer': odometer,
      'cost': cost,
      'shop': shop,
      'note': note,
      'imageUrl': imageUrl,
    };
  }
}
