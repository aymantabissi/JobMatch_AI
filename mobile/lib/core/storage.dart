
import 'package:flutter_secure_storage/flutter_secure_storage.dart'; //hade mktbaa kkthlina  khzno token fo local storage 
import 'package:flutter_riverpod/flutter_riverpod.dart';//bch n9dro nwslo tokenstorage mn aya blassa fi app blama nhtajo n3awdo creyiw hade token fi kola mara 

class TokenStorage {
  static const _key = 'jwt_token';

  final _storage = const FlutterSecureStorage();

  Future<String?> read() {
    return _storage.read(key: _key); //read 
  }

  Future<void> save(String token) {
    return _storage.write(key: _key, value: token); //save jwt_token = abc123xyz
  }

  Future<void> clear() {
    return _storage.delete(key: _key); //delete mnine kdire logout ktm7i token
  }
}

final tokenStorageProvider = Provider<TokenStorage>((ref) { //Provider est une mthode pour object accessible  tout l appliction
  return TokenStorage();
});
