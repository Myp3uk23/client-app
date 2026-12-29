import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'db.dart';
import 'home_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;

  // ⚠️ Если репозиторий называется иначе (не client-app) —
  // поменяйте имя в ссылке ниже.
  static const _updateUrl =
      'https://github.com/Myp3uk23/client-app/releases/latest/download/app-release.apk';

  Future<void> _submit() async {
    if (_login.text.trim().isEmpty || _password.text.isEmpty) {
      _show('Заполните все поля');
      return;
    }
    setState(() => _loading = true);
    final user = await DatabaseHelper.instance
        .loginUser(_login.text.trim(), _password.text);
    setState(() => _loading = false);

    if (user == null) {
      _show('Неверный логин или пароль');
      return;
    }
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => HomeScreen(user: user)),
    );
  }

  Future<void> _openUpdate() async {
    final uri = Uri.parse(_updateUrl);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      _show('Не удалось открыть браузер');
    }
  }

  void _show(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Вход')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _login,
              decoration: const InputDecoration(labelText: 'Логин'),
            ),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Пароль'),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const CircularProgressIndicator()
                    : const Text('Войти'),
              ),
            ),
            TextButton(
              onPressed: () async {
                final ok = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(builder: (_) => const RegisterScreen()),
                );
                if (ok == true) _show('Регистрация успешна. Теперь войдите.');
              },
              child: const Text('Зарегистрироваться'),
            ),
            const SizedBox(height: 32),
            TextButton.icon(
              onPressed: _openUpdate,
              icon: const Icon(Icons.system_update),
              label: const Text('Обновить приложение'),
            ),
          ],
        ),
      ),
    );
  }
}
