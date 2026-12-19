import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Cloud Firestore calls for the owner's dropdown lists (`choices`).
/// One document per list, for example the "make" list for Motorcycle.
class ChoiceService {
  static const String collectionName = 'choices';

  CollectionReference<Map<String, dynamic>> get _collection =>
      FirebaseFirestore.instance.collection(collectionName);

  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  String _id(String kind, String scope) => '${_uid}_${kind}_$scope';

  /// READ: the saved list, or null if the owner has not changed it yet.
  Stream<List<String>?> watch(String kind, String scope) {
    final id = _id(kind, scope);
    return _collection.where('userId', isEqualTo: _uid).snapshots().map((s) {
      for (final doc in s.docs) {
        if (doc.id == id) {
          return (doc.data()['items'] as List?)?.cast<String>() ?? <String>[];
        }
      }
      return null;
    });
  }

  /// CREATE, UPDATE and DELETE of an item all save the whole list.
  Future<void> save(String kind, String scope, List<String> items) {
    return _collection.doc(_id(kind, scope)).set({
      'userId': _uid,
      'items': items,
    });
  }
}
