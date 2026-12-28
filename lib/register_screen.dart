import 'package:flutter/material.dart';
import 'db.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();

  Future<void> _register() async {
    if (_login.text.trim().isEmpty ||
        _password.text.isEmpty ||
        _phone.text.trim().isEmpty) {
      _show('Заполните все поля');
      return;
    }
    final id = await DatabaseHelper.instance.registerUser(
      _login.text.trim(),
      _password.text,
      _phone.text.trim(),
    );
    if (id == null) {
      _show('Такой логин уже занят');
      return;
    }
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  void _show(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Регистрация')),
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
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Телефон'),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _register,
                child: const Text('Зарегистрироваться'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
