import 'package:flutter/material.dart';
import 'repair_price_screen.dart';

class RepairCategoriesScreen extends StatelessWidget {
  const RepairCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Стоимость ремонта')),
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
