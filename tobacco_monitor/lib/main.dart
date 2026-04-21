import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'pages/history.dart';
import 'providers/data_provider.dart';
import 'pages/overview.dart';
import 'pages/login.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();

  WindowOptions windowOptions = const WindowOptions(
    size: Size(1280, 800),
    minimumSize: Size(1024, 768),
    center: true,
    title: '烟草仓库环境监控平台',
  );

  windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
  });

  SharedPreferences prefs = await SharedPreferences.getInstance();

  // 调试开关：true=强制登录页，false=自动判断
  const bool forceLogin = true;

  bool isLoggedIn = forceLogin ? false : (prefs.getBool('isLoggedIn') ?? false);

  runApp(
    ChangeNotifierProvider(
      create: (context) => DataProvider(),
      child: TobaccoMonitorApp(initialRoute: isLoggedIn ? '/overview' : '/login'),
    ),
  );
}

class TobaccoMonitorApp extends StatelessWidget {
  final String initialRoute;
  const TobaccoMonitorApp({super.key, required this.initialRoute});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '烟草仓库环境监控平台',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: const Color(0xFFF5F7FA),
        fontFamily: 'Microsoft YaHei',
      ),
      initialRoute: initialRoute,
      routes: {
        '/login': (context) => const LoginPage(),
        '/overview': (context) => const OverviewDashboard(),
        '/history': (context) => const HistoryPage(warehouseName: ''),
      },
    );
  }
}