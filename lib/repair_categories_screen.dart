import 'package:flutter/material.dart';
import 'display_repair_screen.dart';
import 'price_import.dart';
import 'repository.dart';

class RepairCategoriesScreen extends StatefulWidget {
  const RepairCategoriesScreen({super.key});

  @override
  State<RepairCategoriesScreen> createState() => _RepairCategoriesScreenState();
}

class _RepairCategoriesScreenState extends State<RepairCategoriesScreen> {
  bool _importing = false;

  Future<void> _importPrice() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final items = await pickAndParsePriceFile();
      if (!mounted) return;
      if (items.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Файл не выбран или пустой')),
        );
        return;
      }
      await Repository.instance.replaceDisplayPrices(items);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Прайс загружен: ${items.length} позиций')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка загрузки: $e')),
      );
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Стоимость ремонта'),
        actions: [
          IconButton(
            tooltip: 'Загрузить прайс (Excel/CSV)',
            onPressed: _importing ? null : _importPrice,
            icon: _importing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.upload_file),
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
                      builder: (_) => const DisplayRepairScreen(),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            const Card(
              child: ListTile(
                enabled: false,
                leading: Icon(Icons.battery_charging_full),
                title: Text('Замена АКБ'),
                subtitle: Text('В разработке'),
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
