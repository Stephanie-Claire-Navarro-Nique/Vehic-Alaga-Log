import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/account_label.dart';

void main() {
  test('a username account shows only the username', () {
    expect(accountLabel(email: 'juan@vehic-alaga.app'), 'juan');
    expect(accountLabel(email: 'Juan_01@VEHIC-ALAGA.APP'), 'Juan_01');
  });

  test('a Google account shows its email', () {
    expect(
      accountLabel(email: 'juan@gmail.com', displayName: 'Juan Dela Cruz'),
      'juan@gmail.com',
    );
  });

  test('without an email the display name is used', () {
    expect(accountLabel(email: null, displayName: ' Juan '), 'Juan');
    expect(accountLabel(email: '', displayName: null), '');
  });

  test('a look-alike domain is not treated as a username account', () {
    expect(accountLabel(email: 'juan@notvehic-alaga.app'),
        'juan@notvehic-alaga.app');
  });
}
