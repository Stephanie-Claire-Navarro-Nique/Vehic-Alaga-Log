import 'dart:async';

import 'package:flutter/foundation.dart';

import '../logic/check_prefill.dart';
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
        final item = session.items[i];
        if (!item.isOpenProblem) continue;
        // The same problem copied into several checklists is listed once.
        final duplicate = result.any((p) => CheckPrefill.sameIssue(
            p.item, p.session.date, item, session.date));
        if (!duplicate) result.add(OpenProblem(session, i));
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

  /// An id made on the phone, for an entry whose photo has to wait.
  String newId() => _service.newId();

  Future<OperationResult> create(CheckSession session, {String? id}) =>
      runWrite(() => _service.create(session, id: id), 'Check saved.');

  /// Marks a problem as fixed. The same problem copied into other checklists
  /// the same day (for example Lights in BLOW and BLOWBAGETS) is fixed too.
  Future<OperationResult> markFixed(CheckSession session, int index) {
    final target = session.items[index];
    final updates = <CheckSession>[];
    for (final s in _sessions) {
      final items = [...s.items];
      var changed = false;
      for (var i = 0; i < items.length; i++) {
        final isTarget = s.id == session.id && i == index;
        final isCopy = items[i].isOpenProblem &&
            CheckPrefill.sameIssue(items[i], s.date, target, session.date);
        if (isTarget || isCopy) {
          items[i] = items[i].copyWith(fixed: true);
          changed = true;
        }
      }
      if (changed) updates.add(s.copyWith(items: items));
    }
    if (updates.isEmpty) {
      final items = [...session.items];
      items[index] = items[index].copyWith(fixed: true);
      updates.add(session.copyWith(items: items));
    }
    return runWrite(() async {
      var confirmed = true;
      for (final u in updates) {
        confirmed = await _service.update(u) && confirmed;
      }
      return confirmed;
    }, 'Marked as fixed.');
  }

  Future<OperationResult> delete(String id) =>
      runWrite(() => _service.delete(id), 'Check deleted.');

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
