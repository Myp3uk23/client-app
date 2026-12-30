import 'db.dart';

/// Посредник между экранами и данными.
/// Когда появится сервер — перепишем только этот файл.
class Repository {
  static final Repository instance = Repository._();
  Repository._();

  final _db = DatabaseHelper.instance;

  // ---------- Пользователи ----------

  Future<int?> register(String login, String password, String phone) {
    return _db.registerUser(login, password, phone);
  }

  Future<Map<String, dynamic>?> login(String login, String password) {
    return _db.loginUser(login, password);
  }

  // ---------- Услуги ----------

  Future<List<Map<String, dynamic>>> getServices() {
    return _db.getServices();
  }

  Future<int> addService(String name, double price) {
    return _db.addService(name, price);
  }

  Future<int> deleteService(int id) {
    return _db.deleteService(id);
  }

  // ---------- Цены дисплеев ----------

  Future<List<String>> getDisplayBrands() {
    return _db.getDisplayBrands();
  }

  Future<List<Map<String, dynamic>>> getDisplayModels(String brand) {
    return _db.getDisplayModels(brand);
  }

  Future<double?> getDisplayPrice(String brand, String model) {
    return _db.getDisplayPrice(brand, model);
  }

  Future<void> replaceDisplayPrices(List<Map<String, dynamic>> items) {
    return _db.replaceDisplayPrices(items);
  }
}
