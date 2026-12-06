import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../utils/app_exception.dart';
import '../utils/validators.dart';
import '../widgets/auth_scaffold.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

/// VIEW: log in with a username and password, or with Google.
/// After a successful login the app switches to the home screen by itself.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _auth = AuthService();
  final _username = TextEditingController();
  final _password = TextEditingController();

  bool _loading = false;
  bool _googleLoading = false;
  bool _hidePassword = true;

  bool get _busy => _loading || _googleLoading;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await _auth.signIn(_username.text, _password.text);
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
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
      title: 'Welcome back',
      subtitle: 'Log in to see your vehicles and reminders.',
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
              ),
              validator: Validators.username,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _password,
              obscureText: _hidePassword,
              textInputAction: TextInputAction.done,
              decoration: authInputDecoration(
                context,
                label: 'Password',
                icon: Icons.lock_outline,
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
              onFieldSubmitted: (_) => _busy ? null : _login(),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ForgotPasswordScreen(),
                          ),
                        ),
                child: const Text('Forgot password?'),
              ),
            ),
            const SizedBox(height: 10),
            AuthButton(
              label: 'Log in',
              loading: _loading,
              onPressed: _googleLoading ? () {} : _login,
            ),
            const SizedBox(height: 20),
            const RoadDivider(label: 'or'),
            const SizedBox(height: 16),
            GoogleButton(
              label: 'Continue with Google',
              loading: _googleLoading,
              onPressed: _loading ? () {} : _google,
            ),
            const SizedBox(height: 28),
            const RoadDivider(label: 'New here?'),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const RegisterScreen(),
                        ),
                      ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w600),
              ),
              child: const Text('Create an account'),
            ),
          ],
        ),
      ),
    );
  }
}
