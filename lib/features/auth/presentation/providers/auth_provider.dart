import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/i_auth_repository.dart';

/// Estado de la sesión. La UI solo decide qué pantalla mostrar con [user].
class AuthProvider extends ChangeNotifier {
  final IAuthRepository _repository;

  AuthProvider(this._repository) : _user = _repository.currentUser;

  StreamSubscription<AuthUser?>? _sub;
  AuthUser? _user;
  bool _busy = false;
  String? _error;
  String? _pendingEmail;

  AuthUser? get user => _user;
  bool get isSignedIn => _user != null;
  bool get isBusy => _busy;
  String? get error => _error;

  /// Correo al que se envió la confirmación (muestra el aviso "revisa tu correo").
  String? get pendingConfirmationEmail => _pendingEmail;

  void init() {
    _sub ??= _repository.watchUser().listen((user) {
      _user = user;
      if (user != null) _pendingEmail = null;
      notifyListeners();
    });
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  Future<void> signIn(String email, String password) =>
      _run(() => _repository.signInWithEmail(email: email.trim(), password: password));

  Future<void> signUp(String email, String password) => _run(() async {
        final ready =
            await _repository.signUpWithEmail(email: email.trim(), password: password);
        if (!ready) _pendingEmail = email.trim();
      });

  Future<void> resendConfirmation() async {
    final email = _pendingEmail;
    if (email == null) return;
    await _run(() => _repository.resendConfirmation(email));
  }

  /// La sesión llega después por deep link; aquí solo se abre el navegador.
  Future<void> signInWithGoogle() => _run(_repository.signInWithGoogle);

  Future<void> signOut() => _run(_repository.signOut);

  void backToLogin() {
    _pendingEmail = null;
    _error = null;
    notifyListeners();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await action();
    } on AuthFailure catch (e) {
      _error = e.message;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
