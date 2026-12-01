import 'dart:async';

import 'package:flutter/foundation.dart';

import '../logic/document_status.dart';
import '../models/vehicle_document.dart';
import '../services/document_service.dart';
import '../utils/operation_result.dart';

/// CONTROLLER: documents of the active vehicle (soonest expiry first).
class DocumentController extends ChangeNotifier {
  DocumentController(this._service);

  final DocumentService _service;
  StreamSubscription<List<VehicleDocument>>? _subscription;

  String? _vehicleId;
  List<VehicleDocument> _documents = [];
  bool _isLoading = true;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasAny => _documents.isNotEmpty;
  List<VehicleDocument> get documents => List.unmodifiable(_documents);

  /// How many documents are expired or expire soon.
  int get attentionCount {
    final today = DateTime.now();
    return _documents
        .where((d) =>
            documentStatus(expiresOn: d.expiresOn, today: today).status !=
            DocStatus.ok)
        .length;
  }

  /// Called when the active vehicle changes. Does not notify, because it runs
  /// while the widget tree is building; the stream notifies when data arrives.
  void bindVehicle(String? vehicleId) {
    if (vehicleId == _vehicleId && _subscription != null) return;
    _vehicleId = vehicleId;
    _subscription?.cancel();
    _subscription = null;
    _documents = [];
    _error = null;
    if (vehicleId == null) {
      _isLoading = false;
      return;
    }
    _isLoading = true;
    _subscription = _service.watchForVehicle(vehicleId).listen(
      (list) {
        _documents = list;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        _isLoading = false;
        _error = 'Could not load your documents. '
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

  Future<OperationResult> create(VehicleDocument document) =>
      runWrite(() => _service.create(document), 'Document added.');

  Future<OperationResult> update(VehicleDocument document) =>
      runWrite(() => _service.update(document), 'Document updated.');

  Future<OperationResult> delete(String id) =>
      runWrite(() => _service.delete(id), 'Document deleted.');

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
