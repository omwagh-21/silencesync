import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/entities/user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_datasource.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource remoteDataSource;

  AuthRepositoryImpl({
    required this.remoteDataSource,
  });

  @override
  Future<UserEntity> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final firebaseUser = await remoteDataSource.register(
      name: name,
      email: email,
      password: password,
    );

    return _mapFirebaseUser(firebaseUser);
  }

  @override
  Future<UserEntity> login({
    required String email,
    required String password,
  }) async {
    final firebaseUser = await remoteDataSource.login(
      email: email,
      password: password,
    );

    return _mapFirebaseUser(firebaseUser);
  }

  @override
  Future<UserEntity> signInWithGoogle() async {
    return _mapFirebaseUser(await remoteDataSource.signInWithGoogle());
  }

  @override
  Future<void> logout() async {
    await remoteDataSource.logout();
  }

  UserEntity _mapFirebaseUser(User user) {
    return UserEntity(
      id: user.uid,
      email: user.email ?? '',
      name: user.displayName ?? '',
      photoUrl: user.photoURL,
    );
  }
}
