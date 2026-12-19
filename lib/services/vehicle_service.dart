import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../logic/document_status.dart';
import '../models/vehicle.dart';
import '../utils/app_constants.dart';
import '../utils/app_exception.dart';
import '../utils/firestore_guard.dart';

/// Cloud Firestore calls for the `vehicles` collection.
/// Every document carries the `userId` of its owner.
class VehicleService {
  VehicleService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection(AppConstants.vehiclesCollection);

  /// The id of the logged-in owner. Saved as `userId` on every document.
  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AppException('Please log in again.');
    }
    return user.uid;
  }

  Stream<List<Vehicle>> watchVehicles() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(<Vehicle>[]);
    return _collection
        .where('userId', isEqualTo: uid)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(Vehicle.fromDoc).toList());
  }

  /// Creates the vehicle and copies the starter reminder rules of its type
  /// into `reminder_rules`, in one batch.
  Future<bool> create(Vehicle vehicle) {
    return guardWrite(() {
      final uid = _uid;
      final batch = _db.batch();
      final vehicleRef = _collection.doc();
      batch.set(vehicleRef, {
        ...vehicle.toMap(),
        'userId': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      for (final t in AppConstants.templatesFor(vehicle.type)) {
        batch.set(_db.collection(AppConstants.rulesCollection).doc(), {
          'userId': uid,
          'vehicleId': vehicleRef.id,
          'serviceName': t.name,
          'intervalKm': t.km,
          'intervalMonths': t.months,
          'enabled': true,
        });
      }
      return batch.commit();
    });
  }

  Future<bool> update(Vehicle vehicle) {
    return guardWrite(() => _collection.doc(vehicle.id).update(vehicle.toMap()));
  }

  Future<bool> updateCheckItems(String id, List<String> items) {
    return guardWrite(() => _collection.doc(id).update({'checkItems': items}));
  }

  Future<bool> updateChecklists(String id, List<String> names) {
    return guardWrite(() => _collection.doc(id).update({'checklists': names}));
  }

  Future<bool> setArchived(String id, bool archived) {
    return guardWrite(() => _collection.doc(id).update({'isArchived': archived}));
  }

  Future<bool> updateOdometer(String id, int km) {
    return guardWrite(() => _collection.doc(id).update({'odometer': km}));
  }

  /// The odometer was replaced or rolled over: the new number becomes the
  /// baseline, and the day and a note are kept on the vehicle.
  Future<bool> resetOdometer(String id, int km, String note) {
    return guardWrite(() => _collection.doc(id).update({
          'odometer': km,
          'odometerResetAt': Timestamp.now(),
          'odometerResetNote': note,
        }));
  }

  /// How many records of each collection belong to this vehicle.
  Future<Map<String, int>> countRelated(String vehicleId) async {
    final counts = <String, int>{};
    final uid = _uid;
    for (final name in AppConstants.vehicleChildCollections) {
      final snapshot = await _db
          .collection(name)
          .where('userId', isEqualTo: uid)
          .where('vehicleId', isEqualTo: vehicleId)
          .count()
          .get();
      var count = snapshot.count ?? 0;
      if (name == 'documents') {
        // Licenses saved under a vehicle by the older version are kept.
        final licenses = await _db
            .collection(name)
            .where('userId', isEqualTo: uid)
            .where('vehicleId', isEqualTo: vehicleId)
            .where('type', isEqualTo: DocumentTypes.license)
            .count()
            .get();
        count -= licenses.count ?? 0;
      }
      counts[name] = count;
    }
    return counts;
  }

  /// Deletes the vehicle and every record that belongs to it.
  Future<bool> deletePermanently(String vehicleId) {
    return guardWrite(() async {
      final uid = _uid;
      for (final name in AppConstants.vehicleChildCollections) {
        final snapshot = await _db
            .collection(name)
            .where('userId', isEqualTo: uid)
            .where('vehicleId', isEqualTo: vehicleId)
            .get();
        final docs = snapshot.docs
            .where((d) =>
                name != 'documents' ||
                d.data()['type'] != DocumentTypes.license)
            .toList();
        for (var i = 0; i < docs.length; i += 400) {
          final batch = _db.batch();
          for (final doc in docs.skip(i).take(400)) {
            batch.delete(doc.reference);
          }
          await batch.commit();
        }
      }
      await _collection.doc(vehicleId).delete();
      return null;
    });
  }
}
