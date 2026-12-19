import 'package:material_ui/material_ui.dart';

import '../logic/recovery_crypto.dart';
import '../services/password_service.dart';
import '../utils/app_exception.dart';
import '../utils/birthday_input.dart';
import '../widgets/date_pickers.dart';
import '../utils/validators.dart';
import '../widgets/car_loader.dart';
import '../widgets/tire_loader.dart';

/// VIEW: change the password of the logged-in owner. The recovery question is
/// changed on its own screen.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = PasswordService();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  final _answer = TextEditingController();

  SecurityQuestion? _question;
  String? _loadError;
  bool _loading = true;
  bool _hide = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadQuestion();
  }

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    _answer.dispose();
    super.dispose();
  }

  Future<void> _loadQuestion() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final question = await _service.currentQuestion();
      if (mounted) setState(() => _question = question);
    } on AppException catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _saving = true);
    try {
      final recoverySaved = await _service.changePassword(
        currentPassword: _current.text,
        newPassword: _new.text,
        answer: _answer.text,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(recoverySaved
              ? 'Password changed.'
              : 'Password changed, but Forgot password was not updated. Save '
                  'your recovery question again to fix it.'),
        ),
      );
      if (mounted) navigator.pop();
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _decoration(String label, {String? helper}) {
    return InputDecoration(
      labelText: label,
      helperText: helper,
      border: const OutlineInputBorder(),
      suffixIcon: IconButton(
        tooltip: _hide ? 'Show' : 'Hide',
        icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
        onPressed: () => setState(() => _hide = !_hide),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) return const Center(child: TireLoader());
    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_loadError!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _loadQuestion,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    final question = _question;
    final isBirthday = question?.id == 'birthday';
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextFormField(
            controller: _current,
            obscureText: _hide,
            decoration: _decoration('Current password'),
            validator: (v) =>
                (v ?? '').isEmpty ? 'Enter your current password' : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _new,
            obscureText: _hide,
            decoration:
                _decoration('New password', helper: 'At least 8 characters'),
            validator: (v) {
              final base = Validators.password(v);
              if (base != null) return base;
              if (v == _current.text) {
                return 'Choose a password different from the current one.';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _confirm,
            obscureText: _hide,
            decoration: _decoration('Confirm new password'),
            validator: (v) => Validators.confirmPassword(v, _new.text),
          ),
          if (question != null) ...[
            const SizedBox(height: 24),
            Text(question.text,
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            TextFormField(
              controller: _answer,
              readOnly: isBirthday,
              onTap: isBirthday ? () => pickBirthday(context, _answer) : null,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType:
                  isBirthday ? TextInputType.number : TextInputType.text,
              inputFormatters:
                  isBirthday ? [BirthdayInputFormatter()] : null,
              decoration: const InputDecoration(
                labelText: 'Your recovery answer',
                helperText: 'Keeps Forgot password working',
                border: OutlineInputBorder(),
              ),
              validator: Validators.securityAnswer,
              onFieldSubmitted: (_) => _save(),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child:
                _saving ? const CarLoader() : const Text('Save password'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Change password')),
      body: _body(context),
    );
  }
}
