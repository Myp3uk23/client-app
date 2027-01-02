class Session {
  static Map<String, dynamic>? currentUser;

  static bool get isAdmin =>
      currentUser != null && (currentUser!['role'] ?? '') == 'admin';

  static void clear() {
    currentUser = null;
  }
}
