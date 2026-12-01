import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../utils/app_exception.dart';
import '../utils/validators.dart';
import '../widgets/auth_scaffold.dart';

/// VIEW: create an account with a username and password.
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

  bool _loading = false;
  bool _hidePassword = true;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _loading = true);
    try {
      await _auth.register(_username.text, _password.text);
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
              textInputAction: TextInputAction.done,
              decoration: authInputDecoration(
                context,
                label: 'Confirm password',
                icon: Icons.lock_reset_outlined,
              ),
              validator: (v) => Validators.confirmPassword(v, _password.text),
              onFieldSubmitted: (_) => _loading ? null : _register(),
            ),
            const SizedBox(height: 24),
            AuthButton(
                label: 'Register', loading: _loading, onPressed: _register),
            const SizedBox(height: 28),
            const RoadDivider(label: 'Already registered?'),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed:
                  _loading ? null : () => Navigator.of(context).pop(),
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
