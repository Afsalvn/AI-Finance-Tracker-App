import 'package:biometric_storage/biometric_storage.dart';
import 'package:flutter/foundation.dart';

/// Service for biometric authentication and secure storage.
class BiometricService {
  BiometricStorageFile? _storageFile;
  bool _isAuthenticated = false;

  bool get isAuthenticated => _isAuthenticated;

  /// Check if biometric authentication is available on this device.
  Future<bool> isBiometricAvailable() async {
    try {
      final response = await BiometricStorage().canAuthenticate();
      return response == CanAuthenticateResponse.success;
    } catch (e) {
      debugPrint('Biometric check failed: $e');
      return false;
    }
  }

  /// Initialize the biometric storage file.
  Future<void> initialize() async {
    try {
      _storageFile = await BiometricStorage().getStorage(
        'private_finance_auth',
        options: StorageFileInitOptions(
          authenticationRequired: true,
          androidBiometricOnly: false,
        ),
      );
    } catch (e) {
      debugPrint('Biometric storage init failed: $e');
    }
  }

  /// Authenticate the user via biometrics.
  Future<bool> authenticate() async {
    if (_storageFile == null) {
      await initialize();
    }

    try {
      // Try to read from the storage — this triggers biometric prompt.
      final data = await _storageFile?.read();
      if (data == null) {
        // First time — write a marker to storage.
        await _storageFile?.write('authenticated');
      }
      _isAuthenticated = true;
      return true;
    } catch (e) {
      debugPrint('Biometric auth failed: $e');
      _isAuthenticated = false;
      return false;
    }
  }

  /// Store a secret value in biometric-protected storage.
  Future<void> storeSecret(String key, String value) async {
    try {
      final file = await BiometricStorage().getStorage(
        key,
        options: StorageFileInitOptions(
          authenticationRequired: true,
          androidBiometricOnly: false,
        ),
      );
      await file.write(value);
    } catch (e) {
      debugPrint('Store secret failed: $e');
    }
  }

  /// Retrieve a secret value from biometric-protected storage.
  Future<String?> readSecret(String key) async {
    try {
      final file = await BiometricStorage().getStorage(
        key,
        options: StorageFileInitOptions(
          authenticationRequired: true,
          androidBiometricOnly: false,
        ),
      );
      return await file.read();
    } catch (e) {
      debugPrint('Read secret failed: $e');
      return null;
    }
  }

  /// Lock the app (reset authentication state).
  void lock() {
    _isAuthenticated = false;
  }
}
