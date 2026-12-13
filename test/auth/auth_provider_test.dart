import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/features/auth/domain/entities/auth_user.dart';
import 'package:green_pocket/features/auth/domain/repositories/i_auth_repository.dart';
import 'package:green_pocket/features/auth/presentation/providers/auth_provider.dart';

class _FakeAuthRepository implements IAuthRepository {
  final _users = StreamController<AuthUser?>.broadcast();
  bool autoConfirm = false;
  AuthFailure? nextFailure;
  String? resentTo;

  void emit(AuthUser? user) => _users.add(user);

  void _maybeFail() {
    final f = nextFailure;
    nextFailure = null;
    if (f != null) throw f;
  }

  @override
  AuthUser? get currentUser => null;

  @override
  Stream<AuthUser?> watchUser() => _users.stream;

  @override
  Future<void> signInWithEmail({required String email, required String password}) async =>
      _maybeFail();

  @override
  Future<bool> signUpWithEmail({required String email, required String password}) async {
    _maybeFail();
    return autoConfirm;
  }

  @override
  Future<void> resendConfirmation(String email) async {
    _maybeFail();
    resentTo = email;
  }

  @override
  Future<void> signInWithGoogle() async => _maybeFail();

  @override
  Future<void> signOut() async => emit(null);
}

void main() {
  late _FakeAuthRepository repo;
  late AuthProvider auth;

  setUp(() {
    repo = _FakeAuthRepository();
    auth = AuthProvider(repo)..init();
  });

  test('Registro con confirmación pendiente guarda el correo (sin espacios)', () async {
    await auth.signUp('  ana@correo.com ', 'secreta1');
    expect(auth.pendingConfirmationEmail, 'ana@correo.com');
    expect(auth.isSignedIn, isFalse);

    await auth.resendConfirmation();
    expect(repo.resentTo, 'ana@correo.com');
  });

  test('Al llegar la sesión por deep link se limpia el aviso de confirmación', () async {
    await auth.signUp('ana@correo.com', 'secreta1');
    repo.emit(const AuthUser(id: 'u1', email: 'ana@correo.com'));
    await pumpEventQueue();
    expect(auth.isSignedIn, isTrue);
    expect(auth.pendingConfirmationEmail, isNull);
  });

  test('Los errores se muestran y no dejan la UI ocupada', () async {
    repo.nextFailure = const AuthFailure('Correo o contraseña incorrectos.');
    await auth.signIn('ana@correo.com', 'mala');
    expect(auth.error, 'Correo o contraseña incorrectos.');
    expect(auth.isBusy, isFalse);

    await auth.signIn('ana@correo.com', 'buena1');
    expect(auth.error, isNull);
  });

  test('Cerrar sesión vuelve al login', () async {
    repo.emit(const AuthUser(id: 'u1'));
    await pumpEventQueue();
    expect(auth.isSignedIn, isTrue);

    await auth.signOut();
    await pumpEventQueue();
    expect(auth.isSignedIn, isFalse);
  });
}
