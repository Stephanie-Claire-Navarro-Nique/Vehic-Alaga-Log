import 'package:cloud_firestore/cloud_firestore.dart';

/// MODEL: one paper of a vehicle, such as its registration or insurance
/// (one Firestore document in `documents`).
class VehicleDocument {
  const VehicleDocument({
    this.id,
    required this.vehicleId,
    required this.type,
    required this.title,
    required this.expiresOn,
    this.note = '',
    this.imageUrl,
  });

  final String? id;
  final String vehicleId;
  final String type; // Registration, Insurance, License, Emission or Other
  final String title;
  final DateTime expiresOn;
  final String note;
  final String? imageUrl; // photo of the paper from Cloudinary, optional

  bool get hasImage => imageUrl != null && imageUrl!.isNotEmpty;

  factory VehicleDocument.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final rawDate = data['expiresOn'];
    final rawImage = data['imageUrl'] as String?;
    return VehicleDocument(
      id: doc.id,
      vehicleId: (data['vehicleId'] as String?) ?? '',
      type: (data['type'] as String?) ?? 'Other',
      title: (data['title'] as String?) ?? '',
      expiresOn: rawDate is Timestamp ? rawDate.toDate() : DateTime.now(),
      note: (data['note'] as String?) ?? '',
      imageUrl: (rawImage == null || rawImage.isEmpty) ? null : rawImage,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'vehicleId': vehicleId,
      'type': type,
      'title': title,
      'expiresOn': Timestamp.fromDate(expiresOn),
      'note': note,
      'imageUrl': imageUrl,
    };
  }
}
