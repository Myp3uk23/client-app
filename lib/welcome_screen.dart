import 'package:flutter/material.dart';
import 'login_screen.dart';
import 'repair_categories_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Сервисный центр'),
        actions: [
          IconButton(
            tooltip: 'Вход / Регистрация',
            icon: const Icon(Icons.person),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            const Text(
              'Добро пожаловать!',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text('Выберите действие:'),
            const SizedBox(height: 24),
            const Card(
              child: ListTile(
                enabled: false,
                leading: Icon(Icons.phone_android),
                title: Text('Проверить телефон'),
                subtitle: Text('В разработке'),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.price_check),
                title: const Text('Узнать стоимость ремонта'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const RepairCategoriesScreen(),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            const Card(
              child: ListTile(
                enabled: false,
                leading: Icon(Icons.build_circle_outlined),
                title: Text('Записаться на ремонт'),
                subtitle: Text('В разработке'),
              ),
            ),
            const Spacer(),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                );
              },
              icon: const Icon(Icons.login),
              label: const Text('Вход / Регистрация'),
            ),
          ],
        ),
      ),
    );
  }
}
