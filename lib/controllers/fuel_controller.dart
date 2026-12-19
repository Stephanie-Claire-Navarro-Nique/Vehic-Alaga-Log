import 'dart:async';

import 'package:flutter/foundation.dart';

import '../logic/fuel_calculator.dart';
import '../models/fuel_log.dart';
import '../services/fuel_service.dart';
import '../utils/operation_result.dart';

/// CONTROLLER: fuel logs of the active vehicle, with km/L worked out.
class FuelController extends ChangeNotifier {
  FuelController(this._service);

  final FuelService _service;
  StreamSubscription<List<FuelLog>>? _subscription;

  String? _vehicleId;
  List<FuelLog> _logs = [];
  Map<String, double> _kmPerLitre = {};
  FuelStats _stats = const FuelStats();
  DateTime? _resetAt; // odometer reset day of the active vehicle
  bool _disposed = false;
  bool _isLoading = true;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasAny => _logs.isNotEmpty;

  /// Newest first.
  List<FuelLog> get logs => List.unmodifiable(_logs);
  FuelStats get stats => _stats;

  /// km/L of one full tank, or null when it cannot be worked out yet.
  double? kmPerLitreOf(String? id) => id == null ? null : _kmPerLitre[id];

  double get thisMonthCost {
    final now = DateTime.now();
    return _logs
        .where((l) => l.date.year == now.year && l.date.month == now.month)
        .fold<double>(0, (sum, l) => sum + l.totalCost);
  }

  FuelLog? byId(String id) {
    for (final log in _logs) {
      if (log.id == id) return log;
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
    _logs = [];
    _kmPerLitre = {};
    _stats = const FuelStats();
    _error = null;
    if (vehicleId == null) {
      _isLoading = false;
      return;
    }
    _isLoading = true;
    _subscription = _service.watchForVehicle(vehicleId).listen(
      (list) {
        _logs = list;
        _recalculate();
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        _isLoading = false;
        _error = 'Could not load your fuel log. '
            'Check your connection and try again.';
        notifyListeners();
      },
    );
  }

  void _recalculate() {
    _kmPerLitre = FuelCalculator.kmPerLitre(_logs, since: _resetAt);
    _stats = FuelCalculator.stats(_logs, since: _resetAt);
  }

  /// Called with the active vehicle's odometer reset day. Fill-ups from before
  /// the reset are left out of km/L. Runs while the tree builds, so the
  /// notification is sent a moment later.
  void setOdometerReset(DateTime? resetAt) {
    if (resetAt == _resetAt) return;
    _resetAt = resetAt;
    _recalculate();
    scheduleMicrotask(() {
      if (!_disposed) notifyListeners();
    });
  }

  void retry() {
    final id = _vehicleId;
    _vehicleId = null;
    bindVehicle(id);
    notifyListeners();
  }

  /// An id made on the phone, for an entry whose photo has to wait.
  String newId() => _service.newId();

  Future<OperationResult> create(FuelLog log, {String? id}) =>
      runWrite(() => _service.create(log, id: id), 'Fuel added.');

  Future<OperationResult> update(FuelLog log) =>
      runWrite(() => _service.update(log), 'Fuel entry updated.');

  Future<OperationResult> delete(String id) =>
      runWrite(() => _service.delete(id), 'Fuel entry deleted.');

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
