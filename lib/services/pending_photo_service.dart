import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_exception.dart';
import 'auth_service.dart';
import 'cloudinary_service.dart';

/// Added to the "saved" message when a photo is waiting for the internet.
const String kPhotoWaitsMessage = 'The photo will upload when you are online.';

/// Where a waiting photo belongs once it is uploaded.
enum PhotoTarget {
  /// The `imageUrl` field of one entry (service, fuel or document).
  field,

  /// The `imageUrl` of one item inside a saved check.
  checkItem,

  /// The profile picture of the account.
  profile,
}

class _Pending {
  _Pending({
    required this.id,
    required this.target,
    required this.path,
    this.collection,
    this.docId,
    this.index,
    this.url,
  });

  final String id;
  final PhotoTarget target;

  /// The copy of the photo kept on the phone until it is uploaded.
  final String path;
  final String? collection;
  final String? docId;
  final int? index;

  /// Set once Cloudinary has the photo, so only the saving step is retried.
  String? url;

  Map<String, dynamic> toJson() => {
        'id': id,
        'target': target.name,
        'path': path,
        'collection': collection,
        'docId': docId,
        'index': index,
        'url': url,
      };

  factory _Pending.fromJson(Map<String, dynamic> json) => _Pending(
        id: json['id'] as String,
        target: PhotoTarget.values.byName(json['target'] as String),
        path: json['path'] as String,
        collection: json['collection'] as String?,
        docId: json['docId'] as String?,
        index: json['index'] as int?,
        url: json['url'] as String?,
      );
}

enum _Outcome { done, retry, stop }

/// Photos picked while the phone had no internet. Each one is kept on the
/// phone, then uploaded to Cloudinary and linked to its entry as soon as the
/// phone is online again. The list is saved on the phone, so it survives
/// closing the app. It tries again when the app opens, when it comes back to
/// the screen, and every little while.
class PendingPhotoService extends ChangeNotifier with WidgetsBindingObserver {
  PendingPhotoService(
    this._prefs, {
    required this.uid,
    CloudinaryService? cloudinary,
    FirebaseFirestore? firestore,
    AuthService? auth,
  })  : _cloudinary = cloudinary ?? CloudinaryService(),
        _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? AuthService();

  final SharedPreferences _prefs;
  final String uid;
  final CloudinaryService _cloudinary;
  final FirebaseFirestore _firestore;
  final AuthService _auth;

  static const Duration _retryEvery = Duration(seconds: 45);
  static const Duration _wait = Duration(seconds: 20);

  List<_Pending> _items = [];
  Timer? _timer;
  bool _busy = false;
  bool _disposed = false;

  // Each account has its own list, so photos never mix between owners.
  String get _key => 'pending_photos_$uid';

  int get count => _items.length;

  /// The picture the owner just chose for the profile, while it still waits.
  File? get profileFile {
    for (final item in _items) {
      if (item.target == PhotoTarget.profile) {
        final file = File(item.path);
        return file.existsSync() ? file : null;
      }
    }
    return null;
  }

  void start() {
    _items = _load();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(_retryEvery, (_) => unawaited(processNow()));
    unawaited(processNow());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(processNow());
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ----------------------------------------------------------------- Adding

  /// A photo for the `imageUrl` of entry [docId] in [collection].
  Future<void> addField({
    required String collection,
    required String docId,
    required File file,
  }) =>
      _enqueue(
        target: PhotoTarget.field,
        file: file,
        collection: collection,
        docId: docId,
      );

  /// A photo for item number [index] of the saved check [docId].
  Future<void> addCheckItem({
    required String collection,
    required String docId,
    required int index,
    required File file,
  }) =>
      _enqueue(
        target: PhotoTarget.checkItem,
        file: file,
        collection: collection,
        docId: docId,
        index: index,
      );

  /// A new profile picture. Only the latest one matters.
  Future<void> addProfile(File file) async {
    for (final old in _items
        .where((i) => i.target == PhotoTarget.profile)
        .toList(growable: false)) {
      await _remove(old);
    }
    await _enqueue(target: PhotoTarget.profile, file: file);
  }

  /// Forget a profile picture that is still waiting (the owner removed it).
  Future<void> clearProfile() async {
    for (final old in _items
        .where((i) => i.target == PhotoTarget.profile)
        .toList(growable: false)) {
      await _remove(old);
    }
  }

  /// Forget everything that is waiting (used when the account is deleted).
  Future<void> clear() async {
    for (final item in List.of(_items)) {
      await _deleteFile(item.path);
    }
    _items = [];
    await _prefs.remove(_key);
    _notify();
  }

  Future<void> _enqueue({
    required PhotoTarget target,
    required File file,
    String? collection,
    String? docId,
    int? index,
  }) async {
    // The picker's copy can be cleaned up by the phone, so keep our own.
    final folder = Directory(
        '${(await getApplicationSupportDirectory()).path}/pending_photos');
    await folder.create(recursive: true);
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final kept = await file.copy('${folder.path}/$id.jpg');
    _items.add(_Pending(
      id: id,
      target: target,
      path: kept.path,
      collection: collection,
      docId: docId,
      index: index,
    ));
    await _save();
    _notify();
    unawaited(processNow());
  }

  // ------------------------------------------------------------- Uploading

  /// Tries to upload everything that is waiting. Safe to call at any time.
  Future<void> processNow() async {
    if (_busy || _disposed || _items.isEmpty) return;
    _busy = true;
    try {
      for (final item in List.of(_items)) {
        if (_disposed) break;
        final outcome = await _handle(item);
        if (outcome == _Outcome.done) await _remove(item);
        // No connection: the rest would fail the same way. Try again later.
        if (outcome == _Outcome.stop) break;
      }
    } finally {
      _busy = false;
    }
  }

  Future<_Outcome> _handle(_Pending item) async {
    try {
      var url = item.url;
      if (url == null) {
        final file = File(item.path);
        // The file is gone (phone cleaned up): nothing left to upload.
        if (!await file.exists()) return _Outcome.done;
        url = await _cloudinary.upload(file);
        item.url = url;
        await _save();
      }
      await _attach(item, url);
      return _Outcome.done;
    } on AppException {
      return _Outcome.stop; // offline, or Cloudinary not reachable yet
    } on TimeoutException {
      return _Outcome.stop;
    } on FirebaseException catch (e) {
      // The entry was deleted meanwhile, or can no longer be changed.
      if (e.code == 'not-found' || e.code == 'permission-denied') {
        return _Outcome.done;
      }
      return _Outcome.stop;
    } catch (_) {
      return _Outcome.retry;
    }
  }

  /// Saves the uploaded link where the photo belongs.
  Future<void> _attach(_Pending item, String url) async {
    switch (item.target) {
      case PhotoTarget.field:
        await _firestore
            .collection(item.collection!)
            .doc(item.docId!)
            .update({
          'imageUrl': url,
          'updatedAt': FieldValue.serverTimestamp(),
        }).timeout(_wait);
      case PhotoTarget.checkItem:
        final ref = _firestore.collection(item.collection!).doc(item.docId!);
        final snap =
            await ref.get(const GetOptions(source: Source.server)).timeout(_wait);
        if (!snap.exists) return;
        final raw = (snap.data()?['items'] as List?) ?? const [];
        final items = [
          for (final e in raw) Map<String, dynamic>.from(e as Map),
        ];
        final at = item.index!;
        if (at < 0 || at >= items.length) return;
        items[at]['imageUrl'] = url;
        await ref.update({
          'items': items,
          'updatedAt': FieldValue.serverTimestamp(),
        }).timeout(_wait);
      case PhotoTarget.profile:
        await _auth.setPhotoUrl(url);
    }
  }

  // --------------------------------------------------------------- Storage

  List<_Pending> _load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return [];
    try {
      return [
        for (final m in jsonDecode(raw) as List)
          _Pending.fromJson(Map<String, dynamic>.from(m as Map)),
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> _save() => _prefs.setString(
        _key,
        jsonEncode([for (final i in _items) i.toJson()]),
      );

  Future<void> _remove(_Pending item) async {
    _items.remove(item);
    await _deleteFile(item.path);
    await _save();
    _notify();
  }

  Future<void> _deleteFile(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // A leftover file is harmless.
    }
  }
}
