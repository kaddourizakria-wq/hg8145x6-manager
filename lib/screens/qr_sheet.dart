import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../models/router_models.dart';
import '../theme/app_theme.dart';

Future<void> showWifiQrSheet(
  BuildContext context, {
  required WifiBandConfig wifi24,
  required WifiBandConfig wifi5,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _WifiQrSheetContent(wifi24: wifi24, wifi5: wifi5),
  );
}

class _WifiQrSheetContent extends StatefulWidget {
  const _WifiQrSheetContent({required this.wifi24, required this.wifi5});

  final WifiBandConfig wifi24;
  final WifiBandConfig wifi5;

  @override
  State<_WifiQrSheetContent> createState() => _WifiQrSheetContentState();
}

class _WifiQrSheetContentState extends State<_WifiQrSheetContent> {
  bool _show5Ghz = true;

  @override
  Widget build(BuildContext context) {
    final config = _show5Ghz ? widget.wifi5 : widget.wifi24;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'مشاركة الواي فاي عبر QR',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 14),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('5 GHz')),
                ButtonSegment(value: false, label: Text('2.4 GHz')),
              ],
              selected: {_show5Ghz},
              onSelectionChanged: (s) => setState(() => _show5Ghz = s.first),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: QrImageView(
                data: config.qrPayload,
                version: QrVersions.auto,
                size: 200,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              config.ssid,
              style: const TextStyle(
                color: AppColors.emerald,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              config.securityMode,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: config.password));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم نسخ كلمة مرور الواي فاي')),
                );
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('نسخ كلمة المرور'),
            ),
          ],
        ),
      ),
    );
  }
}
