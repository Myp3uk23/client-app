import 'db.dart';

/// Посредник между экранами и данными.
/// Сейчас работает с локальной базой.
/// Когда появится сервер — перепишем только этот файл,
/// а все экраны останутся как есть.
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
}
