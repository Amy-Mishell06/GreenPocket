import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../traffic_engine/domain/entities/traffic_status.dart';
import '../../../traffic_engine/presentation/widgets/mochi_peek.dart';
import '../providers/auth_provider.dart';
import '../widgets/google_sign_in_button.dart';

/// Inicio de sesión y registro: correo + contraseña o Google.
///
/// Login diferido (lazy login): la cuenta es opcional. La app funciona
/// completa sin sesión (los datos viven en el teléfono, ADR-001) y esta
/// pantalla se abre desde el menú de cuenta solo para respaldar en la nube.
/// Se cierra sola en cuanto la sesión queda iniciada.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    builder: (_) => const LoginScreen(),
    fullscreenDialog: true,
  );

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _isSignUp = false;
  bool _showPassword = false;
  String? _localError;
  late final AuthProvider _auth = context.read<AuthProvider>();

  @override
  void initState() {
    super.initState();
    _auth.addListener(_closeWhenSignedIn);
  }

  /// También cubre Google y el enlace del correo, que vuelven por deep link.
  void _closeWhenSignedIn() {
    if (_auth.isSignedIn && mounted) Navigator.of(context).maybePop();
  }

  @override
  void dispose() {
    _auth.removeListener(_closeWhenSignedIn);
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _setMode(bool signUp) {
    if (_isSignUp == signUp) return;
    context.read<AuthProvider>().clearError();
    setState(() {
      _isSignUp = signUp;
      _localError = null;
    });
  }

  /// Validación rápida antes de llamar a Supabase.
  String? _validate() {
    final email = _emailCtrl.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Escribe un correo válido.';
    }
    if (_passwordCtrl.text.length < 6) {
      return 'La contraseña debe tener al menos 6 caracteres.';
    }
    if (_isSignUp && _confirmCtrl.text != _passwordCtrl.text) {
      return 'Las contraseñas no coinciden.';
    }
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final error = _validate();
    setState(() => _localError = error);
    if (error != null) return;

    final auth = context.read<AuthProvider>();
    _isSignUp
        ? await auth.signUp(_emailCtrl.text, _passwordCtrl.text)
        : await auth.signIn(_emailCtrl.text, _passwordCtrl.text);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final pending = auth.pendingConfirmationEmail;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: Text('Ahora no', style: AppTextStyles.button),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: [
            const _BrandHeader(),
            const SizedBox(height: 16),
            Text(
              'Crear una cuenta es opcional: GreenPocket funciona sin ella y tus '
              'datos se quedan en este teléfono. Con una cuenta podrás respaldarlos '
              'en la nube.',
              style: AppTextStyles.label,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            if (pending != null)
              _ConfirmEmailCard(email: pending)
            else
              _buildForm(auth),
          ],
        ),
      ),
    );
  }

  Widget _buildForm(AuthProvider auth) {
    final error = _localError ?? auth.error;

    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Center(
                  child: NeoChip(
                    label: 'Iniciar sesión',
                    selected: !_isSignUp,
                    onTap: () => _setMode(false),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: NeoChip(
                    label: 'Crear cuenta',
                    selected: _isSignUp,
                    onTap: () => _setMode(true),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          NeoTextField(
            controller: _emailCtrl,
            label: 'Correo',
            hint: 'tu@correo.com',
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          NeoTextField(
            controller: _passwordCtrl,
            label: 'Contraseña',
            obscureText: !_showPassword,
            autofillHints: [
              _isSignUp ? AutofillHints.newPassword : AutofillHints.password,
            ],
            textInputAction: _isSignUp
                ? TextInputAction.next
                : TextInputAction.done,
            onSubmitted: _isSignUp ? null : (_) => _submit(),
            suffixIcon: IconButton(
              tooltip: _showPassword
                  ? 'Ocultar contraseña'
                  : 'Mostrar contraseña',
              icon: Icon(
                _showPassword
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
                color: AppColors.inkBorder,
              ),
              onPressed: () => setState(() => _showPassword = !_showPassword),
            ),
          ),
          if (_isSignUp) ...[
            const SizedBox(height: 12),
            NeoTextField(
              controller: _confirmCtrl,
              label: 'Repite la contraseña',
              obscureText: !_showPassword,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(
              error,
              style: AppTextStyles.body.copyWith(
                color: AppColors.statusRedAccent,
              ),
            ),
          ],
          const SizedBox(height: 20),
          NeoButton(
            label: auth.isBusy
                ? 'Un momento…'
                : _isSignUp
                ? 'Crear cuenta con correo'
                : 'Entrar con correo',
            icon: Icons.mail_rounded,
            onPressed: auth.isBusy ? null : _submit,
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(
                child: Divider(color: AppColors.inkBorder, thickness: 1.5),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('o', style: AppTextStyles.label),
              ),
              const Expanded(
                child: Divider(color: AppColors.inkBorder, thickness: 1.5),
              ),
            ],
          ),
          const SizedBox(height: 20),
          GoogleSignInButton(
            onPressed: auth.isBusy ? null : auth.signInWithGoogle,
          ),
        ],
      ),
    );
  }
}

/// Aviso tras registrarse: hay que abrir el enlace del correo.
class _ConfirmEmailCard extends StatelessWidget {
  final String email;

  const _ConfirmEmailCard({required this.email});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NeoCard(
          backgroundColor: AppColors.statusGreenBg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.mark_email_unread_rounded,
                size: 36,
                color: AppColors.inkBorder,
              ),
              const SizedBox(height: 10),
              Text('Revisa tu correo', style: AppTextStyles.title),
              const SizedBox(height: 6),
              Text(
                'Enviamos un enlace de confirmación a $email. '
                'Ábrelo desde este teléfono y volverás a GreenPocket con tu cuenta activa.',
                style: AppTextStyles.body,
              ),
              const SizedBox(height: 6),
              Text(
                '¿No llega? Revisa la carpeta de spam.',
                style: AppTextStyles.label,
              ),
            ],
          ),
        ),
        if (auth.error != null) ...[
          const SizedBox(height: 12),
          Text(
            auth.error!,
            style: AppTextStyles.body.copyWith(
              color: AppColors.statusRedAccent,
            ),
          ),
        ],
        const SizedBox(height: 20),
        NeoButton(
          label: auth.isBusy ? 'Enviando…' : 'Reenviar correo',
          icon: Icons.refresh_rounded,
          backgroundColor: AppColors.surfaceCard,
          onPressed: auth.isBusy
              ? null
              : () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await auth.resendConfirmation();
                  if (auth.error == null) {
                    messenger.showSnackBar(
                      const SnackBar(
                        backgroundColor: AppColors.inkBorder,
                        content: Text(
                          'Listo: te reenviamos el correo de confirmación.',
                        ),
                      ),
                    );
                  }
                },
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: auth.backToLogin,
          child: Text('Volver a iniciar sesión', style: AppTextStyles.button),
        ),
      ],
    );
  }
}

/// Marca con Mochi asomado encima, saludando con la patita.
class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  static const double _mochiWidth = 170;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        Padding(
          padding: EdgeInsets.only(top: MochiPeek.overhang(_mochiWidth)),
          child: NeoCard(
            backgroundColor: AppColors.statusGreenBg,
            child: SizedBox(
              width: double.infinity,
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Text(
                    'GreenPocket',
                    style: AppTextStyles.title.copyWith(fontSize: 28),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tu presupuesto convertido en un semáforo diario.',
                    style: AppTextStyles.label,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
        const MochiPeek(
          status: TrafficStatus.green,
          width: _mochiWidth,
          greeting: MochiGreeting.wave,
          semanticsLabel: '¡Hola! Soy Mochi, te ayudo a cuidar tu presupuesto.',
        ),
      ],
    );
  }
}
