import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/demo_data.dart';
import '../models/router_models.dart';
import '../services/hg8145x6_client.dart';
import '../theme/app_theme.dart';
import 'qr_sheet.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.isDemo,
    required this.onLogout,
    this.client,
    this.loginResult,
  });

  final bool isDemo;
  final VoidCallback onLogout;
  final Hg8145x6Client? client;
  final RouterLoginResult? loginResult;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;
  late RouterStatusInfo _status;
  late List<ConnectedDevice> _devices;
  late WifiBandConfig _wifi24;
  late WifiBandConfig _wifi5;
  late List<ScheduleRule> _schedules;
  late List<DiagnosticPingResult> _pings;
  String _deviceFilter = 'all';
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _status = widget.isDemo
        ? DemoData.status
        : RouterStatusInfo(
            model: widget.loginResult?.detectedModel ?? 'OptiXstar HG8145X6',
            serialNumber: '—',
            softwareVersion: '—',
            hardwareVersion: '—',
            uptime: 'متصل بالراوتر',
            downloadMbps: 0,
            uploadMbps: 0,
            wanIp: widget.client?.baseUrl ?? '192.168.100.1',
            rxPowerDbm: -19.0,
            txPowerDbm: 2.2,
            temperatureC: 42.0,
            voltageV: 3.3,
            cpuPercent: 0,
            memoryPercent: 0,
            isDemo: false,
          );
    _devices = List<ConnectedDevice>.from(DemoData.devices);
    _wifi24 = DemoData.wifi24;
    _wifi5 = DemoData.wifi5;
    _schedules = List<ScheduleRule>.from(DemoData.schedules);
    _pings = List<DiagnosticPingResult>.from(DemoData.pings);

    if (!widget.isDemo && widget.client != null) {
      _refreshLiveStatus();
    }
  }

  Future<void> _refreshLiveStatus() async {
    if (widget.isDemo || widget.client == null) return;
    setState(() => _refreshing = true);
    final live = await widget.client!.fetchLiveStatus();
    if (!mounted) return;
    setState(() {
      _refreshing = false;
      if (live != null) _status = live;
    });
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final titles = [
      'لوحة التحكم',
      'الأجهزة المتصلة',
      'إعدادات واي فاي 6',
      'الجدولة والتحكم الأبوي',
      'التشخيص والأمان',
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titles[_tabIndex],
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: widget.isDemo ? AppColors.amber : AppColors.emerald,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  widget.isDemo
                      ? 'وضع تجريبي · Idoom Fibre 300 Mbps'
                      : 'متصل مباشر · ${_status.model}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'مشاركة QR',
            onPressed: () => showWifiQrSheet(
              context,
              wifi24: _wifi24,
              wifi5: _wifi5,
            ),
            icon: const Icon(Icons.qr_code_2_rounded, color: AppColors.cyan),
          ),
          IconButton(
            tooltip: 'خروج',
            onPressed: widget.onLogout,
            icon: const Icon(
              Icons.logout_rounded,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: [
          _buildDashboardTab(),
          _buildDevicesTab(),
          _buildWifiTab(),
          _buildScheduleTab(),
          _buildDiagnosticsTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Icon(Icons.devices_outlined),
            selectedIcon: Icon(Icons.devices_rounded),
            label: 'الأجهزة',
          ),
          NavigationDestination(
            icon: Icon(Icons.wifi_outlined),
            selectedIcon: Icon(Icons.wifi_rounded),
            label: 'واي فاي 6',
          ),
          NavigationDestination(
            icon: Icon(Icons.schedule_outlined),
            selectedIcon: Icon(Icons.schedule_rounded),
            label: 'الجدولة',
          ),
          NavigationDestination(
            icon: Icon(Icons.health_and_safety_outlined),
            selectedIcon: Icon(Icons.health_and_safety_rounded),
            label: 'التشخيص',
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardTab() {
    final activeDevices = _devices.where((d) => !d.isBlocked).length;
    return RefreshIndicator(
      onRefresh: () async {
        if (widget.isDemo) {
          await Future<void>.delayed(const Duration(milliseconds: 350));
        } else {
          await _refreshLiveStatus();
        }
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0D2B24), Color(0xFF0E1B2F)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.demoBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.router_rounded,
                      color: AppColors.emerald,
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _status.model,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.emerald.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        _status.opticalQualityAr,
                        style: const TextStyle(
                          color: AppColors.emerald,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _metricTile(
                        label: 'التحميل',
                        value: widget.isDemo
                            ? '${_status.downloadMbps.toStringAsFixed(1)} Mbps'
                            : 'Idoom Fibre',
                        icon: Icons.download_rounded,
                        color: AppColors.emerald,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _metricTile(
                        label: 'الرفع',
                        value: widget.isDemo
                            ? '${_status.uploadMbps.toStringAsFixed(1)} Mbps'
                            : 'GPON ONT',
                        icon: Icons.upload_rounded,
                        color: AppColors.cyan,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'مدة التشغيل: ${_status.uptime}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.55,
            children: [
              _statCard(
                'إشارة الألياف RX',
                '${_status.rxPowerDbm.toStringAsFixed(1)} dBm',
                Icons.sensors_rounded,
                AppColors.emerald,
              ),
              _statCard(
                'إشارة الإرسال TX',
                '${_status.txPowerDbm.toStringAsFixed(1)} dBm',
                Icons.wifi_tethering_rounded,
                AppColors.cyan,
              ),
              _statCard(
                'الأجهزة النشطة',
                '$activeDevices / ${_devices.length}',
                Icons.devices_rounded,
                AppColors.emerald,
              ),
              _statCard(
                'حرارة المودم',
                '${_status.temperatureC.toStringAsFixed(1)} °C',
                Icons.thermostat_rounded,
                AppColors.amber,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'معلومات الجهاز',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  _infoRow('عنوان WAN / المضيف', _status.wanIp),
                  _infoRow('الرقم التسلسلي', _status.serialNumber),
                  _infoRow('إصدار النظام', _status.softwareVersion),
                  _infoRow('إصدار العتاد', _status.hardwareVersion),
                  _infoRow('الجهد الكهربائي', '${_status.voltageV.toStringAsFixed(2)} V'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => showWifiQrSheet(
                    context,
                    wifi24: _wifi24,
                    wifi5: _wifi5,
                  ),
                  icon: const Icon(Icons.qr_code_2_rounded),
                  label: const Text('مشاركة QR'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _refreshing
                      ? null
                      : () {
                          if (widget.isDemo) {
                            _showSnack('تم تحديث القراءات التجريبية بنجاح');
                          } else {
                            _refreshLiveStatus();
                          }
                        },
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(_refreshing ? 'تحديث...' : 'تحديث الحالة'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDevicesTab() {
    final filtered = _devices.where((d) {
      if (_deviceFilter == '5g') return d.connection == DeviceConnectionType.wifi5;
      if (_deviceFilter == '24g') return d.connection == DeviceConnectionType.wifi24;
      if (_deviceFilter == 'lan') return d.connection == DeviceConnectionType.lan;
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          children: [
            _filterChip('الكل (${_devices.length})', 'all'),
            _filterChip('5 GHz', '5g'),
            _filterChip('2.4 GHz', '24g'),
            _filterChip('LAN', 'lan'),
          ],
        ),
        const SizedBox(height: 12),
        if (widget.isDemo)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text(
              'اضغط على المفتاح لحظر/السماح للجهاز (محاكاة في الوضع التجريبي).',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
            ),
          ),
        ...filtered.map((device) => _deviceCard(device)),
      ],
    );
  }

  Widget _deviceCard(ConnectedDevice device) {
    final connLabel = switch (device.connection) {
      DeviceConnectionType.wifi5 => 'Wi-Fi 5GHz',
      DeviceConnectionType.wifi24 => 'Wi-Fi 2.4GHz',
      DeviceConnectionType.lan => 'Ethernet LAN',
    };
    final iconData = switch (device.category) {
      'tv' => Icons.tv_rounded,
      'laptop' => Icons.laptop_rounded,
      'tablet' => Icons.tablet_android_rounded,
      'console' => Icons.sports_esports_rounded,
      'iot' => Icons.videocam_outlined,
      _ => Icons.smartphone_rounded,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: device.isBlocked
              ? AppColors.errorSurface
              : AppColors.surfaceAlt,
          child: Icon(
            iconData,
            color: device.isBlocked ? AppColors.errorText : AppColors.cyan,
          ),
        ),
        title: Text(
          device.name,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            decoration: device.isBlocked ? TextDecoration.lineThrough : null,
            color: device.isBlocked
                ? AppColors.textMuted
                : AppColors.textPrimary,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '$connLabel · ${device.ip} · ${device.linkSpeedMbps} Mbps\n${device.mac}',
            textDirection: TextDirection.ltr,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11.5,
              height: 1.35,
            ),
          ),
        ),
        trailing: Switch(
          value: !device.isBlocked,
          activeThumbColor: AppColors.emerald,
          onChanged: (allowed) {
            setState(() {
              _devices = _devices
                  .map(
                    (item) => item.id == device.id
                        ? item.copyWith(isBlocked: !allowed)
                        : item,
                  )
                  .toList();
            });
            _showSnack(
              allowed
                  ? 'تم السماح لـ ${device.name}'
                  : 'تم حظر ${device.name}',
            );
          },
        ),
      ),
    );
  }

  Widget _buildWifiTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _wifiEditorCard(
          config: _wifi5,
          onChanged: (updated) => setState(() => _wifi5 = updated),
        ),
        const SizedBox(height: 14),
        _wifiEditorCard(
          config: _wifi24,
          onChanged: (updated) => setState(() => _wifi24 = updated),
        ),
      ],
    );
  }

  Widget _wifiEditorCard({
    required WifiBandConfig config,
    required ValueChanged<WifiBandConfig> onChanged,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.wifi_rounded,
                  color: config.is5Ghz ? AppColors.cyan : AppColors.emerald,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    config.bandLabel,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Switch(
                  value: config.enabled,
                  activeThumbColor: AppColors.emerald,
                  onChanged: (v) => onChanged(config.copyWith(enabled: v)),
                ),
              ],
            ),
            const Divider(color: AppColors.border, height: 22),
            TextFormField(
              initialValue: config.ssid,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'اسم الشبكة (SSID)'),
              onChanged: (v) => onChanged(config.copyWith(ssid: v)),
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: config.password,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'كلمة المرور'),
              onChanged: (v) => onChanged(config.copyWith(password: v)),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'القناة: ${config.channel}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'العرض: ${config.bandwidth}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('إخفاء اسم الشبكة (Hidden SSID)'),
              value: config.hidden,
              activeThumbColor: AppColors.emerald,
              onChanged: (v) => onChanged(config.copyWith(hidden: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تفعيل معيار Wi-Fi 6 (802.11ax)'),
              value: config.wifi6Enabled,
              activeThumbColor: AppColors.emerald,
              onChanged: (v) => onChanged(config.copyWith(wifi6Enabled: v)),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: () {
                _showSnack(
                  widget.isDemo
                      ? 'تم حفظ إعدادات ${config.bandLabel} (وضع تجريبي)'
                      : 'جاهز لتطبيق إعدادات ${config.bandLabel}',
                );
              },
              icon: const Icon(Icons.save_rounded),
              label: const Text('حفظ التغييرات'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScheduleTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ..._schedules.map((rule) {
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: rule.isParental
                        ? AppColors.cyan.withValues(alpha: 0.14)
                        : AppColors.emerald.withValues(alpha: 0.14),
                    child: Icon(
                      rule.isParental
                          ? Icons.family_restroom_rounded
                          : Icons.bedtime_rounded,
                      color: rule.isParental
                          ? AppColors.cyan
                          : AppColors.emerald,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rule.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          rule.targetName,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${rule.startTime} → ${rule.endTime} · ${rule.daysAr}',
                          style: const TextStyle(
                            color: AppColors.emerald,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: rule.enabled,
                    activeThumbColor: AppColors.emerald,
                    onChanged: (v) {
                      setState(() {
                        _schedules = _schedules
                            .map((r) =>
                                r.id == rule.id ? r.copyWith(enabled: v) : r)
                            .toList();
                      });
                    },
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildDiagnosticsTab() {
    final diagText = widget.loginResult?.diagnosticSummary ??
        'وضع تجريبي نشط — لا يوجد سجل دخول مباشر بعد.';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'سجل تشخيص الاتصال بـ HG8145X6',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: diagText));
                        _showSnack('تم نسخ سجل التشخيص');
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: SelectableText(
                    diagText,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      color: AppColors.cyan,
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'اختبار الاستجابة (Ping)',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        ..._pings.map(
          (p) => Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: const Icon(Icons.speed_rounded, color: AppColors.emerald),
              title: Text(p.target),
              subtitle: Text(
                'فقدان الحزم: ${p.packetLossPercent}% · ${p.timestamp}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              trailing: Text(
                '${p.avgMs} ms',
                style: const TextStyle(
                  color: AppColors.emerald,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'الإصلاحات الأمنية والتقنية المدمجة',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 8),
                Text(
                  '• إيقاف Keep-Alive وإجبار Connection: close لمنع خطأ empty-header.\n'
                  '• محلل Raw Socket احتياطي عند إرجاع ترويسات غير قياسية من Huawei.\n'
                  '• إزالة محرف BOM (\\uFEFF) من استجابة GetRandCount.asp.\n'
                  '• دعم Cookie-Auth و Form-Auth و HTTPS التلقائي للراوتر المحلي.\n'
                  '• إيقاف المحاولات فوراً عند القفل المؤقت أو خطأ كلمة المرور لحماية الحساب.\n'
                  '• قصر قبول الشهادات الذاتية على عنوان IP الخاص/المحلي للراوتر فقط.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.8,
                    height: 1.55,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _filterChip(String label, String key) {
    final selected = _deviceFilter == key;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.emerald.withValues(alpha: 0.2),
      labelStyle: TextStyle(
        color: selected ? AppColors.emerald : AppColors.textSecondary,
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
      ),
      onSelected: (_) => setState(() => _deviceFilter = key),
    );
  }

  Widget _metricTile({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    color: color,
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          SelectableText(
            value,
            textDirection: TextDirection.ltr,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontFamily: 'monospace',
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}
