import 'package:flutter/material.dart';
import '../screens/auth/login_screen.dart';
import 'app_theme.dart';

class BusMonitoringApp extends StatelessWidget {
  const BusMonitoringApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Автобусный парк №2',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const LoginScreen(),
    );
  }
}