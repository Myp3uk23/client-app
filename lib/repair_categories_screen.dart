import 'package:flutter/material.dart';
import 'repair_price_screen.dart';
import 'repository.dart';

class RepairCategoriesScreen extends StatefulWidget {
  const RepairCategoriesScreen({super.key});

  @override
  State<RepairCategoriesScreen> createState() => _RepairCategoriesScreenState();
}

class _RepairCategoriesScreenState extends State<RepairCategoriesScreen> {
  bool _refreshing = false;

  Future<void> _refreshPrices() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await Repository.instance.syncPrices(force: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Прайс обновлён')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка обновления прайса: $e')),
      );
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Стоимость ремонта'),
        actions: [
          IconButton(
            tooltip: 'Обновить прайс',
            onPressed: _refreshing ? null : _refreshPrices,
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Padding(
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
            const Card(
              child: ListTile(
                enabled: false,
                leading: Icon(Icons.cable),
                title: Text('Замена разъёма питания'),
                subtitle: Text('В разработке'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
