/// Заглушка-сервис для будущего поиска у внешнего поставщика
/// (poiskzip / poisk.im API / другой сайт).
///
/// Сейчас возвращает пустой результат и объясняет статус,
/// но интерфейс уже готов: сюда позже вставляем реальный HTTP-запрос.
class SupplierVariant {
  final String source;
  final String label;
  final double price;
  final bool isBudget;
  final String? note;

  SupplierVariant({
    required this.source,
    required this.label,
    required this.price,
    required this.isBudget,
    this.note,
  });
}

class SupplierSearchResult {
  final bool available;
  final String message;
  final List<SupplierVariant> variants;

  SupplierSearchResult({
    required this.available,
    required this.message,
    this.variants = const [],
  });
}

class SupplierService {
  static final SupplierService instance = SupplierService._();
  SupplierService._();

  // true — когда появится рабочий API/парсер
  static const bool isEnabled = false;
  static const String apiBaseUrl = '';

  Future<SupplierSearchResult> search({
    required String category,
    required String brand,
    required String model,
  }) async {
    if (!isEnabled) {
      return SupplierSearchResult(
        available: false,
        message:
            'Поиск у поставщика ещё не подключён. '
            'Позже здесь будет запрос к poiskzip / API поставщика.',
      );
    }

    // TODO: когда будет API:
    // 1) сформировать запрос (category, brand, model)
    // 2) распарсить ответ в List<SupplierVariant>
    // 3) вернуть available: true
    return SupplierSearchResult(
      available: false,
      message: 'Поставщик не вернул результатов',
    );
  }
}
