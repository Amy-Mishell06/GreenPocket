/// Usuario autenticado (Dart puro, sin depender de Supabase).
class AuthUser {
  final String id;
  final String? email;

  const AuthUser({required this.id, this.email});
}
