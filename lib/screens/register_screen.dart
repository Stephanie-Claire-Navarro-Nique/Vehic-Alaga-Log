import 'package:material_ui/material_ui.dart';

import '../logic/recovery_crypto.dart';
import '../services/auth_service.dart';
import '../utils/app_exception.dart';
import '../utils/validators.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/security_question_fields.dart';

/// VIEW: create an account with a username and password, or with Google.
/// After registering, the owner goes back to the login screen to log in.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _auth = AuthService();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _answer = TextEditingController();

  String _questionId = securityQuestions.first.id;
  bool _loading = false;
  bool _googleLoading = false;
  bool _hidePassword = true;

  bool get _busy => _loading || _googleLoading;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _confirm.dispose();
    _answer.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _loading = true);
    try {
      await _auth.register(
        _username.text,
        _password.text,
        questionId: _questionId,
        answer: _answer.text,
      );
      // Success: back to the login screen to confirm with the new account.
      messenger.showSnackBar(
        const SnackBar(content: Text('Account created. Please log in.')),
      );
      navigator.pop();
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _google() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _googleLoading = true);
    try {
      final done = await _auth.signInWithGoogle();
      if (!done) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Google sign-in was cancelled.')),
        );
      }
      // On success the app switches to the home screen by itself.
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _googleLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      showBack: true,
      title: 'Create your account',
      subtitle: 'Pick a username and password. Your logs stay yours alone.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _username,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.next,
              decoration: authInputDecoration(
                context,
                label: 'Username',
                icon: Icons.person_outline,
                helper: '3 to 20 letters, numbers or underscore',
              ),
              validator: Validators.username,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _password,
              obscureText: _hidePassword,
              textInputAction: TextInputAction.next,
              decoration: authInputDecoration(
                context,
                label: 'Password',
                icon: Icons.lock_outline,
                helper: 'At least 8 characters',
                suffix: IconButton(
                  tooltip: _hidePassword ? 'Show' : 'Hide',
                  icon: Icon(_hidePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                  onPressed: () =>
                      setState(() => _hidePassword = !_hidePassword),
                ),
              ),
              validator: Validators.password,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _confirm,
              obscureText: _hidePassword,
              textInputAction: TextInputAction.next,
              decoration: authInputDecoration(
                context,
                label: 'Confirm password',
                icon: Icons.lock_reset_outlined,
              ),
              validator: (v) => Validators.confirmPassword(v, _password.text),
            ),
            const SizedBox(height: 24),
            Text(
              'Recovery question',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'There is no email, so this is the only way to get back in if '
              'you forget your password. Choose an answer only you know.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 14),
            SecurityQuestionFields(
              questionId: _questionId,
              onQuestionChanged: (id) => setState(() => _questionId = id),
              answer: _answer,
              enabled: !_busy,
              decoration: (label, icon, {helper}) => authInputDecoration(
                context,
                label: label,
                icon: icon,
                helper: helper,
              ),
              onSubmitted: () => _busy ? null : _register(),
            ),
            const SizedBox(height: 24),
            AuthButton(
              label: 'Register',
              loading: _loading,
              onPressed: _googleLoading ? () {} : _register,
            ),
            const SizedBox(height: 20),
            const RoadDivider(label: 'or'),
            const SizedBox(height: 16),
            GoogleButton(
              label: 'Sign up with Google',
              loading: _googleLoading,
              onPressed: _loading ? () {} : _google,
            ),
            const SizedBox(height: 28),
            const RoadDivider(label: 'Already registered?'),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed:
                  _busy ? null : () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w600),
              ),
              child: const Text('Log in'),
            ),
          ],
        ),
      ),
    );
  }
}
