import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/vehicle.dart';
import '../services/vehicle_service.dart';
import '../utils/odometer_validator.dart';
import '../utils/operation_result.dart';

/// CONTROLLER: vehicles, the active vehicle and the odometer.
class VehicleController extends ChangeNotifier {
  VehicleController(this._service, this._prefs) {
    _activeId = _prefs.getString(_activeKey);
    _listen();
  }

  static const String _activeKey = 'active_vehicle_id';

  final VehicleService _service;
  final SharedPreferences _prefs;
  StreamSubscription<List<Vehicle>>? _subscription;

  List<Vehicle> _all = [];
  String? _activeId;
  bool _isLoading = true;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;

  List<Vehicle> get vehicles => _all.where((v) => !v.isArchived).toList();
  List<Vehicle> get archived => _all.where((v) => v.isArchived).toList();

  /// The vehicle every tab works with.
  Vehicle? get active {
    final list = vehicles;
    for (final vehicle in list) {
      if (vehicle.id == _activeId) return vehicle;
    }
    return list.isEmpty ? null : list.first;
  }

  Vehicle? byId(String id) {
    for (final vehicle in _all) {
      if (vehicle.id == id) return vehicle;
    }
    return null;
  }

  void _listen() {
    _subscription?.cancel();
    _isLoading = true;
    _error = null;
    _subscription = _service.watchVehicles().listen(
      (list) {
        list.sort((a, b) =>
            a.vehicName.toLowerCase().compareTo(b.vehicName.toLowerCase()));
        _all = list;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        _isLoading = false;
        _error = 'Could not load your vehicles. '
            'Check your connection and try again.';
        notifyListeners();
      },
    );
  }

  void retry() {
    _listen();
    notifyListeners();
  }

  Future<void> setActive(String id) async {
    _activeId = id;
    await _prefs.setString(_activeKey, id);
    notifyListeners();
  }

  Future<OperationResult> create(Vehicle vehicle) =>
      runWrite(() => _service.create(vehicle), 'Vehicle added.');

  Future<OperationResult> update(Vehicle vehicle) =>
      runWrite(() => _service.update(vehicle), 'Vehicle updated.');

  Future<OperationResult> updateCheckItems(
          Vehicle vehicle, List<String> items) =>
      runWrite(() => _service.updateCheckItems(vehicle.id!, List.of(items)),
          'Checklist saved.');

  Future<OperationResult> updateChecklists(
          Vehicle vehicle, List<String> names) =>
      runWrite(() => _service.updateChecklists(vehicle.id!, names),
          'Checklists saved.');

  Future<OperationResult> archive(Vehicle vehicle) =>
      runWrite(() => _service.setArchived(vehicle.id!, true),
          'Vehicle archived. Its records are kept.');

  Future<OperationResult> restore(Vehicle vehicle) =>
      runWrite(() => _service.setArchived(vehicle.id!, false),
          'Vehicle restored.');

  Future<Map<String, int>> countRelated(String vehicleId) async {
    try {
      return await _service.countRelated(vehicleId);
    } catch (_) {
      return <String, int>{};
    }
  }

  Future<OperationResult> deletePermanently(String vehicleId) =>
      runWrite(() => _service.deletePermanently(vehicleId),
          'Vehicle and its records deleted.');

  /// Saves a new odometer reading typed by the owner.
  Future<OperationResult> updateOdometer(Vehicle vehicle, int km) async {
    final check =
        OdometerValidator.check(newReading: km, current: vehicle.odometer);
    if (check == OdometerCheck.tooLow) {
      return OperationResult(
        false,
        'Lower than your last reading (${vehicle.odometer} km). '
        'Check the number and try again.',
      );
    }
    return runWrite(
        () => _service.updateOdometer(vehicle.id!, km), 'Odometer updated.');
  }

  /// The dashboard was replaced or rolled over. Unlike a normal update, a
  /// lower reading is allowed here, and it becomes the new baseline.
  Future<OperationResult> resetOdometer(
      Vehicle vehicle, int km, String note) {
    if (km < 0) {
      return Future.value(const OperationResult(
          false, 'Odometer cannot be negative.'));
    }
    return runWrite(
      () => _service.resetOdometer(vehicle.id!, km, note.trim()),
      'Odometer reset. The new reading is the baseline.',
    );
  }

  /// Called after a record is saved: only a higher reading changes the vehicle.
  Future<void> raiseOdometerIfHigher(Vehicle vehicle, int reading) async {
    if (reading > vehicle.odometer && vehicle.id != null) {
      await runWrite(
          () => _service.updateOdometer(vehicle.id!, reading), 'Odometer updated.');
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
