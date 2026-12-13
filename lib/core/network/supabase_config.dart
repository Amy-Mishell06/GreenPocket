/// Configuración del cliente Supabase (ADR-001).
///
/// La clave publicable es pública por diseño: la seguridad de los datos la
/// dan las políticas RLS (docs/04_SUPABASE.md). Se pueden sobrescribir al
/// compilar con `--dart-define=SUPABASE_URL=...` / `SUPABASE_KEY=...`.
class SupabaseConfig {
  SupabaseConfig._();

  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://xackpjftotbcfzswdnof.supabase.co',
  );

  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_KEY',
    defaultValue: 'sb_publishable_U4uZ1tKNleh83Mi2RlWTng_Ac4rGria',
  );

  /// Deep link al que vuelven el correo de confirmación y el login con Google.
  /// Debe estar en Supabase → Authentication → URL Configuration → Redirect URLs,
  /// y coincidir con AndroidManifest.xml e ios/Runner/Info.plist.
  static const String authRedirect = 'greenpocket://login-callback';
}
