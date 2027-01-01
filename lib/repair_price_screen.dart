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
  static const double _minAnalogDisplayTotal = 2500.0;

  final _repo = Repository.instance;

  List<String> _brands = [];
  List<Map<String, dynamic>> _models = [];
  String? _selectedBrand;
  String? _selectedModel;
  List<Map<String, dynamic>> _variants = [];
  int _selectedVariantIndex = 0;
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
      _variants = [];
      _selectedVariantIndex = 0;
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

    List<Map<String, dynamic>> variants = [];
    if (info != null && info['variants'] is List) {
      variants = (info['variants'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (variants.isEmpty && info != null && info['price'] != null) {
      variants.add({
        'label': 'Аналог (стандарт)',
        'price': (info['price'] as num).toDouble(),
        'is_budget': true,
      });
    }

    int defaultIndex = variants.indexWhere((v) => v['is_budget'] != true);
    if (defaultIndex < 0) defaultIndex = 0;

    setState(() {
      _selectedModel = modelName;
      _variants = variants;
      _selectedVariantIndex = defaultIndex;
    });
  }

  String _fmt(num v) {
    final isWhole = v == v.roundToDouble();
    return '${v.toStringAsFixed(isWhole ? 0 : 2)} ₽';
  }

  double _calcTotal(double partPrice, {required bool isBudget}) {
    final base = partPrice + _laborCost;
    if (widget.category == 'display') {
      final minTotal = isBudget ? _minAnalogDisplayTotal : _minDisplayTotal;
      return math.max(base, minTotal);
    }
    return base;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final selectedVariant =
        _variants.isNotEmpty && _selectedVariantIndex < _variants.length
            ? _variants[_selectedVariantIndex]
            : null;

    final hasOriginal = _variants.any((v) => v['is_budget'] != true);
    final hasBudget = _variants.any((v) => v['is_budget'] == true);

    final bool isBudgetSelected = selectedVariant?['is_budget'] == true;
    final bool noOriginal = _variants.isNotEmpty && !hasOriginal;

    final double? partPrice = selectedVariant != null
        ? (selectedVariant['price'] as num).toDouble()
        : null;

    final double? total = partPrice != null
        ? _calcTotal(partPrice, isBudget: isBudgetSelected)
        : null;

    final List<int> visibleIndices = [];
    for (int i = 0; i < _variants.length; i++) {
      final v = _variants[i];
      final isB = v['is_budget'] == true;
      if (isB == isBudgetSelected) visibleIndices.add(i);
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
                : SingleChildScrollView(
                    child: Column(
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
                        if (_selectedModel != null &&
                            selectedVariant != null &&
                            total != null) ...[
                          Card(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (hasOriginal && hasBudget)
                                  SwitchListTile(
                                    title: const Text(
                                      'Хочу дешевле (аналог)',
                                    ),
                                    value: isBudgetSelected,
                                    onChanged: (v) {
                                      final idx = v
                                          ? _variants.indexWhere(
                                              (x) => x['is_budget'] == true)
                                          : _variants.indexWhere(
                                              (x) => x['is_budget'] != true);
                                      if (idx >= 0) {
                                        setState(
                                          () => _selectedVariantIndex = idx,
                                        );
                                      }
                                    },
                                  ),
                                if (visibleIndices.length > 1)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      0,
                                      16,
                                      8,
                                    ),
                                    child: DropdownButtonFormField<int>(
                                      value: _selectedVariantIndex,
                                      isExpanded: true,
                                      decoration: const InputDecoration(
                                        labelText: 'Выберите вариант',
                                        border: OutlineInputBorder(),
                                      ),
                                      items: visibleIndices.map((i) {
                                        final v = _variants[i];
                                        final vIsB =
                                            v['is_budget'] == true;
                                        final vTotal = _calcTotal(
                                          (v['price'] as num).toDouble(),
                                          isBudget: vIsB,
                                        );
                                        return DropdownMenuItem<int>(
                                          value: i,
                                          child: Text(
                                            '${v['label']} — ${_fmt(vTotal)}',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        );
                                      }).toList(),
                                      onChanged: (i) {
                                        if (i != null) {
                                          setState(
                                            () => _selectedVariantIndex = i,
                                          );
                                        }
                                      },
                                    ),
                                  ),
                                if (isBudgetSelected || noOriginal)
                                  Container(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: cs.errorContainer,
                                      border: Border.all(color: cs.error),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          Icons.warning_amber_rounded,
                                          color: cs.onErrorContainer,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                noOriginal
                                                    ? 'ОРИГИНАЛ ОТСУТСТВУЕТ В ПРАЙСЕ'
                                                    : 'АНАЛОГ',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: cs.onErrorContainer,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                noOriginal
                                                    ? 'Для этой модели доступен только аналог. Ремонт выполняется без гарантии на запчасть.'
                                                    : 'Ремонт выполняется без гарантии на запчасть.',
                                                style: TextStyle(
                                                  color: cs.onErrorContainer,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                const SizedBox(height: 8),
                                const Divider(height: 1),
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '$_selectedBrand $_selectedModel',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        selectedVariant['label'] as String? ?? '',
                                        style: TextStyle(
                                          color: cs.primary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const Divider(height: 24),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              isBudgetSelected
                                                  ? 'Стоимость ремонта (аналог):'
                                                  : 'Стоимость ремонта:',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            _fmt(total),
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
      ),
    );
  }
}
