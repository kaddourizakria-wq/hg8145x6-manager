import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hg8145x6_manager/main.dart';
import 'package:hg8145x6_manager/models/router_models.dart';
import 'package:hg8145x6_manager/services/hg8145x6_client.dart';

void main() {
  group('Hg8145x6Client token & raw HTTP parsing', () {
    test('strips UTF-8 BOM and null bytes from GetRandCount token', () {
      expect(
        Hg8145x6Client.extractCleanToken('\uFEFFabc123token\u0000\r\n'),
        'abc123token',
      );
      expect(
        Hg8145x6Client.extractCleanToken('"quoted-token"'),
        'quoted-token',
      );
      expect(
        Hg8145x6Client.extractCleanToken('<!DOCTYPE html><html></html>'),
        isNull,
      );
    });

    test('decodes raw EF BB BF BOM bytes cleanly', () {
      final rawBytes = <int>[0xEF, 0xBB, 0xBF, ...utf8.encode('9f8e7d')];
      expect(RawHttpResponse.decodeRouterBytes(rawBytes), '9f8e7d');
    });

    test('parses raw HTTP response with multiple Set-Cookie headers', () {
      final raw = 'HTTP/1.1 200 OK\r\n'
          'Set-Cookie: sid=; Path=/\r\n'
          'Set-Cookie: sid=xyz98765; Path=/; HttpOnly\r\n'
          'Content-Type: text/html\r\n'
          '\r\n'
          '<html><body>ok</body></html>';
      final parsed = Hg8145x6Client.parseRawHttpResponse(
        Uint8List.fromList(utf8.encode(raw)),
      );
      expect(parsed.statusCode, 200);
      expect(parsed.setCookies.length, 2);
      expect(parsed.bodyText, contains('ok'));
      expect(parsed.usedRawSocket, isTrue);
    });

    test('diagnoses wrong credentials and LoginTimes from XHTML body', () {
      const html = '''
<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">
<html><head><title>HG8145X6</title></head>
<script>
var LoginTimes = '2';
var errcode = '108001';
</script>
<body>The account or password combination is incorrect.</body></html>
''';
      final diag = Hg8145x6Client.diagnoseLoginHtml(html);
      expect(diag.outcome, AuthAttemptOutcome.invalidCredentials);
      expect(diag.loginTimes, 2);
      expect(diag.clue, contains('bad-creds:108001'));
    });

    test('diagnoses lockout with LockLeftTime and stops hammering router', () {
      const html = '''
<html><script>var LockLeftTime = 58;</script>
<body>You have failed too many times.</body></html>
''';
      final diag = Hg8145x6Client.diagnoseLoginHtml(html);
      expect(diag.outcome, AuthAttemptOutcome.lockedOut);
      expect(diag.lockLeftSeconds, 58);
      expect(diag.messageAr, contains('58'));
    });

    test('diagnoses already logged in state', () {
      const html = '<html><body>Another user has logged in.</body></html>';
      final diag = Hg8145x6Client.diagnoseLoginHtml(html);
      expect(diag.outcome, AuthAttemptOutcome.alreadyLoggedIn);
    });

    test('escapes Wi-Fi QR payload properly', () {
      const wifi = WifiBandConfig(
        bandLabel: '5 GHz',
        is5Ghz: true,
        enabled: true,
        ssid: 'Idoom;Home:5G',
        password: r'Pass\word,1',
        hidden: false,
        securityMode: 'WPA2/WPA3-PSK',
        channel: 'auto',
        bandwidth: '80 MHz',
        wifi6Enabled: true,
      );
      expect(
        wifi.qrPayload,
        r'WIFI:T:WPA;S:Idoom\;Home\:5G;P:Pass\\word\,1;H:false;;',
      );
    });
  });

  testWidgets('LoginScreen renders Arabic UI and enters Demo mode', (
    tester,
  ) async {
    await tester.pumpWidget(const Hg8145x6ManagerApp());
    expect(find.text('الدخول للوضع التجريبي الآن'), findsOneWidget);
    expect(find.text('تسجيل الدخول إلى HG8145X6'), findsOneWidget);

    await tester.tap(find.text('الدخول للوضع التجريبي الآن'));
    await tester.pumpAndSettle();

    expect(find.text('لوحة التحكم'), findsOneWidget);
    expect(find.text('OptiXstar HG8145X6'), findsOneWidget);
  });
}
