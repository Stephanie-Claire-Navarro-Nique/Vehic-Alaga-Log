import 'package:material_ui/material_ui.dart';

import '../logic/recovery_crypto.dart';
import '../services/auth_service.dart';
import '../utils/app_exception.dart';
import '../utils/birthday_input.dart';
import '../widgets/date_pickers.dart';
import '../utils/validators.dart';
import '../widgets/auth_scaffold.dart';

/// VIEW: reset a forgotten password with the recovery question that was
/// picked when registering.
///
/// Step 1: type the username and see the question.
/// Step 2: type the answer and a new password. A correct answer changes the
/// password and returns to the login screen.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _auth = AuthService();
  final _username = TextEditingController();
  final _answer = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  /// Null while the owner is still on step 1.
  SecurityQuestion? _question;
  bool _loading = false;
  bool _hidePassword = true;

  @override
  void dispose() {
    _username.dispose();
    _answer.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _findQuestion() async {
    if (!_formKey.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _loading = true);
    try {
      final question = await _auth.recoveryQuestion(_username.text);
      if (mounted) setState(() => _question = question);
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reset() async {
    if (!_formKey.currentState!.validate()) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _loading = true);
    try {
      final refreshed = await _auth.resetPassword(
        username: _username.text,
        answer: _answer.text,
        newPassword: _password.text,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            refreshed
                ? 'Password changed. Please log in with your new password.'
                : 'Password changed. Please log in. Your recovery answer '
                    'could not be refreshed, so set it again with Change '
                    'password in the More tab.',
          ),
        ),
      );
      navigator.pop();
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _useAnotherUsername() {
    setState(() {
      _question = null;
      _answer.clear();
      _password.clear();
      _confirm.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final question = _question;
    return AuthScaffold(
      showBack: true,
      title: 'Forgot password',
      subtitle: question == null
          ? 'Type your username to see your recovery question.'
          : 'Answer your recovery question, then choose a new password.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _username,
              enabled: question == null && !_loading,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              decoration: authInputDecoration(
                context,
                label: 'Username',
                icon: Icons.person_outline,
              ),
              validator: Validators.username,
              onFieldSubmitted: (_) =>
                  (question != null || _loading) ? null : _findQuestion(),
            ),
            const SizedBox(height: 14),
            if (question == null)
              AuthButton(
                label: 'Continue',
                loading: _loading,
                onPressed: _findQuestion,
              )
            else ...[
              InputDecorator(
                decoration: authInputDecoration(
                  context,
                  label: 'Your recovery question',
                  icon: Icons.help_outline,
                ),
                child: Text(question.text),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _answer,
                readOnly: question.id == 'birthday',
                onTap: question.id == 'birthday' && !_loading
                    ? () => pickBirthday(context, _answer)
                    : null,
                enabled: !_loading,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.next,
                keyboardType: question.id == 'birthday'
                    ? TextInputType.number
                    : TextInputType.text,
                inputFormatters: question.id == 'birthday'
                    ? [BirthdayInputFormatter()]
                    : null,
                decoration: authInputDecoration(
                  context,
                  label: 'Your answer',
                  icon: Icons.question_answer_outlined,
                  helper: question.hint,
                ),
                validator: Validators.securityAnswer,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                enabled: !_loading,
                obscureText: _hidePassword,
                textInputAction: TextInputAction.next,
                decoration: authInputDecoration(
                  context,
                  label: 'New password',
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
                enabled: !_loading,
                obscureText: _hidePassword,
                textInputAction: TextInputAction.done,
                decoration: authInputDecoration(
                  context,
                  label: 'Confirm new password',
                  icon: Icons.lock_reset_outlined,
                ),
                validator: (v) =>
                    Validators.confirmPassword(v, _password.text),
                onFieldSubmitted: (_) => _loading ? null : _reset(),
              ),
              const SizedBox(height: 24),
              AuthButton(
                label: 'Reset password',
                loading: _loading,
                onPressed: _reset,
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _loading ? null : _useAnotherUsername,
                child: const Text('Use a different username'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
