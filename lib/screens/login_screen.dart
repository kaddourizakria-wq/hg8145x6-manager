import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/router_models.dart';
import '../services/hg8145x6_client.dart';
import '../theme/app_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.onEnterDemo,
    required this.onLoginSuccess,
  });

  final VoidCallback onEnterDemo;
  final void Function(Hg8145x6Client client, RouterLoginResult result)
      onLoginSuccess;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _ipController = TextEditingController(text: '192.168.100.1');
  final _userController = TextEditingController(text: 'root');
  final _passController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  RouterLoginResult? _lastError;
  bool _showFullLog = true;

  @override
  void dispose() {
    _ipController.dispose();
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();
    final ip = _ipController.text.trim();
    final user = _userController.text.trim();
    final pass = _passController.text;

    if (ip.isEmpty || user.isEmpty || pass.isEmpty) {
      setState(() {
        _lastError = const RouterLoginResult(
          success: false,
          outcome: AuthAttemptOutcome.invalidCredentials,
          messageAr: 'يرجى إدخال عنوان الراوتر واسم المستخدم وكلمة المرور.',
          attempts: [],
        );
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _lastError = null;
    });

    final client = Hg8145x6Client();
    final result = await client.login(
      RouterCredentials(host: ip, username: user, password: pass),
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.success) {
      widget.onLoginSuccess(client, result);
    } else {
      setState(() => _lastError = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildDemoCard(),
              const SizedBox(height: 18),
              _buildLoginCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDemoCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.demoSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.demoBorder, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: AppColors.emerald, size: 22),
              SizedBox(width: 8),
              Text(
                'تجربة سريعة بدون راوتر',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'تصفح كل الشاشات (الأجهزة، إعدادات واي فاي 6، QR، الجدولة، التحكم الأبوي، التشخيص) ببيانات تحاكي خط Idoom Fibre 300 Mbps.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _isLoading ? null : widget.onEnterDemo,
            icon: const Icon(Icons.play_arrow_rounded, size: 22),
            label: const Text('الدخول للوضع التجريبي الآن'),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border, width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.lan_rounded, color: AppColors.cyan, size: 22),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'الاتصال المباشر بالراوتر (نفس الشبكة)',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'تأكد أن هاتفك متصل بواي فاي المودم. ستجد اسم المستخدم وكلمة المرور على الملصق خلف الراوتر.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _ipController,
            keyboardType: TextInputType.url,
            textDirection: TextDirection.ltr,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontFamily: 'monospace',
              fontSize: 15,
            ),
            decoration: const InputDecoration(
              labelText: 'عنوان الراوتر (IP)',
              prefixIcon: Icon(Icons.dns_rounded, color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _userController,
            textDirection: TextDirection.ltr,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontFamily: 'monospace',
              fontSize: 15,
            ),
            decoration: const InputDecoration(
              labelText: 'اسم المستخدم (Username)',
              prefixIcon:
                  Icon(Icons.person_outline_rounded, color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _passController,
            obscureText: _obscurePassword,
            textDirection: TextDirection.ltr,
            onSubmitted: (_) => _handleLogin(),
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
            ),
            decoration: InputDecoration(
              labelText: 'كلمة المرور (Password)',
              prefixIcon: const Icon(
                Icons.lock_outline_rounded,
                color: AppColors.textSecondary,
              ),
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
          if (_lastError != null) ...[
            const SizedBox(height: 16),
            _buildDiagnosticErrorBox(_lastError!),
          ],
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: _isLoading ? null : _handleLogin,
            icon: _isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppColors.cyan,
                    ),
                  )
                : const Icon(Icons.login_rounded, size: 20),
            label: Text(
              _isLoading ? 'جاري الاتصال بالراوتر...' : 'تسجيل الدخول إلى HG8145X6',
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'تم التحديث: اتصال جديد لكل طلب (بدون Keep-Alive)، دعم Cookie-Auth و Form-Auth و HTTPS، إزالة BOM من التوكن، وتحليل سبب الرفض الحقيقي داخل صفحة HTML.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 11.5,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiagnosticErrorBox(RouterLoginResult error) {
    final hasLogs = error.attempts.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.errorSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.errorBorder, width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: AppColors.errorText,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  error.messageAr,
                  style: const TextStyle(
                    color: Color(0xFFFECDD3),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
          if (hasLogs) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.errorText,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => setState(() => _showFullLog = !_showFullLog),
                  icon: Icon(
                    _showFullLog ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                  ),
                  label: Text(
                    _showFullLog ? 'إخفاء التشخيص' : 'عرض التشخيص',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(text: error.diagnosticSummary),
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم نسخ تقرير التشخيص')),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: const Text('نسخ', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            if (_showFullLog)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SelectableText(
                  error.diagnosticSummary,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    color: AppColors.errorText,
                    fontFamily: 'monospace',
                    fontSize: 11.2,
                    height: 1.45,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
