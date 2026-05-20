import 'dart:convert';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class EncryptionService {
  static const _keyName = 'db_encryption_key';
  static const _keyLength = 32;

  final FlutterSecureStorage _secureStorage;

  EncryptionService() : _secureStorage = const FlutterSecureStorage();

  Future<String> getOrCreateKey() async {
    String? key = await _secureStorage.read(key: _keyName);
    if (key != null && key.length == _keyLength) {
      return key;
    }

    final newKey = _generateRandomKey();
    await _secureStorage.write(key: _keyName, value: newKey);
    return newKey;
  }

  Future<bool> hasExistingKey() async {
    final key = await _secureStorage.read(key: _keyName);
    return key != null && key.length == _keyLength;
  }

  String _generateRandomKey() {
    final random = Random.secure();
    final bytes = List<int>.generate(_keyLength, (_) => random.nextInt(256));
    return base64.encode(bytes).substring(0, _keyLength);
  }
}
