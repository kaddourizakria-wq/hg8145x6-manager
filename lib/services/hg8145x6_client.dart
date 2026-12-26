import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../models/router_models.dart';

class RawHttpResponse {
  const RawHttpResponse({
    required this.statusCode,
    required this.headers,
    required this.setCookies,
    required this.bodyBytes,
    required this.usedRawSocket,
  });

  final int statusCode;
  final Map<String, String> headers;
  final List<String> setCookies;
  final List<int> bodyBytes;
  final bool usedRawSocket;

  String get bodyText => decodeRouterBytes(bodyBytes);

  String? header(String name) => headers[name.toLowerCase()];

  static String decodeRouterBytes(List<int> bytes) {
    var start = 0;
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      start = 3;
    }
    final slice = start == 0 ? bytes : bytes.sublist(start);
    try {
      return utf8.decode(slice, allowMalformed: true);
    } catch (_) {
      return latin1.decode(slice, allowInvalid: true);
    }
  }
}

class _LoginStrategy {
  const _LoginStrategy({
    required this.name,
    required this.scheme,
    required this.tokenMethod,
    required this.useCookieAuth,
    required this.base64Password,
  });

  final String name;
  final String scheme;
  final String tokenMethod;
  final bool useCookieAuth;
  final bool base64Password;
}

/// Hardened HTTP/HTTPS client for Huawei OptiXstar HG8145X6 / EchoLife ONTs.
///
/// Key fixes compared to naive implementations:
/// 1. Forces `Connection: close` and `persistentConnection = false` to avoid
///    Huawei's embedded HTTP server returning empty headers on keep-alive reuse.
/// 2. Falls back to a raw Socket/SecureSocket HTTP parser whenever `dart:io`
///    `HttpClient` throws on malformed headers / missing reason phrases.
/// 3. Strips UTF-8 BOM (`\uFEFF`), null bytes, and whitespace from
///    `/asp/GetRandCount.asp` before submitting `x.X_HW_Token`.
/// 4. Supports both Huawei auth protocols:
///    - Cookie auth (`Cookie: Cookie=UserName:...:PassWord:...:Language:english:id=-1`)
///    - Form auth (`UserName=...&PassWord=...&Language=english&x.X_HW_Token=...`
///      with `Cookie: body:Language:english:id=-1`)
/// 5. Parses multi-value `Set-Cookie` headers properly, extracts JS cookies if
///    present, and verifies the session against a protected page.
/// 6. Inspects the full HTML response body (instead of truncating at DOCTYPE)
///    to identify wrong credentials, lockouts, active sessions, or redirects,
///    and stops immediately on lockout / bad credentials to avoid blocking the user.
class Hg8145x6Client {
  Hg8145x6Client({this.timeout = const Duration(seconds: 7)});

  final Duration timeout;
  String? _baseUrl;
  String? _allowedHost;
  final Map<String, String> _cookieJar = <String, String>{};

  String? get baseUrl => _baseUrl;
  String? get cookieHeader {
    if (_cookieJar.isEmpty) return null;
    return _cookieJar.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }

  static const String _browserUserAgent =
      'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';

  static final List<_LoginStrategy> _strategies = [
    const _LoginStrategy(
      name: 'S1:cookie-POST',
      scheme: 'http',
      tokenMethod: 'POST',
      useCookieAuth: true,
      base64Password: true,
    ),
    const _LoginStrategy(
      name: 'S2:form-POST',
      scheme: 'http',
      tokenMethod: 'POST',
      useCookieAuth: false,
      base64Password: true,
    ),
    const _LoginStrategy(
      name: 'S3:cookie-GET',
      scheme: 'http',
      tokenMethod: 'GET',
      useCookieAuth: true,
      base64Password: true,
    ),
    const _LoginStrategy(
      name: 'S4:form-GET',
      scheme: 'http',
      tokenMethod: 'GET',
      useCookieAuth: false,
      base64Password: true,
    ),
    const _LoginStrategy(
      name: 'S5:tls-cookie-POST',
      scheme: 'https',
      tokenMethod: 'POST',
      useCookieAuth: true,
      base64Password: true,
    ),
    const _LoginStrategy(
      name: 'S6:tls-form-POST',
      scheme: 'https',
      tokenMethod: 'POST',
      useCookieAuth: false,
      base64Password: true,
    ),
  ];

  Future<RouterLoginResult> login(RouterCredentials creds) async {
    final host = creds.cleanHost;
    if (host.isEmpty) {
      return const RouterLoginResult(
        success: false,
        outcome: AuthAttemptOutcome.networkError,
        messageAr: 'أدخل عنوان IP صالح للراوتر (مثال: 192.168.100.1).',
        attempts: [],
      );
    }

    _allowedHost = host;
    _cookieJar.clear();
    final attempts = <AuthAttemptLog>[];
    var sawCredentialError = false;
    var sawLockout = false;
    var sawAlreadyLoggedIn = false;
    var lastClueMessage =
        'لم يتم العثور على جلسة دخول صالحة. تحقق من الاتصال بواي فاي الراوتر وبيانات الدخول.';

    for (final strategy in _strategies) {
      _cookieJar.clear();
      final scheme = strategy.scheme;
      final port = scheme == 'https' ? 443 : 80;
      final origin = '$scheme://$host';
      final referer = '$origin/';

      try {
        // Step 1: Fetch fresh anti-CSRF random token from GetRandCount.asp
        final tokenResp = await sendRequest(
          method: strategy.tokenMethod,
          scheme: scheme,
          host: host,
          port: port,
          path: '/asp/GetRandCount.asp',
          headers: {
            'User-Agent': _browserUserAgent,
            'Accept': '*/*',
            'Accept-Encoding': 'identity',
            'X-Requested-With': 'XMLHttpRequest',
            'Origin': origin,
            'Referer': referer,
            'Connection': 'close',
          },
          body: strategy.tokenMethod == 'POST' ? '' : null,
        );

        _mergeSetCookies(tokenResp.setCookies);
        final token = extractCleanToken(tokenResp.bodyText);

        if (tokenResp.statusCode != 200 || token == null || token.isEmpty) {
          final diag = diagnoseLoginHtml(tokenResp.bodyText);
          attempts.add(
            AuthAttemptLog(
              strategyName: strategy.name,
              scheme: scheme,
              tokenStatus:
                  '${tokenResp.statusCode}${tokenResp.usedRawSocket ? "(raw)" : ""}',
              loginStatus: 'skip',
              hasCookie: _cookieJar.isNotEmpty,
              bodyLength: tokenResp.bodyBytes.length,
              outcome: AuthAttemptOutcome.tokenFailed,
              summary: 'تعذر استخراج التوكن',
              htmlClue: diag.clue,
            ),
          );
          if (tokenResp.statusCode == 0) {
            continue;
          }
          lastClueMessage =
              'تعذر قراءة رمز الأمان (GetRandCount.asp). قد يكون الراوتر لا يدعم HTTP أو جلسة أخرى مفتوحة.';
          continue;
        }

        // Step 2: Prepare login request matching the firmware strategy
        final passwordValue = strategy.base64Password
            ? base64Encode(utf8.encode(creds.password))
            : creds.password;

        final String loginCookie;
        final String loginBody;
        if (strategy.useCookieAuth) {
          // Exact format expected by newer HG8145X6 / OptiXstar firmwares.
          loginCookie =
              'Cookie=UserName:${creds.username}:PassWord:$passwordValue:Language:english:id=-1';
          loginBody = 'x.X_HW_Token=${Uri.encodeQueryComponent(token)}';
        } else {
          // Classic form-encoded format used on V5R019/R020 firmwares.
          loginCookie = 'body:Language:english:id=-1';
          loginBody = [
            'UserName=${Uri.encodeQueryComponent(creds.username)}',
            'PassWord=${Uri.encodeQueryComponent(passwordValue)}',
            'Language=english',
            'x.X_HW_Token=${Uri.encodeQueryComponent(token)}',
          ].join('&');
        }

        final combinedCookie = _cookieJar.isEmpty
            ? loginCookie
            : '$loginCookie; ${cookieHeader!}';

        final loginResp = await sendRequest(
          method: 'POST',
          scheme: scheme,
          host: host,
          port: port,
          path: '/login.cgi',
          headers: {
            'User-Agent': _browserUserAgent,
            'Accept':
                'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
            'Accept-Encoding': 'identity',
            'Content-Type': 'application/x-www-form-urlencoded',
            'Origin': origin,
            'Referer': referer,
            'Cookie': combinedCookie,
            'Connection': 'close',
          },
          body: loginBody,
        );

        _mergeSetCookies(loginResp.setCookies);
        final diag = diagnoseLoginHtml(loginResp.bodyText);
        if (diag.jsCookie != null && diag.jsCookie!.isNotEmpty) {
          _mergeSetCookies([diag.jsCookie!]);
        }

        final location = loginResp.header('location') ?? diag.redirectTarget;
        final looksRedirectedToApp =
            location != null &&
            (location.contains('index.asp') ||
                location.contains('frame.asp') ||
                location.contains('mainpage.asp') ||
                location.contains('CustomApp'));

        final hasSessionCookie =
            _cookieJar.containsKey('sid') ||
            _cookieJar.keys.any((k) => k.toLowerCase().contains('sid')) ||
            _cookieJar.isNotEmpty;

        // Check explicit failure clues first so we don't mistakenly accept a failed page.
        if (diag.outcome == AuthAttemptOutcome.lockedOut) {
          sawLockout = true;
          lastClueMessage = diag.messageAr;
          attempts.add(
            AuthAttemptLog(
              strategyName: strategy.name,
              scheme: scheme,
              tokenStatus:
                  '${tokenResp.statusCode}${tokenResp.usedRawSocket ? "(raw)" : ""}',
              loginStatus:
                  '${loginResp.statusCode}${loginResp.usedRawSocket ? "(raw)" : ""}',
              hasCookie: hasSessionCookie,
              bodyLength: loginResp.bodyBytes.length,
              outcome: AuthAttemptOutcome.lockedOut,
              summary: diag.messageAr,
              htmlClue: diag.clue,
              loginTimes: diag.loginTimes,
              lockLeftSeconds: diag.lockLeftSeconds,
              redirectTarget: location,
            ),
          );
          break; // Never keep hitting a locked router.
        }

        if (diag.outcome == AuthAttemptOutcome.alreadyLoggedIn) {
          sawAlreadyLoggedIn = true;
          lastClueMessage = diag.messageAr;
          attempts.add(
            AuthAttemptLog(
              strategyName: strategy.name,
              scheme: scheme,
              tokenStatus: '${tokenResp.statusCode}',
              loginStatus: '${loginResp.statusCode}',
              hasCookie: hasSessionCookie,
              bodyLength: loginResp.bodyBytes.length,
              outcome: AuthAttemptOutcome.alreadyLoggedIn,
              summary: diag.messageAr,
              htmlClue: diag.clue,
              redirectTarget: location,
            ),
          );
          break;
        }

        if (hasSessionCookie || looksRedirectedToApp) {
          // Step 3: Confirm session actually grants access to a protected page.
          final verified = await _verifySession(
            scheme: scheme,
            host: host,
            port: port,
          );
          if (verified.$1) {
            _baseUrl = origin;
            attempts.add(
              AuthAttemptLog(
                strategyName: strategy.name,
                scheme: scheme,
                tokenStatus: '${tokenResp.statusCode}',
                loginStatus: '${loginResp.statusCode}',
                hasCookie: hasSessionCookie,
                bodyLength: loginResp.bodyBytes.length,
                outcome: AuthAttemptOutcome.success,
                summary: 'تم تسجيل الدخول وتأكيد الجلسة بنجاح',
                htmlClue: diag.clue,
                redirectTarget: location,
              ),
            );
            return RouterLoginResult(
              success: true,
              outcome: AuthAttemptOutcome.success,
              messageAr: 'تم الاتصال بنجاح بالراوتر ${verified.$2 ?? "HG8145X6"}.',
              attempts: attempts,
              baseUrl: origin,
              sessionCookie: cookieHeader,
              usedStrategy: strategy.name,
              detectedModel: verified.$2,
            );
          }
        }

        if (diag.outcome == AuthAttemptOutcome.invalidCredentials) {
          sawCredentialError = true;
          lastClueMessage = diag.messageAr;
          attempts.add(
            AuthAttemptLog(
              strategyName: strategy.name,
              scheme: scheme,
              tokenStatus: '${tokenResp.statusCode}',
              loginStatus: '${loginResp.statusCode}',
              hasCookie: hasSessionCookie,
              bodyLength: loginResp.bodyBytes.length,
              outcome: AuthAttemptOutcome.invalidCredentials,
              summary: diag.messageAr,
              htmlClue: diag.clue,
              loginTimes: diag.loginTimes,
              redirectTarget: location,
            ),
          );
          // Only stop on invalidCredentials after we've tested both cookie-POST & form-POST
          // once so firmware auth-mode mismatch isn't mistaken for a wrong password.
          if (strategy.name.startsWith('S2:')) {
            break;
          }
          continue;
        }

        lastClueMessage = diag.messageAr;
        attempts.add(
          AuthAttemptLog(
            strategyName: strategy.name,
            scheme: scheme,
            tokenStatus:
                '${tokenResp.statusCode}${tokenResp.usedRawSocket ? "(raw)" : ""}',
            loginStatus:
                '${loginResp.statusCode}${loginResp.usedRawSocket ? "(raw)" : ""}',
            hasCookie: hasSessionCookie,
            bodyLength: loginResp.bodyBytes.length,
            outcome: AuthAttemptOutcome.noSessionCookie,
            summary: diag.messageAr,
            htmlClue: diag.clue,
            loginTimes: diag.loginTimes,
            lockLeftSeconds: diag.lockLeftSeconds,
            redirectTarget: location,
          ),
        );
      } catch (e) {
        final msg = e.toString().replaceAll('\n', ' ');
        final shortErr = msg.length > 72 ? '${msg.substring(0, 72)}...' : msg;
        attempts.add(
          AuthAttemptLog(
            strategyName: strategy.name,
            scheme: scheme,
            tokenStatus: 'err',
            loginStatus: 'skip',
            hasCookie: false,
            bodyLength: 0,
            outcome: AuthAttemptOutcome.networkError,
            summary: shortErr,
            htmlClue: shortErr,
          ),
        );
      }
    }

    final finalOutcome = sawLockout
        ? AuthAttemptOutcome.lockedOut
        : sawAlreadyLoggedIn
            ? AuthAttemptOutcome.alreadyLoggedIn
            : sawCredentialError
                ? AuthAttemptOutcome.invalidCredentials
                : attempts.every((a) => a.outcome == AuthAttemptOutcome.networkError)
                    ? AuthAttemptOutcome.networkError
                    : AuthAttemptOutcome.noSessionCookie;

    return RouterLoginResult(
      success: false,
      outcome: finalOutcome,
      messageAr: lastClueMessage,
      attempts: attempts,
    );
  }

  Future<(bool, String?)> _verifySession({
    required String scheme,
    required String host,
    required int port,
  }) async {
    final paths = [
      '/index.asp',
      '/html/ssmp/deviceinfo/deviceinfo.asp',
      '/frame.asp',
    ];
    for (final path in paths) {
      try {
        final resp = await sendRequest(
          method: 'GET',
          scheme: scheme,
          host: host,
          port: port,
          path: path,
          headers: {
            'User-Agent': _browserUserAgent,
            'Accept': 'text/html,*/*',
            'Accept-Encoding': 'identity',
            'Cookie': ?cookieHeader,
            'Referer': '$scheme://$host/',
            'Connection': 'close',
          },
        );
        final body = resp.bodyText;
        final isLoginPage =
            body.contains('login.cgi') ||
            body.contains('GetRandCount.asp') ||
            body.contains('txt_Username') ||
            body.contains('txt_Password');
        if (resp.statusCode == 200 && body.length > 200 && !isLoginPage) {
          final modelMatch = RegExp(
            r'''ProductName\s*=\s*['"]([^'"]+)['"]''',
          ).firstMatch(body);
          return (true, modelMatch?.group(1));
        }
      } catch (_) {
        // Try next verification path.
      }
    }
    return (false, null);
  }

  Future<RouterStatusInfo?> fetchLiveStatus() async {
    final origin = _baseUrl;
    if (origin == null || cookieHeader == null) return null;
    final uri = Uri.parse(origin);
    final port = uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 80);

    try {
      final devResp = await sendRequest(
        method: 'GET',
        scheme: uri.scheme,
        host: uri.host,
        port: port,
        path: '/html/ssmp/deviceinfo/deviceinfo.asp',
        headers: {
          'User-Agent': _browserUserAgent,
          'Accept-Encoding': 'identity',
          'Cookie': cookieHeader!,
          'Connection': 'close',
        },
      );
      final opticResp = await sendRequest(
        method: 'GET',
        scheme: uri.scheme,
        host: uri.host,
        port: port,
        path: '/html/amp/opticinfo/opticinfo.asp',
        headers: {
          'User-Agent': _browserUserAgent,
          'Accept-Encoding': 'identity',
          'Cookie': cookieHeader!,
          'Connection': 'close',
        },
      );

      final devBody = devResp.bodyText;
      final opticBody = opticResp.bodyText;

      String pickVar(String name, String source, String fallback) {
        final m = RegExp(
          '''$name\\s*=\\s*['"]([^'"]+)['"]''',
        ).firstMatch(source);
        return m?.group(1) ?? fallback;
      }

      double parseOptic(int index, double fallback) {
        final m = RegExp(
          r'new\s+stOpticInfo\(([^)]+)\)',
        ).firstMatch(opticBody);
        if (m == null) return fallback;
        final cols = m
            .group(1)!
            .split(',')
            .map((e) => e.trim().replaceAll('"', '').replaceAll("'", ''))
            .toList();
        if (index >= cols.length) return fallback;
        return double.tryParse(cols[index]) ?? fallback;
      }

      return RouterStatusInfo(
        model: pickVar('ProductName', devBody, 'HG8145X6'),
        serialNumber: pickVar('SerialNumber', devBody, 'غير متاح'),
        softwareVersion: pickVar('SoftWareVersion', devBody, 'غير متاح'),
        hardwareVersion: pickVar('HardWareVersion', devBody, 'غير متاح'),
        uptime: 'متصل بالراوتر',
        downloadMbps: 0,
        uploadMbps: 0,
        wanIp: uri.host,
        rxPowerDbm: parseOptic(2, -19.0),
        txPowerDbm: parseOptic(1, 2.2),
        temperatureC: parseOptic(4, 42.0),
        voltageV: parseOptic(5, 3300) / 1000.0,
        cpuPercent: 0,
        memoryPercent: 0,
        isDemo: false,
      );
    } catch (_) {
      return null;
    }
  }

  /// Sends a single non-keep-alive HTTP/HTTPS request, automatically falling
  /// back to a raw Socket HTTP parser if `dart:io` rejects malformed Huawei headers.
  Future<RawHttpResponse> sendRequest({
    required String method,
    required String scheme,
    required String host,
    required int port,
    required String path,
    required Map<String, String> headers,
    String? body,
  }) async {
    try {
      return await _sendWithHttpClient(
        method: method,
        scheme: scheme,
        host: host,
        port: port,
        path: path,
        headers: headers,
        body: body,
      );
    } on HttpException {
      return _sendWithRawSocket(
        method: method,
        scheme: scheme,
        host: host,
        port: port,
        path: path,
        headers: headers,
        body: body,
      );
    }
  }

  Future<RawHttpResponse> _sendWithHttpClient({
    required String method,
    required String scheme,
    required String host,
    required int port,
    required String path,
    required Map<String, String> headers,
    String? body,
  }) async {
    final client = HttpClient();
    client.connectionTimeout = timeout;
    client.idleTimeout = const Duration(seconds: 2);
    client.autoUncompress = false;
    // Allow self-signed certificate strictly for the user-configured local router host.
    client.badCertificateCallback = (cert, certHost, certPort) {
      return certHost == _allowedHost && _isPrivateOrLocalHost(certHost);
    };

    try {
      final uri = Uri(scheme: scheme, host: host, port: port, path: path);
      final req = await client.openUrl(method, uri).timeout(timeout);
      req.followRedirects = false;
      req.persistentConnection = false;

      headers.forEach((key, value) {
        if (key.toLowerCase() == 'host') return;
        req.headers.set(key, value, preserveHeaderCase: true);
      });

      if (body != null) {
        final bytes = utf8.encode(body);
        req.headers.contentLength = bytes.length;
        req.add(bytes);
      }

      final resp = await req.close().timeout(timeout);
      final bodyBytes = await _readAllBytes(resp).timeout(timeout);

      final headerMap = <String, String>{};
      final setCookies = <String>[];
      resp.headers.forEach((name, values) {
        final lower = name.toLowerCase();
        if (lower == 'set-cookie') {
          setCookies.addAll(values);
        } else {
          headerMap[lower] = values.join(', ');
        }
      });

      return RawHttpResponse(
        statusCode: resp.statusCode,
        headers: headerMap,
        setCookies: setCookies,
        bodyBytes: bodyBytes,
        usedRawSocket: false,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Lenient raw socket HTTP/1.1 client for embedded Huawei servers that send
  /// empty headers, missing reason phrases, or close before Content-Length.
  Future<RawHttpResponse> _sendWithRawSocket({
    required String method,
    required String scheme,
    required String host,
    required int port,
    required String path,
    required Map<String, String> headers,
    String? body,
  }) async {
    Socket socket;
    if (scheme == 'https') {
      socket = await SecureSocket.connect(
        host,
        port,
        timeout: timeout,
        onBadCertificate: (_) => host == _allowedHost && _isPrivateOrLocalHost(host),
      );
    } else {
      socket = await Socket.connect(host, port, timeout: timeout);
    }

    try {
      final bodyBytes = body != null ? utf8.encode(body) : const <int>[];
      final hostHeader = (port == 80 || port == 443) ? host : '$host:$port';
      final buffer = StringBuffer()
        ..write('$method $path HTTP/1.1\r\n')
        ..write('Host: $hostHeader\r\n');

      headers.forEach((k, v) {
        final lower = k.toLowerCase();
        if (lower == 'host' || lower == 'content-length') return;
        buffer.write('$k: $v\r\n');
      });
      if (body != null) {
        buffer.write('Content-Length: ${bodyBytes.length}\r\n');
      }
      buffer.write('\r\n');

      socket.add(ascii.encode(buffer.toString()));
      if (bodyBytes.isNotEmpty) {
        socket.add(bodyBytes);
      }
      await socket.flush();

      final raw = BytesBuilder(copy: false);
      await for (final chunk in socket.timeout(timeout)) {
        raw.add(chunk);
      }
      return parseRawHttpResponse(raw.takeBytes());
    } finally {
      socket.destroy();
    }
  }

  static RawHttpResponse parseRawHttpResponse(Uint8List bytes) {
    if (bytes.isEmpty) {
      return const RawHttpResponse(
        statusCode: 0,
        headers: {},
        setCookies: [],
        bodyBytes: [],
        usedRawSocket: true,
      );
    }

    var sepIndex = -1;
    var sepLen = 4;
    for (var i = 0; i < bytes.length - 1; i++) {
      if (i <= bytes.length - 4 &&
          bytes[i] == 13 &&
          bytes[i + 1] == 10 &&
          bytes[i + 2] == 13 &&
          bytes[i + 3] == 10) {
        sepIndex = i;
        sepLen = 4;
        break;
      }
      if (bytes[i] == 10 && bytes[i + 1] == 10) {
        sepIndex = i;
        sepLen = 2;
        break;
      }
    }

    if (sepIndex == -1) {
      final text = RawHttpResponse.decodeRouterBytes(bytes);
      final looksHtml = text.contains('<html') || text.contains('<!DOCTYPE');
      return RawHttpResponse(
        statusCode: looksHtml ? 200 : 0,
        headers: const {},
        setCookies: const [],
        bodyBytes: bytes,
        usedRawSocket: true,
      );
    }

    final headerText = latin1.decode(bytes.sublist(0, sepIndex), allowInvalid: true);
    final bodyBytes = bytes.sublist(sepIndex + sepLen);
    final lines = headerText.split(RegExp(r'\r?\n'));
    var statusCode = 0;
    if (lines.isNotEmpty) {
      final statusMatch = RegExp(r'HTTP/\d\.\d\s+(\d{3})').firstMatch(lines.first);
      if (statusMatch != null) {
        statusCode = int.tryParse(statusMatch.group(1)!) ?? 0;
      }
    }

    final headers = <String, String>{};
    final setCookies = <String>[];
    for (var i = 1; i < lines.length; i++) {
      final line = lines[i];
      final colon = line.indexOf(':');
      if (colon <= 0) continue;
      final name = line.substring(0, colon).trim().toLowerCase();
      final value = line.substring(colon + 1).trim();
      if (name == 'set-cookie') {
        setCookies.add(value);
      } else {
        headers[name] = value;
      }
    }

    return RawHttpResponse(
      statusCode: statusCode,
      headers: headers,
      setCookies: setCookies,
      bodyBytes: bodyBytes,
      usedRawSocket: true,
    );
  }

  /// Strips UTF-8 BOM, null bytes, quotes, and rejects HTML error bodies.
  static String? extractCleanToken(String raw) {
    final cleaned = raw
        .replaceAll('\uFEFF', '')
        .replaceAll('\u0000', '')
        .trim();
    if (cleaned.isEmpty) return null;
    if (cleaned.startsWith('<') || cleaned.toLowerCase().contains('<html')) {
      return null;
    }
    if (cleaned.length > 128) return null;
    // Strip surrounding quotes if present.
    if ((cleaned.startsWith('"') && cleaned.endsWith('"')) ||
        (cleaned.startsWith("'") && cleaned.endsWith("'"))) {
      return cleaned.substring(1, cleaned.length - 1).trim();
    }
    return cleaned;
  }

  /// Extracts meaningful failure clues from Huawei HG8145X6 HTML login responses
  /// instead of stopping at the XHTML DOCTYPE header.
  static HtmlLoginDiagnosis diagnoseLoginHtml(String html) {
    final lower = html.toLowerCase();

    final loginTimesMatch = RegExp(
      r'''var\s+logintimes\s*=\s*['"]?(\d+)''',
      caseSensitive: false,
    ).firstMatch(html);
    final loginTimes = loginTimesMatch != null
        ? int.tryParse(loginTimesMatch.group(1)!)
        : null;

    final lockTimeMatch = RegExp(
      r'''var\s+locklefttime\s*=\s*['"]?(\d+)''',
      caseSensitive: false,
    ).firstMatch(html);
    final lockLeftSeconds = lockTimeMatch != null
        ? int.tryParse(lockTimeMatch.group(1)!)
        : null;

    final errCodeMatch = RegExp(
      r'''(?:var\s+)?errcode\s*=\s*['"]?([a-z0-9_-]+)''',
      caseSensitive: false,
    ).firstMatch(html);

    final redirectMatch = RegExp(
      r'''(?:window|top|self)?\.?location(?:\.href)?\s*=\s*['"]([^'"]+)['"]|location\.replace\(['"]([^'"]+)['"]\)''',
      caseSensitive: false,
    ).firstMatch(html);
    final redirectTarget = redirectMatch?.group(1) ?? redirectMatch?.group(2);

    final jsCookieMatch = RegExp(
      r'''document\.cookie\s*=\s*['"]([^'"]*sid=[^'"]+)['"]''',
      caseSensitive: false,
    ).firstMatch(html);
    final jsCookie = jsCookieMatch?.group(1);

    if (lockLeftSeconds != null && lockLeftSeconds > 0 ||
        lower.contains('too many times') ||
        lower.contains('has been locked') ||
        lower.contains('try again after') ||
        lower.contains('errloginlock')) {
      final secs = lockLeftSeconds ?? 60;
      return HtmlLoginDiagnosis(
        outcome: AuthAttemptOutcome.lockedOut,
        clue: 'locked(${secs}s)',
        messageAr:
            'تم قفل تسجيل الدخول مؤقتاً بسبب محاولات خاطئة متكررة. انتظر $secs ثانية ثم أعد المحاولة.',
        loginTimes: loginTimes,
        lockLeftSeconds: secs,
        redirectTarget: redirectTarget,
        jsCookie: jsCookie,
      );
    }

    if (lower.contains('already logged') ||
        lower.contains('another user') ||
        lower.contains('repeat login') ||
        lower.contains('has logged in')) {
      return HtmlLoginDiagnosis(
        outcome: AuthAttemptOutcome.alreadyLoggedIn,
        clue: 'already-logged-in',
        messageAr:
            'يوجد مستخدم آخر مسجّل الدخول حالياً على الراوتر. أغلق جلسة المتصفح أو انتظر قليلاً ثم أعد المحاولة.',
        loginTimes: loginTimes,
        redirectTarget: redirectTarget,
        jsCookie: jsCookie,
      );
    }

    if (lower.contains('incorrect') ||
        lower.contains('wrong password') ||
        lower.contains('invalid password') ||
        lower.contains('account or password') ||
        lower.contains('combination is incorrect') ||
        (loginTimes != null && loginTimes > 0)) {
      final attemptNote =
          loginTimes != null ? ' (عدد المحاولات الفاشلة: $loginTimes)' : '';
      return HtmlLoginDiagnosis(
        outcome: AuthAttemptOutcome.invalidCredentials,
        clue: 'bad-creds${errCodeMatch != null ? ":${errCodeMatch.group(1)}" : ""}',
        messageAr:
            'اسم المستخدم أو كلمة المرور غير صحيحة$attemptNote. تأكد من البيانات المكتوبة خلف الراوتر.',
        loginTimes: loginTimes,
        redirectTarget: redirectTarget,
        jsCookie: jsCookie,
      );
    }

    final titleMatch = RegExp(
      r'<title[^>]*>([^<]+)</title>',
      caseSensitive: false,
    ).firstMatch(html);
    final alertMatch = RegExp(
      r'''alert\s*\(\s*['"]([^'"]+)['"]\s*\)''',
      caseSensitive: false,
    ).firstMatch(html);

    final clueParts = <String>[];
    if (errCodeMatch != null) clueParts.add('err=${errCodeMatch.group(1)}');
    if (alertMatch != null) clueParts.add('alert=${alertMatch.group(1)}');
    if (titleMatch != null) clueParts.add('title=${titleMatch.group(1)!.trim()}');
    if (redirectTarget != null) clueParts.add('loc=$redirectTarget');
    if (clueParts.isEmpty) {
      clueParts.add('html/len${html.length}');
    }

    return HtmlLoginDiagnosis(
      outcome: AuthAttemptOutcome.noSessionCookie,
      clue: clueParts.join(','),
      messageAr:
          'أرجع الراوتر صفحة HTML بدون جلسة صالحة (بدون Set-Cookie). راجع التشخيص أدناه للتفاصيل.',
      loginTimes: loginTimes,
      lockLeftSeconds: lockLeftSeconds,
      redirectTarget: redirectTarget,
      jsCookie: jsCookie,
    );
  }

  void _mergeSetCookies(List<String> rawHeaders) {
    for (final raw in rawHeaders) {
      final firstPart = raw.split(';').first.trim();
      final eq = firstPart.indexOf('=');
      if (eq <= 0) continue;
      final name = firstPart.substring(0, eq).trim();
      final value = firstPart.substring(eq + 1).trim();
      if (name.isEmpty) continue;
      if (value.isEmpty) {
        _cookieJar.remove(name);
      } else {
        _cookieJar[name] = value;
      }
    }
  }

  static bool _isPrivateOrLocalHost(String host) {
    final ip = InternetAddress.tryParse(host);
    if (ip == null) {
      return host == 'localhost' || host.endsWith('.local');
    }
    if (ip.type != InternetAddressType.IPv4) return false;
    final b = ip.rawAddress;
    return b[0] == 10 ||
        b[0] == 127 ||
        (b[0] == 172 && b[1] >= 16 && b[1] <= 31) ||
        (b[0] == 192 && b[1] == 168);
  }

  static Future<List<int>> _readAllBytes(HttpClientResponse resp) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in resp) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }
}
