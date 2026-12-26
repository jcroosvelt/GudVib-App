import 'dart:typed_data';

import 'package:gudvib/core/storage/blob_store.dart';
import 'package:gudvib/features/auth/data/auth_repository.dart';
import 'package:gudvib/features/auth/data/google_token_source.dart';
import 'package:gudvib/features/auth/data/session_store.dart';

/// Already signed in, so that the other screens can be tested.
class SignedInRepository implements AuthRepository {
  @override
  bool get isConfigured => true;

  @override
  Future<AuthSession?> restore() async => const AuthSession(
    account: Account(username: 'testeur', displayName: 'Compte Test'),
  );

  @override
  Future<AuthSession> signInWithGoogle({String? pin, bool forgotPin = false}) =>
      throw UnimplementedError();

  @override
  Future<void> setPin(String pin, {String? currentPin}) =>
      throw UnimplementedError();

  @override
  Future<UsernameStatus> checkUsername(String username) =>
      throw UnimplementedError();

  @override
  Future<Account> createProfile(String username, String displayName) =>
      throw UnimplementedError();

  @override
  Future<void> signOut() async {}
}

class FakeGoogle implements GoogleTokenSource {
  @override
  bool get isSupported => true;

  @override
  Future<String> idToken() async => 'google-id-token';

  @override
  Future<void> signOut() async {}
}

class MemoryStore implements SessionStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

class MemoryBlobs implements BlobStore {
  final values = <String, Uint8List>{};

  @override
  Future<void> put(String key, Uint8List bytes) async => values[key] = bytes;

  @override
  Future<Uint8List?> get(String key) async => values[key];

  @override
  Future<void> delete(String key) async => values.remove(key);
}
