import 'package:flutter/material.dart';

class PortRepairScreen extends StatefulWidget {
  const PortRepairScreen({super.key});

  @override
  State<PortRepairScreen> createState() => _PortRepairScreenState();
}

class _PortRepairScreenState extends State<PortRepairScreen> {
  int _selectedIndex = 0;

  static const _options = [
    {'title': 'Type-C', 'price': 1200.0},
    {'title': 'Micro USB', 'price': 1000.0},
  ];

  String _fmt(num v) {
    final isWhole = v == v.roundToDouble();
    return '${v.toStringAsFixed(isWhole ? 0 : 2)} ₽';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final selected = _options[_selectedIndex];

    return Scaffold(
      appBar: AppBar(title: const Text('Замена разъёма питания')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Выберите тип разъёма:'),
            const SizedBox(height: 12),
            for (int i = 0; i < _options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  color: _selectedIndex == i ? cs.primaryContainer : null,
                  child: ListTile(
                    leading: Icon(
                      _selectedIndex == i
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: _selectedIndex == i ? cs.primary : null,
                    ),
                    title: Text(_options[i]['title'] as String),
                    trailing: Text(
                      _fmt(_options[i]['price'] as num),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    onTap: () => setState(() => _selectedIndex = i),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Стоимость ремонта:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  _fmt(selected['price'] as num),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
