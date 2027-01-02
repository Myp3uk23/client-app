import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'db.dart';
import 'home_screen.dart';
import 'register_screen.dart';
import 'session.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _updating = false;
  int? _downloadProgress;

  static const _apkUrl =
      'https://github.com/Myp3uk23/client-app/releases/latest/download/app-release.apk';
  static const _releaseApiUrl =
      'https://api.github.com/repos/Myp3uk23/client-app/releases/latest';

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

    Session.currentUser = user;

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => HomeScreen(user: user)),
    );
  }

  bool _isNewerVersion(String latest, String current) {
    final l = latest.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final c = current.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    for (var i = 0; i < l.length && i < c.length; i++) {
      if (l[i] != c[i]) return l[i] > c[i];
    }
    return l.length > c.length;
  }

  Future<void> _checkUpdate() async {
    if (_updating) return;
    setState(() {
      _updating = true;
      _downloadProgress = null;
    });

    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version;

      final response = await http.get(
        Uri.parse(_releaseApiUrl),
        headers: {'Accept': 'application/vnd.github+json'},
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        _show('Не удалось проверить обновления');
        return;
      }

      final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final tag = (data['tag_name'] ?? '').toString();
      final latestVersion = tag.startsWith('v') ? tag.substring(1) : tag;

      if (latestVersion.isEmpty ||
          !_isNewerVersion(latestVersion, currentVersion)) {
        _show('У вас актуальная версия ($currentVersion)');
        return;
      }

      final otaUpdate = OtaUpdate();
      final stream = otaUpdate.execute(_apkUrl);

      await for (final event in stream) {
        if (event.status == OtaStatus.DOWNLOADING) {
          final p = double.tryParse(event.value ?? '');
          if (p != null && mounted) {
            setState(() => _downloadProgress = p.round());
          }
        } else if (event.status == OtaStatus.INSTALLING) {
          if (mounted) setState(() => _downloadProgress = 100);
          _show('Запуск установки...');
        } else if (event.status == OtaStatus.PERMISSION_NOT_GRANTED_ERROR) {
          _show('Разрешите установку неизвестных приложений в настройках');
        } else if (event.status == OtaStatus.DOWNLOAD_ERROR) {
          _show('Ошибка скачивания обновления');
        } else if (event.status == OtaStatus.ALREADY_RUNNING_ERROR) {
          _show('Обновление уже идёт');
        } else if (event.status == OtaStatus.INSTALLATION_ERROR) {
          _show('Ошибка установки обновления');
        } else if (event.status == OtaStatus.INTERNAL_ERROR) {
          _show('Внутренняя ошибка обновления');
        }
      }
    } catch (e) {
      _show('Ошибка обновления: $e');
    } finally {
      if (mounted) {
        setState(() {
          _updating = false;
          _downloadProgress = null;
        });
      }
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
              onPressed: _updating ? null : _checkUpdate,
              icon: _updating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.system_update),
              label: Text(
                _updating
                    ? (_downloadProgress != null
                        ? 'Скачивание $_downloadProgress%'
                        : 'Проверка...')
                    : 'Обновить приложение',
              ),
            ),
            if (_updating && _downloadProgress != null) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(value: _downloadProgress! / 100),
              const SizedBox(height: 4),
              Text('Загрузка: $_downloadProgress%'),
            ],
          ],
        ),
      ),
    );
  }
}
