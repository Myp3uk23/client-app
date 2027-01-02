import 'package:flutter/material.dart';

class ServiceOptionItem {
  final String title;
  final double price;
  final String? subtitle;

  const ServiceOptionItem({
    required this.title,
    required this.price,
    this.subtitle,
  });
}

class SimpleServiceScreen extends StatelessWidget {
  final String title;
  final List<ServiceOptionItem> options;
  final String? disclaimer;

  const SimpleServiceScreen({
    super.key,
    required this.title,
    required this.options,
    this.disclaimer,
  });

  String _fmt(num v) {
    final isWhole = v == v.roundToDouble();
    return '${v.toStringAsFixed(isWhole ? 0 : 2)} ₽';
  }

  void _onBook(BuildContext context) {
    if (disclaimer != null) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 48),
          title: const Text('Внимание'),
          content: Text(disclaimer!),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                _showDev(context);
              },
              child: const Text('Понимаю, продолжить'),
            ),
          ],
        ),
      );
    } else {
      _showDev(context);
    }
  }

  void _showDev(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Записаться на ремонт'),
        content: const Text('Функция онлайн-записи находится в разработке.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final opt in options)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                opt.title,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              if (opt.subtitle != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  opt.subtitle!,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'от ${_fmt(opt.price)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const Spacer(),
            FilledButton.icon(
              onPressed: () => _onBook(context),
              icon: const Icon(Icons.build_circle_outlined),
              label: const Text('Записаться на ремонт'),
            ),
          ],
        ),
      ),
    );
  }
}
