import 'package:material_ui/material_ui.dart';

import '../services/password_service.dart';
import '../utils/app_exception.dart';
import '../utils/validators.dart';

/// VIEW: change the password of the logged-in owner.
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

  bool _hide = true;
  bool _saving = false;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _saving = true);
    try {
      await _service.changePassword(
        currentPassword: _current.text,
        newPassword: _new.text,
      );
      messenger.showSnackBar(const SnackBar(content: Text('Password changed.')));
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Change password')),
      body: Form(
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
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save password'),
            ),
          ],
        ),
      ),
    );
  }
}
