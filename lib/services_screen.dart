import 'package:flutter/material.dart';
import 'repository.dart';

class ServicesScreen extends StatefulWidget {
  final bool isAdmin;
  const ServicesScreen({super.key, required this.isAdmin});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  final _repo = Repository.instance;
  List<Map<String, dynamic>> _services = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final services = await _repo.getServices();
    if (!mounted) return;
    setState(() {
      _services = services;
      _loading = false;
    });
  }

  String _formatPrice(num price) {
    final isWhole = price == price.roundToDouble();
    return '${price.toStringAsFixed(isWhole ? 0 : 2)} ₽';
  }

  Future<void> _add() async {
    final result = await showDialog<({String name, double price})>(
      context: context,
      builder: (_) => const _AddServiceDialog(),
    );
    if (result == null) return;
    await _repo.addService(result.name, result.price);
    await _load();
  }

  Future<void> _delete(Map<String, dynamic> service) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить услугу?'),
        content: Text(service['name'] as String),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _repo.deleteService(service['id'] as int);
    await _load();
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_services.isEmpty) {
      return const Center(child: Text('Пока нет услуг'));
    }
    return ListView.separated(
      // отступ снизу, чтобы кнопка "+" не закрывала последнюю строку
      padding: EdgeInsets.only(bottom: widget.isAdmin ? 88 : 0),
      itemCount: _services.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final service = _services[index];
        return ListTile(
          title: Text(service['name'] as String),
          subtitle: Text(_formatPrice(service['price'] as num)),
          trailing: widget.isAdmin
              ? IconButton(
                  tooltip: 'Удалить',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(service),
                )
              : null,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Услуги')),
      body: _buildBody(),
      floatingActionButton: widget.isAdmin
          ? FloatingActionButton(
              tooltip: 'Добавить услугу',
              onPressed: _add,
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}

class _AddServiceDialog extends StatefulWidget {
  const _AddServiceDialog();

  @override
  State<_AddServiceDialog> createState() => _AddServiceDialogState();
}

class _AddServiceDialogState extends State<_AddServiceDialog> {
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  String? _nameError;
  String? _priceError;

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameController.text.trim();
    final price = double.tryParse(
      _priceController.text.trim().replaceAll(',', '.'),
    );
    final priceValid = price != null && price.isFinite && price >= 0;

    setState(() {
      _nameError = name.isEmpty ? 'Введите название' : null;
      _priceError = priceValid ? null : 'Введите корректную цену';
    });

    if (name.isEmpty || !priceValid) return;
    Navigator.pop(context, (name: name, price: price));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Новая услуга'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Название',
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _priceController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                labelText: 'Цена',
                suffixText: '₽',
                errorText: _priceError,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(onPressed: _save, child: const Text('Сохранить')),
      ],
    );
  }
}
