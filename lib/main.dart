import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'api.dart';
import 'data.dart';
import 'screens/auth_screen.dart';
import 'screens/platform_screen.dart';

void main() => runApp(const LegendCraftApp());

class LegendCraftApp extends StatelessWidget {
  const LegendCraftApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: kGreen, primary: kGreen, surface: Colors.white),
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(backgroundColor: kGreen, foregroundColor: Colors.white, centerTitle: true),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white),
        ),
      ),
      home: const Root(),
    );
  }
}

class Root extends StatefulWidget {
  const Root({super.key});

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  User? _user;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    Api.me().then((u) {
      if (mounted) {
        setState(() {
          _user = u;
          _loading = false;
        });
      }
    });
  }

  Future<void> _logout() async {
    await Api.logout();
    if (mounted) setState(() => _user = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator(color: kGreen)));
    }
    final u = _user;
    if (u == null) return AuthScreen(onLogin: (x) => setState(() => _user = x));
    return PlatformScreen(user: u, onLogout: _logout);
  }
}
