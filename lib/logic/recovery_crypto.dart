// Plain Dart (no Flutter code): the recovery questions and how the secret that
// "Forgot password" needs is protected. Easy to unit test.
//
// How "Forgot password" works without an email address:
//  - At registration (and every time the password is changed) the app locks a
//    copy of the password inside a small "vault". The key that opens the vault
//    is made from the owner's answer to the recovery question.
//  - On the Forgot password screen the owner answers the question. A correct
//    answer opens the vault, the app logs in once with the old password, sets
//    the new password and locks the new one in a fresh vault.
//  - A wrong answer cannot open the vault (it fails the integrity check), so
//    the answer itself is never stored anywhere.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// One recovery question the owner can pick when registering.
class SecurityQuestion {
  const SecurityQuestion(this.id, this.text, {this.hint});

  /// Saved in the vault. Never change an id once it is in use.
  final String id;
  final String text;

  /// Shown under the answer field.
  final String? hint;
}

/// The dropdown on the Register screen.
const List<SecurityQuestion> securityQuestions = [
  SecurityQuestion(
    'birthday',
    'When is your birthday?',
    hint: 'Type it the way you will remember, for example 05-14-2001',
  ),
  SecurityQuestion('first_pet', "What was your first pet's name?"),
  SecurityQuestion('birth_town', 'In which town were you born?'),
  SecurityQuestion('elementary', 'Name of your elementary school?'),
  SecurityQuestion('mother_maiden', "Your mother's maiden name?"),
  SecurityQuestion('first_vehicle', 'What was your first vehicle?'),
  SecurityQuestion('best_friend', 'Name of your childhood best friend?'),
];

/// The question with this id, or null if the app does not know it.
SecurityQuestion? questionById(String id) {
  for (final q in securityQuestions) {
    if (q.id == id) return q;
  }
  return null;
}

/// Makes "May 14, 2001", "05/14/2001" and "05-14-2001" easy to repeat:
/// lower case, and only letters and digits are kept ("St. Mary's" becomes
/// "stmarys"). The answer is compared in this form.
String normalizeAnswer(String answer) => answer
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');

/// How many times the answer is stretched. A higher number makes every guess
/// slower for an attacker. It is saved in the vault, so it can be raised later.
const int recoveryIterations = 50000;
const int _minIterations = 1000;
const int _maxIterations = 1000000;

/// The locked copy of the password, as stored in Cloud Firestore.
/// Every binary field is base64 text.
class RecoveryVault {
  const RecoveryVault({
    required this.questionId,
    required this.salt,
    required this.iterations,
    required this.nonce,
    required this.cipher,
    required this.mac,
  });

  final String questionId;
  final String salt;
  final int iterations;
  final String nonce;
  final String cipher;
  final String mac;

  Map<String, Object?> toMap() => {
        'version': 1,
        'questionId': questionId,
        'salt': salt,
        'iterations': iterations,
        'nonce': nonce,
        'cipher': cipher,
        'mac': mac,
      };

  /// Reads a stored vault. Returns null if the data is missing or damaged.
  static RecoveryVault? tryParse(Map<String, dynamic>? data) {
    if (data == null) return null;
    final questionId = data['questionId'];
    final salt = data['salt'];
    final iterations = data['iterations'];
    final nonce = data['nonce'];
    final cipher = data['cipher'];
    final mac = data['mac'];
    if (questionId is! String ||
        salt is! String ||
        iterations is! int ||
        nonce is! String ||
        cipher is! String ||
        mac is! String) {
      return null;
    }
    return RecoveryVault(
      questionId: questionId,
      salt: salt,
      iterations: iterations,
      nonce: nonce,
      cipher: cipher,
      mac: mac,
    );
  }
}

/// Locks [password] with a key made from [answer].
RecoveryVault sealPassword({
  required String questionId,
  required String answer,
  required String password,
  int iterations = recoveryIterations,
  Random? random,
}) {
  final rng = random ?? Random.secure();
  final salt = _randomBytes(rng, 16);
  final nonce = _randomBytes(rng, 16);
  final keys = _deriveKeys(answer, salt, iterations);
  final cipher = _applyStream(keys.encKey, nonce, _pad(utf8.encode(password)));
  final mac = _mac(keys.macKey, questionId, iterations, salt, nonce, cipher);
  return RecoveryVault(
    questionId: questionId,
    salt: base64Encode(salt),
    iterations: iterations,
    nonce: base64Encode(nonce),
    cipher: base64Encode(cipher),
    mac: base64Encode(mac),
  );
}

/// Opens the vault. Returns the password, or null when the answer is wrong
/// (or the vault was damaged).
String? openPassword(RecoveryVault vault, String answer) {
  try {
    if (vault.iterations < _minIterations ||
        vault.iterations > _maxIterations) {
      return null;
    }
    final salt = base64Decode(vault.salt);
    final nonce = base64Decode(vault.nonce);
    final cipher = base64Decode(vault.cipher);
    final storedMac = base64Decode(vault.mac);

    final keys = _deriveKeys(answer, salt, vault.iterations);
    final mac = _mac(
        keys.macKey, vault.questionId, vault.iterations, salt, nonce, cipher);
    if (!_sameBytes(mac, storedMac)) return null;

    final plain = _applyStream(keys.encKey, nonce, cipher);
    return utf8.decode(_unpad(plain));
  } on FormatException {
    return null;
  }
}

/// PBKDF2 with HMAC-SHA256 (RFC 8018), one 32-byte block.
Uint8List pbkdf2Sha256(List<int> password, List<int> salt, int iterations) {
  final hmac = Hmac(sha256, password);
  var u = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
  final result = Uint8List.fromList(u);
  for (var i = 1; i < iterations; i++) {
    u = hmac.convert(u).bytes;
    for (var j = 0; j < result.length; j++) {
      result[j] ^= u[j];
    }
  }
  return result;
}

class _Keys {
  const _Keys(this.encKey, this.macKey);
  final Uint8List encKey;
  final Uint8List macKey;
}

_Keys _deriveKeys(String answer, List<int> salt, int iterations) {
  final master =
      pbkdf2Sha256(utf8.encode(normalizeAnswer(answer)), salt, iterations);
  final hmac = Hmac(sha256, master);
  return _Keys(
    Uint8List.fromList(hmac.convert(utf8.encode('vehic-alaga enc')).bytes),
    Uint8List.fromList(hmac.convert(utf8.encode('vehic-alaga mac')).bytes),
  );
}

/// Encrypt and decrypt are the same step: XOR with a key stream made from
/// HMAC-SHA256(key, nonce + block number).
Uint8List _applyStream(Uint8List key, List<int> nonce, List<int> data) {
  final hmac = Hmac(sha256, key);
  final out = Uint8List(data.length);
  var block = 0;
  for (var offset = 0; offset < data.length; offset += 32) {
    final stream = hmac.convert([
      ...nonce,
      (block >> 24) & 0xff,
      (block >> 16) & 0xff,
      (block >> 8) & 0xff,
      block & 0xff,
    ]).bytes;
    for (var i = 0; i < 32 && offset + i < data.length; i++) {
      out[offset + i] = data[offset + i] ^ stream[i];
    }
    block++;
  }
  return out;
}

Uint8List _mac(Uint8List macKey, String questionId, int iterations,
    List<int> salt, List<int> nonce, List<int> cipher) {
  final input = <int>[
    ...utf8.encode('v1'),
    0,
    ...utf8.encode(questionId),
    0,
    ...utf8.encode('$iterations'),
    0,
    ...salt,
    ...nonce,
    ...cipher,
  ];
  return Uint8List.fromList(Hmac(sha256, macKey).convert(input).bytes);
}

/// 2 length bytes, the data, then zeros up to a multiple of 64 bytes, so the
/// saved length does not reveal how long the password is.
Uint8List _pad(List<int> data) {
  if (data.length > 0xffff) {
    throw ArgumentError('That password is too long.');
  }
  final total = ((data.length + 2 + 63) ~/ 64) * 64;
  final out = Uint8List(total);
  out[0] = (data.length >> 8) & 0xff;
  out[1] = data.length & 0xff;
  out.setRange(2, 2 + data.length, data);
  return out;
}

Uint8List _unpad(Uint8List padded) {
  if (padded.length < 2) throw const FormatException('Damaged vault');
  final length = (padded[0] << 8) | padded[1];
  if (length > padded.length - 2) throw const FormatException('Damaged vault');
  return Uint8List.sublistView(padded, 2, 2 + length);
}

Uint8List _randomBytes(Random random, int length) =>
    Uint8List.fromList(List<int>.generate(length, (_) => random.nextInt(256)));

/// Compares without stopping at the first difference.
bool _sameBytes(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}
