import 'dart:async';

import 'package:flutter/foundation.dart';

import '../logic/service_filter.dart';
import '../models/service_record.dart';
import '../services/service_record_service.dart';
import '../utils/operation_result.dart';

/// CONTROLLER: service records of the active vehicle.
class ServiceController extends ChangeNotifier {
  ServiceController(this._service);

  final ServiceRecordService _service;
  StreamSubscription<List<ServiceRecord>>? _subscription;

  String? _vehicleId;
  List<ServiceRecord> _all = [];
  String _query = '';
  ServiceFilter _filter = const ServiceFilter();
  bool _isLoading = true;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasAnyRecords => _all.isNotEmpty;

  ServiceFilter get filter => _filter;
  bool get hasFilter => _filter.isActive;

  /// The service names used most often, for the filter chips.
  List<String> get topServiceNames => ServiceFilter.topNames(_all);

  List<ServiceRecord> get records {
    final q = _query.trim().toLowerCase();
    final filtered = _filter.apply(_all);
    if (q.isEmpty) return List.unmodifiable(filtered);
    return filtered
        .where((r) =>
            r.serviceName.toLowerCase().contains(q) ||
            r.shop.toLowerCase().contains(q) ||
            r.note.toLowerCase().contains(q))
        .toList();
  }

  void setFilter(ServiceFilter filter) {
    _filter = filter;
    notifyListeners();
  }

  void clearFilter() => setFilter(const ServiceFilter());

  List<ServiceRecord> get allRecords => List.unmodifiable(_all);

  ServiceRecord? get lastService => _all.isEmpty ? null : _all.first;

  double get thisMonthCost {
    final now = DateTime.now();
    return _all
        .where((r) => r.date.year == now.year && r.date.month == now.month)
        .fold<double>(0, (sum, r) => sum + r.cost);
  }

  ServiceRecord? byId(String id) {
    for (final record in _all) {
      if (record.id == id) return record;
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
    _all = [];
    _filter = const ServiceFilter(); // a new vehicle starts unfiltered
    _error = null;
    if (vehicleId == null) {
      _isLoading = false;
      return;
    }
    _isLoading = true;
    _subscription = _service.watchForVehicle(vehicleId).listen(
      (list) {
        _all = list;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        _isLoading = false;
        _error = 'Could not load your records. '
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

  void setQuery(String value) {
    _query = value;
    notifyListeners();
  }

  /// An id made on the phone, for an entry whose photo has to wait.
  String newId() => _service.newId();

  Future<OperationResult> create(ServiceRecord record, {String? id}) =>
      runWrite(() => _service.create(record, id: id), 'Service added.');

  Future<OperationResult> update(ServiceRecord record) =>
      runWrite(() => _service.update(record), 'Service updated.');

  Future<OperationResult> delete(String id) =>
      runWrite(() => _service.delete(id), 'Service deleted.');

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
