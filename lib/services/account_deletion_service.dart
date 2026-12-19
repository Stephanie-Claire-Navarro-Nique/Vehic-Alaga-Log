import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../logic/account_label.dart';
import '../utils/app_exception.dart';
import '../utils/firestore_guard.dart';
import 'recovery_service.dart';

/// Removes everything the owner saved, then the account itself.
class AccountDeletionService {
  static const List<String> _collections = [
    'service_records',
    'reminder_rules',
    'fuel_logs',
    'check_sessions',
    'documents',
    'vehicles',
    'choices',
  ];

  /// The owner must have just confirmed who they are (see
  /// AuthService.confirmIdentity), or Firebase refuses to delete the account.
  Future<void> deleteAll() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw const AppException('Please log in again.');
    final db = FirebaseFirestore.instance;
    const wait = Duration(seconds: 30);
    try {
      // An entry added offline may still be waiting on the phone. Let it reach
      // the server first, so it is found and deleted below instead of being
      // left behind.
      await db.waitForPendingWrites().timeout(wait);
      for (final name in _collections) {
        final snapshot = await db
            .collection(name)
            .where('userId', isEqualTo: user.uid)
            .get(const GetOptions(source: Source.server))
            .timeout(wait);
        final docs = snapshot.docs;
        for (var i = 0; i < docs.length; i += 400) {
          final batch = db.batch();
          for (final doc in docs.skip(i).take(400)) {
            batch.delete(doc.reference);
          }
          await batch.commit().timeout(wait);
        }
      }
      // Frees the username's "Forgot password" record.
      final email = user.email ?? '';
      if (email.endsWith('@$usernameDomain')) {
        await db
            .collection(RecoveryService.collection)
            .doc(email.split('@').first)
            .delete()
            .timeout(wait);
      }
      await user.delete();
    } on FirebaseException catch (e) {
      throw AppException(firestoreMessage(e));
    } catch (_) {
      throw const AppException(
          'Could not finish. Check your internet connection and try again.');
    }
  }
}
