import 'package:flutter/material.dart';
import 'port_repair_screen.dart';
import 'repair_price_screen.dart';
import 'simple_service_screen.dart';

class RepairCategoriesScreen extends StatelessWidget {
  const RepairCategoriesScreen({super.key});

  static const String _eraseDisclaimer =
      'Внимание! При сбросе и раскодировке все данные с устройства '
      '(контакты, фото, приложения, аккаунты) будут удалены без возможности восстановления.\n\n'
      'Убедитесь, что важные данные сохранены.';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Стоимость ремонта')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.smartphone),
                title: const Text('Замена дисплейного модуля'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const RepairPriceScreen(
                        category: 'display',
                        title: 'Замена дисплейного модуля',
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.battery_charging_full),
                title: const Text('Замена АКБ'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const RepairPriceScreen(
                        category: 'battery',
                        title: 'Замена АКБ',
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.cable),
                title: const Text('Замена разъёма питания'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PortRepairScreen(),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.lock_open_outlined),
                title: const Text('Раскодировка / сброс'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SimpleServiceScreen(
                        title: 'Раскодировка / сброс',
                        disclaimer: _eraseDisclaimer,
                        options: [
                          ServiceOptionItem(
                            title: 'Сброс до заводских настроек',
                            price: 500,
                            subtitle: 'Полное удаление всех данных с устройства',
                          ),
                          ServiceOptionItem(
                            title: 'Раскодировка (разблокировка)',
                            price: 1500,
                            subtitle: 'Снятие блокировки устройства',
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.water_drop_outlined),
                title: const Text('Восстановление утопленника'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SimpleServiceScreen(
                        title: 'Восстановление утопленника',
                        options: [
                          ServiceOptionItem(
                            title: 'Восстановление после попадания влаги',
                            price: 1000,
                            subtitle: 'Чистка, диагностика и ремонт после воды',
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
