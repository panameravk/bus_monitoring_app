import 'package:flutter/material.dart';
import '../../data/database_service.dart';
import '../../models/app_user.dart';
import '../driver/driver_home_screen.dart';
import '../monitoring/monitoring_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final databaseService = DatabaseService();

  void login() {
    final AppUser? user = databaseService.login(
      emailController.text.trim(),
      passwordController.text.trim(),
    );

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Неверный email или пароль'),
        ),
      );
      return;
    }

    if (user.role == 'passenger') {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => MonitoringScreen(),
        ),
      );
    } else if (user.role == 'driver') {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const MonitoringScreen(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: SingleChildScrollView(
            child: Column(
              children: [
                const Icon(
                  Icons.directions_bus_filled,
                  size: 90,
                  color: Colors.blue,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Автобусный парк №2',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Мониторинг автобусов в реальном времени',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),

                TextField(
                  controller: emailController,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email),
                    border: OutlineInputBorder(),
                  ),
                ),

                const SizedBox(height: 16),

                TextField(
                  controller: passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Пароль',
                    prefixIcon: Icon(Icons.lock),
                    border: OutlineInputBorder(),
                  ),
                ),

                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: login,
                    child: const Text('Войти'),
                  ),
                ),

                const SizedBox(height: 20),

                const Text(
                  'Тестовые аккаунты:\n'
                      'passenger@test.ru / 123456\n'
                      'driver@test.ru / 123456',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}