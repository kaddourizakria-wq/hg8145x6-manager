import 'package:material_ui/material_ui.dart';

import 'models/router_models.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/hg8145x6_client.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const Hg8145x6ManagerApp());
}

class Hg8145x6ManagerApp extends StatefulWidget {
  const Hg8145x6ManagerApp({super.key});

  @override
  State<Hg8145x6ManagerApp> createState() => _Hg8145x6ManagerAppState();
}

class _Hg8145x6ManagerAppState extends State<Hg8145x6ManagerApp> {
  bool _inSession = false;
  bool _isDemo = false;
  Hg8145x6Client? _client;
  RouterLoginResult? _loginResult;

  void _enterDemo() {
    setState(() {
      _inSession = true;
      _isDemo = true;
      _client = null;
      _loginResult = null;
    });
  }

  void _onLoginSuccess(Hg8145x6Client client, RouterLoginResult result) {
    setState(() {
      _inSession = true;
      _isDemo = false;
      _client = client;
      _loginResult = result;
    });
  }

  void _logout() {
    setState(() {
      _inSession = false;
      _isDemo = false;
      _client = null;
      _loginResult = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'إدارة HG8145X6',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: _inSession
          ? HomeShell(
              isDemo: _isDemo,
              client: _client,
              loginResult: _loginResult,
              onLogout: _logout,
            )
          : LoginScreen(
              onEnterDemo: _enterDemo,
              onLoginSuccess: _onLoginSuccess,
            ),
    );
  }
}
