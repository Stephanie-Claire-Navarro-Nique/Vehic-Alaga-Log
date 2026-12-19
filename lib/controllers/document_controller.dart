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
  List<VehicleDocument> _all = [];
  bool _isLoading = true;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;

  /// The driver license of the owner, shared by every vehicle. Records saved
  /// under a vehicle by the older version of the app are included too.
  List<VehicleDocument> get licenses => List.unmodifiable(
      _all.where((d) => d.type == DocumentTypes.license));

  /// The papers of any vehicle (used for notifications).
  List<VehicleDocument> documentsOf(String vehicleId) => _all
      .where((d) =>
          d.type != DocumentTypes.license && d.vehicleId == vehicleId)
      .toList();

  /// The papers of the active vehicle only.
  List<VehicleDocument> get vehicleDocuments => List.unmodifiable(_all.where(
      (d) => d.type != DocumentTypes.license && d.vehicleId == _vehicleId));

  /// How many of [list] are expired or expire soon.
  int attentionCount(List<VehicleDocument> list) {
    final today = DateTime.now();
    return list
        .where((d) =>
            documentStatus(expiresOn: d.expiresOn, today: today).status !=
            DocStatus.ok)
        .length;
  }

  /// Called when the active vehicle changes. Does not notify, because it runs
  /// while the widget tree is building; the stream notifies when data arrives.
  void bindVehicle(String? vehicleId) {
    _vehicleId = vehicleId;
    if (_subscription == null) _listen();
  }

  void _listen() {
    _isLoading = true;
    _error = null;
    _subscription = _service.watchAll().listen(
      (list) {
        _all = list;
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
    _subscription?.cancel();
    _listen();
    notifyListeners();
  }

  /// An id made on the phone, for an entry whose photo has to wait.
  String newId() => _service.newId();

  Future<OperationResult> create(VehicleDocument document, {String? id}) =>
      runWrite(() => _service.create(document, id: id), 'Document added.');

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
