import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import '../../../../core/network/supabase_config.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/i_auth_repository.dart';

class SupabaseAuthRepository implements IAuthRepository {
  final GoTrueClient _auth;

  SupabaseAuthRepository(this._auth);

  @override
  AuthUser? get currentUser => _map(_auth.currentUser);

  @override
  Stream<AuthUser?> watchUser() =>
      _auth.onAuthStateChange.map((state) => _map(state.session?.user));

  @override
  Future<void> signInWithEmail({required String email, required String password}) =>
      _guard(() => _auth.signInWithPassword(email: email, password: password));

  @override
  Future<bool> signUpWithEmail({required String email, required String password}) {
    return _guard(() async {
      final res = await _auth.signUp(
        email: email,
        password: password,
        emailRedirectTo: SupabaseConfig.authRedirect,
      );
      return res.session != null;
    });
  }

  @override
  Future<void> resendConfirmation(String email) => _guard(() => _auth.resend(
        type: OtpType.signup,
        email: email,
        emailRedirectTo: SupabaseConfig.authRedirect,
      ));

  @override
  Future<void> signInWithGoogle() {
    return _guard(() async {
      final launched = await _auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: SupabaseConfig.authRedirect,
        // Navegador externo: Google bloquea el login dentro de WebViews.
        authScreenLaunchMode: LaunchMode.externalApplication,
      );
      if (!launched) throw const AuthFailure('No se pudo abrir el navegador.');
    });
  }

  @override
  Future<void> signOut() => _guard(() => _auth.signOut());

  AuthUser? _map(User? user) =>
      user == null ? null : AuthUser(id: user.id, email: user.email);

  /// Traduce los errores de Supabase a mensajes en español.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      throw AuthFailure(_messageFor(e));
    } catch (_) {
      throw const AuthFailure('Sin conexión. Revisa tu internet e inténtalo de nuevo.');
    }
  }

  String _messageFor(AuthException e) {
    switch (e.code) {
      case 'invalid_credentials':
        return 'Correo o contraseña incorrectos.';
      case 'email_not_confirmed':
        return 'Confirma tu correo antes de entrar. Revisa tu bandeja de entrada.';
      case 'user_already_exists':
      case 'email_exists':
        return 'Ya existe una cuenta con ese correo.';
      case 'weak_password':
        return 'La contraseña es muy débil: usa al menos 6 caracteres.';
      case 'email_address_invalid':
      case 'validation_failed':
        return 'Escribe un correo válido.';
      case 'over_email_send_rate_limit':
      case 'over_request_rate_limit':
        return 'Demasiados intentos. Espera un minuto e inténtalo de nuevo.';
      case 'signup_disabled':
        return 'El registro de cuentas nuevas está desactivado.';
    }
    if (e is AuthRetryableFetchException) {
      return 'Sin conexión. Revisa tu internet e inténtalo de nuevo.';
    }
    return 'No se pudo completar la operación (${e.message}).';
  }
}
