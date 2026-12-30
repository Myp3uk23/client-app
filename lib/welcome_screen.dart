import 'package:flutter/material.dart';
import 'login_screen.dart';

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
            _buildDevCard(
              icon: Icons.phone_android,
              title: 'Проверить телефон',
            ),
            const SizedBox(height: 12),
            _buildDevCard(
              icon: Icons.price_check,
              title: 'Узнать стоимость ремонта',
            ),
            const SizedBox(height: 12),
            _buildDevCard(
              icon: Icons.build_circle_outlined,
              title: 'Записаться на ремонт',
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

  Widget _buildDevCard({required IconData icon, required String title}) {
    return Card(
      child: ListTile(
        enabled: false,
        leading: Icon(icon),
        title: Text(title),
        subtitle: const Text('В разработке'),
      ),
    );
  }
}
