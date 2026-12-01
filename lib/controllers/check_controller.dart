import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/check_session.dart';
import '../services/check_service.dart';
import '../utils/operation_result.dart';

/// A problem found in a check that has not been marked fixed yet.
class OpenProblem {
  const OpenProblem(this.session, this.index);
  final CheckSession session;
  final int index;
  CheckItem get item => session.items[index];
}

/// CONTROLLER: pre-trip checks of the active vehicle.
class CheckController extends ChangeNotifier {
  CheckController(this._service);

  final CheckService _service;
  StreamSubscription<List<CheckSession>>? _subscription;

  String? _vehicleId;
  List<CheckSession> _sessions = [];
  bool _isLoading = true;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Newest first.
  List<CheckSession> get sessions => List.unmodifiable(_sessions);

  List<OpenProblem> get openProblems {
    final result = <OpenProblem>[];
    for (final session in _sessions) {
      for (var i = 0; i < session.items.length; i++) {
        if (session.items[i].isOpenProblem) result.add(OpenProblem(session, i));
      }
    }
    return result;
  }

  /// The latest check done with a given checklist, or null.
  CheckSession? lastSessionOf(String checklist) {
    for (final session in _sessions) {
      if (session.checklist == checklist) return session;
    }
    return null;
  }

  CheckSession? byId(String id) {
    for (final session in _sessions) {
      if (session.id == id) return session;
    }
    return null;
  }

  /// Called when the active vehicle changes. Does not notify, because it runs
  /// while the widget tree is building; the stream notifies when data arrives.
  void bindVehicle(String? vehicleId) {
    if (vehicleId == _vehicleId && _subscription != null) return;
    _vehicleId = vehicleId;
    _subscription?.cancel();
    _subscription = null;
    _sessions = [];
    _error = null;
    if (vehicleId == null) {
      _isLoading = false;
      return;
    }
    _isLoading = true;
    _subscription = _service.watchForVehicle(vehicleId).listen(
      (list) {
        _sessions = list;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        _isLoading = false;
        _error = 'Could not load your checks. '
            'Check your connection and try again.';
        notifyListeners();
      },
    );
  }

  void retry() {
    final id = _vehicleId;
    _vehicleId = null;
    bindVehicle(id);
    notifyListeners();
  }

  Future<OperationResult> create(CheckSession session) =>
      runWrite(() => _service.create(session), 'Check saved.');

  Future<OperationResult> markFixed(CheckSession session, int index) {
    final items = [...session.items];
    items[index] = items[index].copyWith(fixed: true);
    return runWrite(
      () => _service.update(session.copyWith(items: items)),
      'Marked as fixed.',
    );
  }

  Future<OperationResult> delete(String id) =>
      runWrite(() => _service.delete(id), 'Check deleted.');

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
