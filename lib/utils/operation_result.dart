import 'app_exception.dart';

class OperationResult {
  const OperationResult(this.success, this.message);
  final bool success;
  final String message;
}

/// Runs a write and turns the outcome into an [OperationResult] for the screens.
/// [action] returns true when the server confirmed, false when it is queued
/// on the phone (offline).
Future<OperationResult> runWrite(
  Future<bool> Function() action,
  String successMessage,
) async {
  try {
    final confirmed = await action();
    return OperationResult(
      true,
      confirmed
          ? successMessage
          : 'Saved on this phone. It will sync when you are online.',
    );
  } on AppException catch (e) {
    return OperationResult(false, e.message);
  } catch (_) {
    return const OperationResult(
        false, 'Something went wrong. Please try again.');
  }
}
