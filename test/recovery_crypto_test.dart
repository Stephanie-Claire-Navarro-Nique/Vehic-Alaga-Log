import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/recovery_crypto.dart';
import 'package:vehic_alaga_log/utils/validators.dart';

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

// Small on purpose: the real value (recoveryIterations) is slow by design.
const int _fast = 1000;

RecoveryVault _vault({
  String answer = 'May 14, 2001',
  String password = 'my-secret-pass',
  String questionId = 'birthday',
}) =>
    sealPassword(
      questionId: questionId,
      answer: answer,
      password: password,
      iterations: _fast,
    );

void main() {
  group('PBKDF2-HMAC-SHA256', () {
    test('matches the published test vectors', () {
      final pw = utf8.encode('password');
      final salt = utf8.encode('salt');
      expect(_hex(pbkdf2Sha256(pw, salt, 1)),
          '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b');
      expect(_hex(pbkdf2Sha256(pw, salt, 2)),
          'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43');
      expect(_hex(pbkdf2Sha256(pw, salt, 4096)),
          'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a');
    });
  });

  group('answers', () {
    test('case, spaces and punctuation are ignored', () {
      expect(normalizeAnswer('St. Mary\'s  School'), 'stmarysschool');
      expect(normalizeAnswer('05/14/2001'), '05142001');
      expect(normalizeAnswer('05-14-2001'), '05142001');
      expect(normalizeAnswer('  Biscuit '), 'biscuit');
    });

    test('an answer needs at least 3 letters or numbers', () {
      expect(Validators.securityAnswer(null), isNotNull);
      expect(Validators.securityAnswer('   '), isNotNull);
      expect(Validators.securityAnswer('--'), isNotNull);
      expect(Validators.securityAnswer('ab'), isNotNull);
      expect(Validators.securityAnswer('Rex'), isNull);
      expect(Validators.securityAnswer('05-14-2001'), isNull);
      expect(Validators.securityAnswer('x' * 61), isNotNull);
    });

    test('every question has its own id and a text', () {
      final ids = securityQuestions.map((q) => q.id).toSet();
      expect(ids.length, securityQuestions.length);
      for (final q in securityQuestions) {
        expect(q.text.isNotEmpty, isTrue);
        expect(questionById(q.id), isNotNull);
      }
      expect(questionById('birthday')!.text, 'When is your birthday?');
      expect(questionById('nope'), isNull);
    });
  });

  group('the recovery vault', () {
    test('the right answer gives the password back', () {
      expect(openPassword(_vault(), 'May 14, 2001'), 'my-secret-pass');
    });

    test('the answer may be typed in another style', () {
      final vault = _vault(answer: '05-14-2001');
      expect(openPassword(vault, '05/14/2001'), 'my-secret-pass');
      expect(openPassword(vault, ' 05 14 2001 '), 'my-secret-pass');
      final pet = _vault(answer: 'Biscuit', questionId: 'first_pet');
      expect(openPassword(pet, 'BISCUIT'), 'my-secret-pass');
    });

    test('a wrong answer opens nothing', () {
      final vault = _vault();
      expect(openPassword(vault, 'May 15, 2001'), isNull);
      expect(openPassword(vault, ''), isNull);
    });

    test('long and non-English passwords survive', () {
      final long = 'p@ss wörd ñ 日本語 ${'x' * 150}';
      expect(openPassword(_vault(password: long), 'May 14, 2001'), long);
    });

    test('the saved data does not show the password or the answer', () {
      final text = jsonEncode(_vault().toMap());
      expect(text.contains('my-secret-pass'), isFalse);
      expect(text.contains('2001'), isFalse);
    });

    test('two vaults of the same password are different', () {
      final a = _vault();
      final b = _vault();
      expect(a.salt == b.salt, isFalse);
      expect(a.cipher == b.cipher, isFalse);
    });

    test('a changed vault is refused', () {
      final v = _vault();
      final bytes = Uint8List.fromList(base64Decode(v.cipher));
      bytes[0] ^= 1;
      final tampered = RecoveryVault(
        questionId: v.questionId,
        salt: v.salt,
        iterations: v.iterations,
        nonce: v.nonce,
        cipher: base64Encode(bytes),
        mac: v.mac,
      );
      expect(openPassword(tampered, 'May 14, 2001'), isNull);

      final otherQuestion = RecoveryVault(
        questionId: 'first_pet',
        salt: v.salt,
        iterations: v.iterations,
        nonce: v.nonce,
        cipher: v.cipher,
        mac: v.mac,
      );
      expect(openPassword(otherQuestion, 'May 14, 2001'), isNull);
    });

    test('damaged or silly values are refused, not crashed on', () {
      final v = _vault();
      RecoveryVault with_({String? salt, int? iterations, String? mac}) =>
          RecoveryVault(
            questionId: v.questionId,
            salt: salt ?? v.salt,
            iterations: iterations ?? v.iterations,
            nonce: v.nonce,
            cipher: v.cipher,
            mac: mac ?? v.mac,
          );
      expect(openPassword(with_(salt: '***not base64***'), 'May 14, 2001'),
          isNull);
      expect(openPassword(with_(mac: ''), 'May 14, 2001'), isNull);
      expect(openPassword(with_(iterations: 1), 'May 14, 2001'), isNull);
      expect(openPassword(with_(iterations: 999999999), 'May 14, 2001'),
          isNull);
    });

    test('it can be stored as a map and read back', () {
      final v = _vault();
      final back = RecoveryVault.tryParse(
          Map<String, dynamic>.from(jsonDecode(jsonEncode(v.toMap())) as Map));
      expect(back, isNotNull);
      expect(openPassword(back!, 'May 14, 2001'), 'my-secret-pass');
      expect(back.questionId, 'birthday');
      expect(back.iterations, _fast);
    });

    test('a missing or incomplete document is not a vault', () {
      expect(RecoveryVault.tryParse(null), isNull);
      expect(RecoveryVault.tryParse({'questionId': 'birthday'}), isNull);
      final broken = Map<String, dynamic>.from(_vault().toMap())
        ..['iterations'] = 'many';
      expect(RecoveryVault.tryParse(broken), isNull);
    });
  });
}
