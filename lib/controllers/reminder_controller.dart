import 'dart:async';

import 'package:flutter/foundation.dart';

import '../logic/due_calculator.dart';
import '../models/reminder_rule.dart';
import '../models/service_record.dart';
import '../models/vehicle.dart';
import '../services/reminder_service.dart';
import '../utils/app_constants.dart';
import '../utils/operation_result.dart';

/// A rule together with its calculated due information.
class DueItem {
  const DueItem(this.rule, this.info);
  final ReminderRule rule;
  final DueInfo info;
}

/// CONTROLLER: reminder rules of the active vehicle and their due status.
class ReminderController extends ChangeNotifier {
  ReminderController(this._service);

  final ReminderService _service;
  StreamSubscription<List<ReminderRule>>? _subscription;

  String? _vehicleId;
  List<ReminderRule> _rules = [];
  bool _isLoading = true;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;
  List<ReminderRule> get rules => List.unmodifiable(_rules);

  /// Called when the active vehicle changes (does not notify, see
  /// ServiceController.bindVehicle).
  void bindVehicle(String? vehicleId) {
    if (vehicleId == _vehicleId && _subscription != null) return;
    _vehicleId = vehicleId;
    _subscription?.cancel();
    _subscription = null;
    _rules = [];
    _error = null;
    if (vehicleId == null) {
      _isLoading = false;
      return;
    }
    _isLoading = true;
    _subscription = _service.watchForVehicle(vehicleId).listen(
      (list) {
        list.sort((a, b) =>
            a.serviceName.toLowerCase().compareTo(b.serviceName.toLowerCase()));
        _rules = list;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        _isLoading = false;
        _error = 'Could not load your reminders. '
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

  static int _rank(DueStatus s) {
    switch (s) {
      case DueStatus.overdue:
        return 0;
      case DueStatus.soon:
        return 1;
      case DueStatus.ok:
        return 2;
      case DueStatus.unknown:
        return 3;
    }
  }

  /// Every rule of the active vehicle with its status, most urgent first.
  List<DueItem> dueItems({
    required Vehicle vehicle,
    required List<ServiceRecord> records,
    int soonKm = AppConstants.soonKm,
    int soonDays = AppConstants.soonDays,
  }) =>
      evaluate(
        rules: _rules,
        vehicle: vehicle,
        records: records,
        soonKm: soonKm,
        soonDays: soonDays,
      );

  /// The same calculation for the rules of any vehicle.
  static List<DueItem> evaluate({
    required List<ReminderRule> rules,
    required Vehicle vehicle,
    required List<ServiceRecord> records,
    int soonKm = AppConstants.soonKm,
    int soonDays = AppConstants.soonDays,
  }) {
    final today = DateTime.now();
    final items = <DueItem>[];
    for (final rule in rules) {
      final key = rule.serviceName.trim().toLowerCase();
      ServiceRecord? last;
      for (final r in records) {
        if (r.serviceName.trim().toLowerCase() == key &&
            (last == null || r.date.isAfter(last.date))) {
          last = r;
        }
      }
      items.add(DueItem(
        rule,
        calculateDue(
          rule: rule,
          last: last,
          currentOdometer: vehicle.odometer,
          today: today,
          useDistance: vehicle.usesOdometer,
          soonKm: soonKm,
          soonDays: soonDays,
          odometerResetAt: vehicle.odometerResetAt,
        ),
      ));
    }
    items.sort((a, b) {
      if (a.rule.enabled != b.rule.enabled) return a.rule.enabled ? -1 : 1;
      final byStatus = _rank(a.info.status).compareTo(_rank(b.info.status));
      if (byStatus != 0) return byStatus;
      return b.info.progress.compareTo(a.info.progress);
    });
    return items;
  }

  /// The enabled item that needs attention first, or null if none has a record.
  DueItem? mostUrgent(List<DueItem> items) {
    for (final item in items) {
      if (item.rule.enabled && item.info.status != DueStatus.unknown) {
        return item;
      }
    }
    return null;
  }

  bool _nameTaken(String name, {String? exceptId}) {
    final key = name.trim().toLowerCase();
    return _rules.any(
        (r) => r.id != exceptId && r.serviceName.trim().toLowerCase() == key);
  }

  Future<OperationResult> create(ReminderRule rule) {
    if (_nameTaken(rule.serviceName)) {
      return Future.value(const OperationResult(
          false, 'This vehicle already has a rule with that name.'));
    }
    return runWrite(() => _service.create(rule), 'Rule added.');
  }

  Future<OperationResult> update(ReminderRule rule) {
    if (_nameTaken(rule.serviceName, exceptId: rule.id)) {
      return Future.value(const OperationResult(
          false, 'This vehicle already has a rule with that name.'));
    }
    return runWrite(() => _service.update(rule), 'Rule updated.');
  }

  Future<OperationResult> setEnabled(ReminderRule rule, bool enabled) =>
      runWrite(() => _service.update(rule.copyWith(enabled: enabled)),
          enabled ? 'Reminder turned on.' : 'Reminder turned off.');

  Future<OperationResult> delete(String id) =>
      runWrite(() => _service.delete(id), 'Rule deleted.');

  Future<OperationResult> addTemplates(Vehicle vehicle) =>
      runWrite(() => _service.addTemplates(vehicle.id!, vehicle.type),
          'Suggested rules added.');

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
