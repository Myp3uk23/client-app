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
