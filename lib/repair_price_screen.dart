import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'repository.dart';

class RepairPriceScreen extends StatefulWidget {
  final String category;
  final String title;

  const RepairPriceScreen({
    super.key,
    required this.category,
    required this.title,
  });

  @override
  State<RepairPriceScreen> createState() => _RepairPriceScreenState();
}

class _RepairPriceScreenState extends State<RepairPriceScreen> {
  static const double _laborCost = 1500.0;
  static const double _minDisplayTotal = 2800.0;

  final _repo = Repository.instance;

  List<String> _brands = [];
  List<Map<String, dynamic>> _models = [];
  String? _selectedBrand;
  String? _selectedModel;
  double? _partPrice;
  double? _budgetPrice;
  bool _wantCheaper = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadBrands();
  }

  Future<void> _loadBrands() async {
    final brands = await _repo.getRepairBrands(widget.category);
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
      _budgetPrice = null;
      _wantCheaper = false;
    });
    final models = await _repo.getRepairModels(widget.category, brand);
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
    final info = await _repo.getRepairPriceInfo(
      widget.category,
      _selectedBrand!,
      modelName,
    );
    if (!mounted) return;
    setState(() {
      _selectedModel = modelName;
      _partPrice = info?['price'] as double?;
      _budgetPrice = info?['price_budget'] as double?;
      _wantCheaper = false;
    });
  }

  String _fmt(num v) {
    final isWhole = v == v.roundToDouble();
    return '${v.toStringAsFixed(isWhole ? 0 : 2)} ₽';
  }

  @override
  Widget build(BuildContext context) {
    double? total;
    if (_partPrice != null) {
      final effectivePart =
          (_wantCheaper && _budgetPrice != null) ? _budgetPrice! : _partPrice!;
      final base = effectivePart + _laborCost;
      if (widget.category == 'display') {
        total = math.max(base, _minDisplayTotal);
      } else {
        total = base;
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _brands.isEmpty
                ? const Center(
                    child: Text('Прайс пока не загружен. Загрузите Excel на GitHub.'),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Выберите марку:'),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _selectedBrand,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                        ),
                        items: _brands
                            .map((b) => DropdownMenuItem(
                                  value: b,
                                  child: Text(
                                    b,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ))
                            .toList(),
                        onChanged: _onBrandChanged,
                      ),
                      const SizedBox(height: 16),
                      const Text('Выберите модель:'),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: null,
                        key: ValueKey(_selectedBrand),
                        isExpanded: true,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                        ),
                        items: _models
                            .map((m) => DropdownMenuItem(
                                  value: m['id'].toString(),
                                  child: Text(
                                    m['model'] as String,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ))
                            .toList(),
                        onChanged: _models.isEmpty ? null : _onModelChanged,
                      ),
                      const SizedBox(height: 24),
                      if (_selectedModel != null && _partPrice != null) ...[
                        Card(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SwitchListTile(
                                title: const Text(
                                  'Хочу дешевле (реплика / аналог)',
                                ),
                                value: _wantCheaper,
                                onChanged: _budgetPrice == null
                                    ? null
                                    : (v) {
                                        setState(() => _wantCheaper = v);
                                      },
                              ),
                              if (_wantCheaper) ...[
                                Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade50,
                                    border: Border.all(
                                      color: Colors.red.shade200,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.warning_amber_rounded,
                                        color: Colors.red.shade700,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'РЕПЛИКА / АНАЛОГ',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: Colors.red.shade700,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'Ремонт выполняется без гарантии на запчасть.',
                                              style: TextStyle(
                                                color: Colors.red.shade700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                              const Divider(height: 1),
                              Padding(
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
                                    const Divider(height: 24),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          _wantCheaper
                                              ? 'Стоимость ремонта (аналог):'
                                              : 'Стоимость ремонта:',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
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
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
      ),
    );
  }
}
