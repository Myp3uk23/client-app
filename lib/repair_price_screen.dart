import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'mems_service.dart';
import 'repository.dart';
import 'session.dart';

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
  static const double _displayLabor = 1500.0;
  static const double _batteryLabor = 1000.0;
  static const double _minDisplayTotal = 2800.0;
  static const double _minAnalogDisplayTotal = 2500.0;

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
  bool _wantBudget = false;
  bool _loading = true;
  bool _searchingMems = false;

  bool get _isBattery => widget.category == 'battery';
  bool get _isDisplay => widget.category == 'display';

  double get _laborCost => _isBattery ? _batteryLabor : _displayLabor;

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
      _wantBudget = false;
      _modelSearchController.clear();
    });
    final models = await _repo.getRepairModels(widget.category, brand);
    if (!mounted) return;
    setState(() {
      _models = models;
      _filteredModels = List.of(models);
    });
  }

  int _rankOfTier(String? tier) {
    switch (tier) {
      case 'orig_100':
        return 0;
      case 'orig':
        return 1;
      case 'orig_mems':
        return 2;
      case 'oled':
        return 3;
      case 'incell':
      case 'good_copy':
        return 4;
      case 'tft':
      case 'lcd':
        return 5;
      case 'cheap_copy':
        return 6;
      default:
        return 7;
    }
  }

  int _pickVariantIndex({required bool wantBudget}) {
    final matching = <int>[];
    for (int i = 0; i < _variants.length; i++) {
      if ((_variants[i]['is_budget'] == true) == wantBudget) {
        matching.add(i);
      }
    }
    if (matching.isEmpty) return -1;

    if (!wantBudget) {
      matching.sort((a, b) {
        final ra = _rankOfTier(_variants[a]['tier'] as String?);
        final rb = _rankOfTier(_variants[b]['tier'] as String?);
        if (ra != rb) return ra.compareTo(rb);
        return ((_variants[a]['price'] as num?) ?? 0)
            .compareTo((_variants[b]['price'] as num?) ?? 0);
      });
      return matching.first;
    }
    matching.sort((a, b) {
      final ra = _rankOfTier(_variants[a]['tier'] as String?);
      final rb = _rankOfTier(_variants[b]['tier'] as String?);
      if (ra != rb) return ra.compareTo(rb);
      return ((_variants[a]['price'] as num?) ?? 0)
          .compareTo((_variants[b]['price'] as num?) ?? 0);
    });
    return matching.first;
  }

  void _applyQuality({required bool wantBudget}) {
    final idx = _pickVariantIndex(wantBudget: wantBudget);
    if (idx < 0) return;

    setState(() {
      _wantBudget = wantBudget;
      _selectedVariantIndex = idx;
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

    List<Map<String, dynamic>> variants = [];
    if (info != null && info['variants'] is List) {
      variants = (info['variants'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (variants.isEmpty && info != null && info['price'] != null) {
      variants.add({
        'label': _isBattery ? 'Стандарт' : 'Аналог (стандарт)',
        'price': (info['price'] as num).toDouble(),
        'is_budget': true,
        'has_frame': false,
        'tier': 'cheap_copy',
        'is_risky': _isDisplay,
      });
    }

    final bool hasLocalOriginal = variants.any(
      (v) => v['is_budget'] != true && v['source'] != 'mems',
    );

    if (_isDisplay && !hasLocalOriginal) {
      try {
        final memsItems = await MemsService.instance.search(
          category: widget.category,
          brand: _selectedBrand!,
          model: modelName,
        );
        if (memsItems.isNotEmpty) {
          final item = memsItems.first;
          final lowName = item.name.toLowerCase();
          final hasFrame = lowName.contains('рамк') ||
              lowName.contains('с частью корпуса') ||
              lowName.contains('с корпусом');
          final label = hasFrame
              ? 'Оригинал (MEMS), в рамке'
              : 'Оригинал (MEMS)';

          variants.add({
            'label': label,
            'price': item.price,
            'is_budget': false,
            'has_frame': hasFrame,
            'tier': 'orig_mems',
            'is_risky': false,
            'source': 'mems',
            'mems_sku': item.sku,
            'mems_available': item.available,
            'mems_warehouse': item.warehouse,
          });
        }
      } catch (_) {}
    }

    variants.sort((a, b) {
      final ra = _rankOfTier(a['tier'] as String?);
      final rb = _rankOfTier(b['tier'] as String?);
      if (ra != rb) return ra.compareTo(rb);
      return ((a['price'] as num?) ?? 0)
          .compareTo((b['price'] as num?) ?? 0);
    });

    _variants = variants;

    final hasOrig = variants.any((v) => v['is_budget'] != true);
    final wantBudget = !hasOrig;
    final idx = _pickVariantIndex(wantBudget: wantBudget);

    if (!mounted) return;
    setState(() {
      _selectedModelId = modelId;
      _selectedModel = modelName;
      _wantBudget = wantBudget;
      _selectedVariantIndex = idx >= 0 ? idx : 0;
      _modelSearchController.clear();
      _filteredModels = List.of(_models);
    });
  }

  Future<void> _searchMemsRaw() async {
    if (_searchingMems) return;
    if (_selectedBrand == null || _selectedModel == null) {
      _show('Сначала выберите модель');
      return;
    }

    setState(() => _searchingMems = true);
    try {
      final results = await MemsService.instance.search(
        category: widget.category,
        brand: _selectedBrand!,
        model: _selectedModel!,
      );
      if (!mounted) return;

      if (results.isEmpty) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Вспомогательный склад MEMS TECH'),
            content: const Text(
              'На складе MEMS не найдено оригиналов для выбранной модели.\n\n'
              'Вспомогательный склад — не основной поставщик. Возможны задержки с поставкой.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Закрыть'),
              ),
            ],
          ),
        );
        return;
      }

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Вспомогательный склад MEMS TECH'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).colorScheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Не основной склад — возможны задержки с поставкой. '
                    'Найдены только оригиналы (дисплеи/АКБ). Цены оптовые, без работы.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: results.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final r = results[i];
                      return ListTile(
                        dense: true,
                        title: Text(r.name, style: const TextStyle(fontSize: 13)),
                        subtitle: Text(
                          '${r.warehouse}'
                          '${r.available.isEmpty ? '' : ' · в наличии: ${r.available}'}'
                          '\nАртикул: ${r.sku}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: Text(
                          '${r.price.toStringAsFixed(0)} ₽',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Закрыть'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) setState(() => _searchingMems = false);
    }
  }

  void _show(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _fmt(num v) {
    final isWhole = v == v.roundToDouble();
    return '${v.toStringAsFixed(isWhole ? 0 : 2)} ₽';
  }

  double _roundUpHundreds(num v) {
    return (v / 100).ceil() * 100.0;
  }

  double _calcTotal(double partPrice, {required bool isBudget}) {
    double base = partPrice + _laborCost;
    if (_isDisplay) {
      final minTotal = isBudget ? _minAnalogDisplayTotal : _minDisplayTotal;
      base = math.max(base, minTotal);
    }
    return _roundUpHundreds(base);
  }

  String _fullTitle(String brand, String model) {
    if (model.toLowerCase().startsWith(brand.toLowerCase() + ' ')) return model;
    return '$brand $model';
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
    final noOriginal = _variants.isNotEmpty && !hasOriginal;

    final visibleIndices = <int>[];
    for (int i = 0; i < _variants.length; i++) {
      if ((_variants[i]['is_budget'] == true) == _wantBudget) {
        visibleIndices.add(i);
      }
    }

    final double? partPrice = selectedVariant != null
        ? (selectedVariant['price'] as num).toDouble()
        : null;

    final double? total = partPrice != null
        ? _calcTotal(partPrice, isBudget: _wantBudget)
        : null;

    final bool isRiskySelected = _isDisplay && selectedVariant?['is_risky'] == true;
    final bool isMemsSelected = selectedVariant?['source'] == 'mems';

    final dropdownValue =
        (_selectedModelId != null &&
                _filteredModels.any((m) => m['id'].toString() == _selectedModelId))
            ? _selectedModelId
            : null;

    final searchActive = _modelSearchController.text.trim().isNotEmpty;

    final String memsWarehouse =
        (selectedVariant?['mems_warehouse'] as String?)?.trim() ?? '';
    final String memsAvailable =
        (selectedVariant?['mems_available'] as String?)?.trim() ?? '';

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
                          if (searchActive && _filteredModels.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              constraints: const BoxConstraints(maxHeight: 240),
                              decoration: BoxDecoration(
                                border: Border.all(color: cs.outlineVariant),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: ListView.builder(
                                shrinkWrap: true,
                                itemCount: math.min(_filteredModels.length, 8),
                                itemBuilder: (ctx, i) {
                                  final m = _filteredModels[i];
                                  return ListTile(
                                    dense: true,
                                    title: Text(
                                      m['model'] as String,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    onTap: () => _onModelChanged(m['id'].toString()),
                                  );
                                },
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Text(
                            _filteredModels.isEmpty
                                ? 'Ничего не найдено'
                                : 'Или выберите свою модель',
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
                                if (!_isBattery && hasOriginal && hasBudget)
                                  SwitchListTile(
                                    title: const Text('Хочу дешевле (аналог)'),
                                    value: _wantBudget,
                                    onChanged: (v) => _applyQuality(wantBudget: v),
                                  ),
                                if (visibleIndices.length > 1)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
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
                                if (isMemsSelected)
                                  Container(
                                    margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: cs.tertiaryContainer,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Запчасть с вспомогательного склада MEMS. '
                                      'Возможны задержки с поставкой.'
                                      '${memsWarehouse.isNotEmpty ? '\nСклад: $memsWarehouse' : ''}'
                                      '\nНаличие: ${memsAvailable.isNotEmpty ? memsAvailable : '—'}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: cs.onTertiaryContainer,
                                      ),
                                    ),
                                  ),
                                if (_isBattery)
                                  Container(
                                    margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: cs.errorContainer,
                                      border: Border.all(color: cs.error),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Icon(Icons.warning_amber_rounded, color: cs.onErrorContainer),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'АКБ (аналог)',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: cs.onErrorContainer,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Отличие только в производителе. Качество оригинала не гарантируется.',
                                                style: TextStyle(color: cs.onErrorContainer),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (!_isBattery && (_wantBudget || noOriginal))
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
                                        Icon(Icons.warning_amber_rounded, color: cs.onErrorContainer),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                noOriginal
                                                    ? 'ОРИГИНАЛ ОТСУТСТВУЕТ В ПРАЙСЕ'
                                                    : 'АНАЛОГ / РЕПЛИКА',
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
                                                style: TextStyle(color: cs.onErrorContainer),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (isRiskySelected)
                                  Container(
                                    margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: cs.errorContainer,
                                      border: Border.all(color: cs.error, width: 2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(Icons.report_problem_rounded, color: cs.onErrorContainer),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'НЕ РЕКОМЕНДУЕТСЯ К РЕМОНТУ',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: cs.onErrorContainer,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          '• Гарантия на запчасть не предоставляется\n'
                                          '• Возможны проблемы с работой датчиков\n'
                                          '• Батарея может разряжаться быстрее\n'
                                          '• Возможны проблемы с подсветкой и цветопередачей\n'
                                          '• Рекомендуется только как временное решение',
                                          style: TextStyle(
                                            color: cs.onErrorContainer,
                                            fontSize: 13,
                                            height: 1.4,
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
                                        _fullTitle(_selectedBrand!, _selectedModel!),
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
                                          const Expanded(
                                            child: Text(
                                              'Стоимость ремонта:',
                                              style: TextStyle(fontWeight: FontWeight.bold),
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
                          if (_isDisplay && Session.isAdmin) ...[
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _searchingMems ? null : _searchMemsRaw,
                              icon: _searchingMems
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.travel_explore),
                              label: const Text('Поиск на вспомогательном складе (MEMS TECH) — админ'),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
      ),
    );
  }
}
