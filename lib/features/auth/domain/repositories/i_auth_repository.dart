import '../entities/auth_user.dart';

/// Errores de autenticación ya traducidos para mostrarse al usuario.
class AuthFailure implements Exception {
  final String message;
  const AuthFailure(this.message);

  @override
  String toString() => message;
}

/// Contrato de autenticación. La implementación usa Supabase Auth.
abstract class IAuthRepository {
  /// Usuario con sesión al abrir la app (la sesión se guarda en el teléfono).
  AuthUser? get currentUser;

  /// Emite el usuario cada vez que inicia o cierra sesión.
  Stream<AuthUser?> watchUser();

  Future<void> signInWithEmail({required String email, required String password});

  /// Crea la cuenta y envía el correo de confirmación.
  /// Devuelve true si la cuenta quedó lista sin confirmar (autoconfirmación).
  Future<bool> signUpWithEmail({required String email, required String password});

  Future<void> resendConfirmation(String email);

  /// Abre el navegador con Google; la sesión llega por deep link.
  Future<void> signInWithGoogle();

  Future<void> signOut();
}
