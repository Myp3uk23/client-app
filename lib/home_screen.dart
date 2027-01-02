import 'package:flutter/material.dart';
import 'repair_categories_screen.dart';
import 'services_screen.dart';
import 'session.dart';
import 'welcome_screen.dart';

class HomeScreen extends StatelessWidget {
  final Map<String, dynamic> user;
  const HomeScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Главная'),
        actions: [
          IconButton(
            tooltip: 'Выйти',
            icon: const Icon(Icons.logout),
            onPressed: () {
              Session.clear();
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                (route) => false,
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Вы вошли как: ${user['login']}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text('Телефон: ${user['phone']}'),
            const SizedBox(height: 4),
            Text('Роль: ${user['role']}'),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        ServicesScreen(isAdmin: user['role'] == 'admin'),
                  ),
                );
              },
              child: const Text('Услуги'),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const RepairCategoriesScreen(),
                  ),
                );
              },
              child: const Text('Расчёт стоимости ремонта'),
            ),
            const SizedBox(height: 16),
            const Text('Здесь скоро будут заявки и магазин.'),
          ],
        ),
      ),
    );
  }
}
