import 'package:flutter/foundation.dart';

@immutable
class RouterCredentials {
  const RouterCredentials({
    required this.host,
    required this.username,
    required this.password,
  });

  final String host;
  final String username;
  final String password;

  String get cleanHost {
    var h = host.trim();
    h = h.replaceFirst(RegExp(r'^https?://', caseSensitive: false), '');
    final slashIdx = h.indexOf('/');
    if (slashIdx != -1) {
      h = h.substring(0, slashIdx);
    }
    return h;
  }
}

enum AuthAttemptOutcome {
  success,
  invalidCredentials,
  lockedOut,
  alreadyLoggedIn,
  noSessionCookie,
  tokenFailed,
  networkError,
}

@immutable
class AuthAttemptLog {
  const AuthAttemptLog({
    required this.strategyName,
    required this.scheme,
    required this.tokenStatus,
    required this.loginStatus,
    required this.hasCookie,
    required this.bodyLength,
    required this.outcome,
    required this.summary,
    this.htmlClue,
    this.loginTimes,
    this.lockLeftSeconds,
    this.redirectTarget,
  });

  final String strategyName;
  final String scheme;
  final String tokenStatus;
  final String loginStatus;
  final bool hasCookie;
  final int bodyLength;
  final AuthAttemptOutcome outcome;
  final String summary;
  final String? htmlClue;
  final int? loginTimes;
  final int? lockLeftSeconds;
  final String? redirectTarget;

  String toDiagnosticLine() {
    final ck = hasCookie ? 'ok' : 'none';
    final parts = <String>[
      '$strategyName($scheme):tok=$tokenStatus->login=$loginStatus',
      'ck=$ck',
      'len=$bodyLength',
    ];
    if (loginTimes != null) parts.add('tries=$loginTimes');
    if (lockLeftSeconds != null) parts.add('lock=${lockLeftSeconds}s');
    if (redirectTarget != null && redirectTarget!.isNotEmpty) {
      parts.add('loc=$redirectTarget');
    }
    if (htmlClue != null && htmlClue!.isNotEmpty) {
      parts.add('clue=$htmlClue');
    }
    return parts.join(' | ');
  }
}

@immutable
class RouterLoginResult {
  const RouterLoginResult({
    required this.success,
    required this.outcome,
    required this.messageAr,
    required this.attempts,
    this.baseUrl,
    this.sessionCookie,
    this.usedStrategy,
    this.detectedModel,
  });

  final bool success;
  final AuthAttemptOutcome outcome;
  final String messageAr;
  final List<AuthAttemptLog> attempts;
  final String? baseUrl;
  final String? sessionCookie;
  final String? usedStrategy;
  final String? detectedModel;

  String get diagnosticSummary =>
      attempts.map((a) => a.toDiagnosticLine()).join('\n');
}

@immutable
class HtmlLoginDiagnosis {
  const HtmlLoginDiagnosis({
    required this.outcome,
    required this.clue,
    required this.messageAr,
    this.loginTimes,
    this.lockLeftSeconds,
    this.redirectTarget,
    this.jsCookie,
  });

  final AuthAttemptOutcome outcome;
  final String clue;
  final String messageAr;
  final int? loginTimes;
  final int? lockLeftSeconds;
  final String? redirectTarget;
  final String? jsCookie;
}

@immutable
class RouterStatusInfo {
  const RouterStatusInfo({
    required this.model,
    required this.serialNumber,
    required this.softwareVersion,
    required this.hardwareVersion,
    required this.uptime,
    required this.downloadMbps,
    required this.uploadMbps,
    required this.wanIp,
    required this.rxPowerDbm,
    required this.txPowerDbm,
    required this.temperatureC,
    required this.voltageV,
    required this.cpuPercent,
    required this.memoryPercent,
    required this.isDemo,
  });

  final String model;
  final String serialNumber;
  final String softwareVersion;
  final String hardwareVersion;
  final String uptime;
  final double downloadMbps;
  final double uploadMbps;
  final String wanIp;
  final double rxPowerDbm;
  final double txPowerDbm;
  final double temperatureC;
  final double voltageV;
  final int cpuPercent;
  final int memoryPercent;
  final bool isDemo;

  String get opticalQualityAr {
    if (rxPowerDbm >= -23.0 && rxPowerDbm <= -8.0) return 'ممتازة';
    if (rxPowerDbm >= -26.5) return 'جيدة';
    if (rxPowerDbm >= -28.0) return 'ضعيفة';
    return 'حرجة';
  }
}

enum DeviceConnectionType { wifi5, wifi24, lan }

@immutable
class ConnectedDevice {
  const ConnectedDevice({
    required this.id,
    required this.name,
    required this.ip,
    required this.mac,
    required this.connection,
    required this.signalDbm,
    required this.linkSpeedMbps,
    required this.uptime,
    required this.isOnline,
    this.isBlocked = false,
    this.category = 'phone',
    this.dailyLimitHours,
  });

  final String id;
  final String name;
  final String ip;
  final String mac;
  final DeviceConnectionType connection;
  final int signalDbm;
  final int linkSpeedMbps;
  final String uptime;
  final bool isOnline;
  final bool isBlocked;
  final String category;
  final int? dailyLimitHours;

  ConnectedDevice copyWith({
    String? name,
    bool? isBlocked,
    int? dailyLimitHours,
  }) {
    return ConnectedDevice(
      id: id,
      name: name ?? this.name,
      ip: ip,
      mac: mac,
      connection: connection,
      signalDbm: signalDbm,
      linkSpeedMbps: linkSpeedMbps,
      uptime: uptime,
      isOnline: isOnline,
      isBlocked: isBlocked ?? this.isBlocked,
      category: category,
      dailyLimitHours: dailyLimitHours ?? this.dailyLimitHours,
    );
  }
}

@immutable
class WifiBandConfig {
  const WifiBandConfig({
    required this.bandLabel,
    required this.is5Ghz,
    required this.enabled,
    required this.ssid,
    required this.password,
    required this.hidden,
    required this.securityMode,
    required this.channel,
    required this.bandwidth,
    required this.wifi6Enabled,
  });

  final String bandLabel;
  final bool is5Ghz;
  final bool enabled;
  final String ssid;
  final String password;
  final bool hidden;
  final String securityMode;
  final String channel;
  final String bandwidth;
  final bool wifi6Enabled;

  String get qrPayload {
    final escSsid = _escapeWifiField(ssid);
    final escPass = _escapeWifiField(password);
    final auth = securityMode.toUpperCase().contains('OPEN') ? 'nopass' : 'WPA';
    final hiddenFlag = hidden ? 'true' : 'false';
    return 'WIFI:T:$auth;S:$escSsid;P:$escPass;H:$hiddenFlag;;';
  }

  static String _escapeWifiField(String value) {
    return value
        .replaceAll('\\', '\\\\')
        .replaceAll(';', '\\;')
        .replaceAll(',', '\\,')
        .replaceAll(':', '\\:');
  }

  WifiBandConfig copyWith({
    bool? enabled,
    String? ssid,
    String? password,
    bool? hidden,
    String? securityMode,
    String? channel,
    String? bandwidth,
    bool? wifi6Enabled,
  }) {
    return WifiBandConfig(
      bandLabel: bandLabel,
      is5Ghz: is5Ghz,
      enabled: enabled ?? this.enabled,
      ssid: ssid ?? this.ssid,
      password: password ?? this.password,
      hidden: hidden ?? this.hidden,
      securityMode: securityMode ?? this.securityMode,
      channel: channel ?? this.channel,
      bandwidth: bandwidth ?? this.bandwidth,
      wifi6Enabled: wifi6Enabled ?? this.wifi6Enabled,
    );
  }
}

@immutable
class ScheduleRule {
  const ScheduleRule({
    required this.id,
    required this.title,
    required this.targetName,
    required this.startTime,
    required this.endTime,
    required this.daysAr,
    required this.enabled,
    required this.isParental,
  });

  final String id;
  final String title;
  final String targetName;
  final String startTime;
  final String endTime;
  final String daysAr;
  final bool enabled;
  final bool isParental;

  ScheduleRule copyWith({bool? enabled}) {
    return ScheduleRule(
      id: id,
      title: title,
      targetName: targetName,
      startTime: startTime,
      endTime: endTime,
      daysAr: daysAr,
      enabled: enabled ?? this.enabled,
      isParental: isParental,
    );
  }
}

@immutable
class DiagnosticPingResult {
  const DiagnosticPingResult({
    required this.target,
    required this.avgMs,
    required this.packetLossPercent,
    required this.statusAr,
    required this.timestamp,
  });

  final String target;
  final int avgMs;
  final int packetLossPercent;
  final String statusAr;
  final String timestamp;
}
