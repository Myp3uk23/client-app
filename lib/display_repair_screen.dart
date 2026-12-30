import 'package:flutter/material.dart';
import 'repository.dart';

class DisplayRepairScreen extends StatefulWidget {
  const DisplayRepairScreen({super.key});

  @override
  State<DisplayRepairScreen> createState() => _DisplayRepairScreenState();
}

class _DisplayRepairScreenState extends State<DisplayRepairScreen> {
  static const double _laborCost = 1500.0;

  final _repo = Repository.instance;

  List<String> _brands = [];
  List<Map<String, dynamic>> _models = [];
  String? _selectedBrand;
  String? _selectedModel;
  double? _partPrice;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadBrands();
  }

  Future<void> _loadBrands() async {
    final brands = await _repo.getDisplayBrands();
    if (!mounted) return;
    setState(() {
      _brands = brands;
      _loading = false;
    });
  }

  Future<void> _onBrandChanged(String? brand) async {
    if (brand == null) return;
    setState(() {
      _selectedBrand = brand;
      _selectedModel = null;
      _models = [];
      _partPrice = null;
    });
    final models = await _repo.getDisplayModels(brand);
    if (!mounted) return;
    setState(() => _models = models);
  }

  Future<void> _onModelChanged(String? modelId) async {
    if (modelId == null || _selectedBrand == null) return;
    final modelRow = _models.firstWhere(
      (m) => m['id'].toString() == modelId,
      orElse: () => {},
    );
    if (modelRow.isEmpty) return;
    final modelName = modelRow['model'] as String;
    final price = await _repo.getDisplayPrice(_selectedBrand!, modelName);
    if (!mounted) return;
    setState(() {
      _selectedModel = modelName;
      _partPrice = price;
    });
  }

  String _fmt(num v) {
    final isWhole = v == v.roundToDouble();
    return '${v.toStringAsFixed(isWhole ? 0 : 2)} ₽';
  }

  @override
  Widget build(BuildContext context) {
    final total = _partPrice != null ? _partPrice! + _laborCost : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Замена дисплейного модуля')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Выберите марку:'),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _selectedBrand,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                    ),
                    items: _brands
                        .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                        .toList(),
                    onChanged: _onBrandChanged,
                  ),
                  const SizedBox(height: 16),
                  const Text('Выберите модель:'),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: null,
                    key: ValueKey(_selectedBrand),
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                    ),
                    items: _models
                        .map((m) => DropdownMenuItem(
                              value: m['id'].toString(),
                              child: Text(m['model'] as String),
                            ))
                        .toList(),
                    onChanged: _models.isEmpty ? null : _onModelChanged,
                  ),
                  const SizedBox(height: 24),
                  if (_selectedModel != null && _partPrice != null) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$_selectedBrand $_selectedModel',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Запчасть:'),
                                Text(_fmt(_partPrice!)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Работа:'),
                                Text(_fmt(_laborCost)),
                              ],
                            ),
                            const Divider(height: 24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Итого:',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  _fmt(total!),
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
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
