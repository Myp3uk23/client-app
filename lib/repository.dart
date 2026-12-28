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

  // Здесь дальше будут методы для услуг, заявок, магазина.
  // Все они будут выглядеть одинаково: Future<...> метод(...) { ... }
}
