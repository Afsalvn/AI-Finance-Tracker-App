import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Simple local authentication service for username/password login.
/// Credentials are stored locally with SHA-256 hashed passwords.
class AuthService {
  static const _keyUsername = 'auth_username';
  static const _keyPasswordHash = 'auth_password_hash';
  static const _keyIsRegistered = 'auth_is_registered';

  bool _isLoggedIn = false;
  String? _currentUser;

  bool get isLoggedIn => _isLoggedIn;
  String? get currentUser => _currentUser;

  /// Hash a password using SHA-256.
  String _hashPassword(String password) {
    final bytes = utf8.encode(password);
    return sha256.convert(bytes).toString();
  }

  /// Check if a user has already registered (first-time setup).
  Future<bool> isRegistered() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsRegistered) ?? false;
  }

  /// Register a new user with username and password.
  Future<bool> register(String username, String password) async {
    if (username.trim().isEmpty || password.trim().isEmpty) return false;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUsername, username.trim());
    await prefs.setString(_keyPasswordHash, _hashPassword(password));
    await prefs.setBool(_keyIsRegistered, true);

    _isLoggedIn = true;
    _currentUser = username.trim();
    return true;
  }

  /// Attempt login with username and password.
  Future<LoginResult> login(String username, String password) async {
    final prefs = await SharedPreferences.getInstance();
    final storedUsername = prefs.getString(_keyUsername);
    final storedHash = prefs.getString(_keyPasswordHash);

    if (storedUsername == null || storedHash == null) {
      return LoginResult.notRegistered;
    }

    if (username.trim() != storedUsername) {
      return LoginResult.invalidUsername;
    }

    if (_hashPassword(password) != storedHash) {
      return LoginResult.invalidPassword;
    }

    _isLoggedIn = true;
    _currentUser = storedUsername;
    return LoginResult.success;
  }

  /// Log out the current user.
  void logout() {
    _isLoggedIn = false;
    _currentUser = null;
  }
}

enum LoginResult {
  success,
  invalidUsername,
  invalidPassword,
  notRegistered,
}
