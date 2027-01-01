import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'repository.dart';
import 'supplier_service.dart';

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

  // Временно отключаем Apple в выборе марки
  static const Set<String> _disabledBrands = {'Apple'};

  final _repo = Repository.instance;
  final _modelSearchController = TextEditingController();

  List<String> _brands = [];
  List<Map<String, dynamic>> _models = [];
  List<Map<String, dynamic>> _filteredModels = [];

  String? _selectedBrand;
  String? _selectedModelId;
  String? _selectedModel;
  List<Map<String, dynamic>> _variants = [];
  int _selectedVariantIndex = 0;
  bool _loading = true;
  bool _searchingSupplier = false;

  @override
  void initState() {
    super.initState();
    _modelSearchController.addListener(_applyModelFilter);
    _loadBrands();
  }

  @override
  void dispose() {
    _modelSearchController.removeListener(_applyModelFilter);
    _modelSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadBrands() async {
    final brands = await _repo.getRepairBrands(widget.category);
    if (!mounted) return;
    setState(() {
      _brands = brands;
      _loading = false;
    });
  }

  void _applyModelFilter() {
    final q = _modelSearchController.text.trim().toLowerCase();
    if (q.isEmpty) {
      setState(() => _filteredModels = List.of(_models));
      return;
    }
    final filtered = _models.where((m) {
      final model = (m['model'] ?? '').toString().toLowerCase();
      return model.contains(q);
    }).toList();
    setState(() => _filteredModels = filtered);
  }

  Future<void> _onBrandChanged(String? brand) async {
    if (brand == null) return;
    setState(() {
      _selectedBrand = brand;
      _selectedModelId = null;
      _selectedModel = null;
      _models = [];
      _filteredModels = [];
      _variants = [];
      _selectedVariantIndex = 0;
      _modelSearchController.clear();
    });
    final models = await _repo.getRepairModels(widget.category, brand);
    if (!mounted) return;
    setState(() {
      _models = models;
      _filteredModels = List.of(models);
    });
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
      _selectedModelId = modelId;
      _selectedModel = modelName;
      _variants = variants;
      _selectedVariantIndex = defaultIndex;
      _modelSearchController.clear();
      _filteredModels = List.of(_models);
    });
  }

  Future<void> _searchSupplier() async {
    if (_searchingSupplier) return;
    if (_selectedBrand == null || _selectedModel == null) {
      _show('Сначала выберите модель');
      return;
    }

    setState(() => _searchingSupplier = true);
    try {
      final result = await SupplierService.instance.search(
        category: widget.category,
        brand: _selectedBrand!,
        model: _selectedModel!,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Поиск у поставщика'),
          content: Text(result.message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Закрыть'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) setState(() => _searchingSupplier = false);
    }
  }

  void _show(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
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

    final dropdownValue =
        (_selectedModelId != null &&
                _filteredModels.any((m) => m['id'].toString() == _selectedModelId))
            ? _selectedModelId
            : null;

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
                          items: _brands.map((b) {
                            final disabled = _disabledBrands.contains(b);
                            return DropdownMenuItem<String>(
                              value: b,
                              enabled: !disabled,
                              child: Text(
                                disabled ? '$b (временно недоступно)' : b,
                                overflow: TextOverflow.ellipsis,
                                style: disabled
                                    ? TextStyle(color: cs.onSurface.withOpacity(0.4))
                                    : null,
                              ),
                            );
                          }).toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            if (_disabledBrands.contains(v)) return;
                            _onBrandChanged(v);
                          },
                        ),
                        const SizedBox(height: 16),
                        if (_selectedBrand != null) ...[
                          const Text('Поиск модели:'),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _modelSearchController,
                            decoration: InputDecoration(
                              border: const OutlineInputBorder(),
                              prefixIcon: const Icon(Icons.search),
                              hintText: 'Например: A51, Redmi Note, Spark',
                              suffixIcon: _modelSearchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear),
                                      onPressed: () {
                                        _modelSearchController.clear();
                                      },
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _filteredModels.isEmpty
                                ? 'Ничего не найдено'
                                : 'Найдено моделей: ${_filteredModels.length}',
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            value: dropdownValue,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              border: OutlineInputBorder(),
                              labelText: 'Выберите модель',
                            ),
                            items: _filteredModels
                                .map((m) => DropdownMenuItem(
                                      value: m['id'].toString(),
                                      child: Text(
                                        m['model'] as String,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ))
                                .toList(),
                            onChanged: _filteredModels.isEmpty ? null : _onModelChanged,
                          ),
                        ],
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
                                    title: const Text('Хочу дешевле (аналог)'),
                                    value: isBudgetSelected,
                                    onChanged: (v) {
                                      final idx = v
                                          ? _variants.indexWhere(
                                              (x) => x['is_budget'] == true)
                                          : _variants.indexWhere(
                                              (x) => x['is_budget'] != true);
                                      if (idx >= 0) {
                                        setState(() => _selectedVariantIndex = idx);
                                      }
                                    },
                                  ),
                                if (visibleIndices.length > 1)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                                    child: DropdownButtonFormField<int>(
                                      value: _selectedVariantIndex,
                                      isExpanded: true,
                                      decoration: const InputDecoration(
                                        labelText: 'Выберите вариант',
                                        border: OutlineInputBorder(),
                                      ),
                                      items: visibleIndices.map((i) {
                                        final v = _variants[i];
                                        final vIsB = v['is_budget'] == true;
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
                                          setState(() => _selectedVariantIndex = i);
                                        }
                                      },
                                    ),
                                  ),
                                if (isBudgetSelected || noOriginal)
                                  Container(
                                    margin: const EdgeInsets.symmetric(horizontal: 16),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: cs.errorContainer,
                                      border: Border.all(color: cs.error),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          Icons.warning_amber_rounded,
                                          color: cs.onErrorContainer,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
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
                                    crossAxisAlignment: CrossAxisAlignment.start,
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
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _searchingSupplier ? null : _searchSupplier,
                            icon: _searchingSupplier
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.travel_explore),
                            label: const Text('Не нашли / нужно другое качество? Поиск у поставщика'),
                          ),
                        ],
                      ],
                    ),
                  ),
      ),
    );
  }
}
