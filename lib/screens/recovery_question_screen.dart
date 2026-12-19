import 'package:material_ui/material_ui.dart';

import '../logic/recovery_crypto.dart';
import '../services/password_service.dart';
import '../utils/app_exception.dart';
import '../widgets/car_loader.dart';
import '../widgets/security_question_fields.dart';

/// VIEW: change the recovery question of the logged-in owner. The password
/// stays the same.
class RecoveryQuestionScreen extends StatefulWidget {
  const RecoveryQuestionScreen({super.key});

  @override
  State<RecoveryQuestionScreen> createState() => _RecoveryQuestionScreenState();
}

class _RecoveryQuestionScreenState extends State<RecoveryQuestionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = PasswordService();
  final _current = TextEditingController();
  final _answer = TextEditingController();

  String _questionId = securityQuestions.first.id;
  bool _hide = true;
  bool _saving = false;

  @override
  void dispose() {
    _current.dispose();
    _answer.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _saving = true);
    try {
      await _service.changeRecovery(
        currentPassword: _current.text,
        questionId: _questionId,
        answer: _answer.text,
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('Recovery question saved.')),
      );
      if (mounted) navigator.pop();
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recovery question')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Forgot password uses this. Your password will not change.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _current,
              enabled: !_saving,
              obscureText: _hide,
              decoration: InputDecoration(
                labelText: 'Current password',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: _hide ? 'Show' : 'Hide',
                  icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
              validator: (v) =>
                  (v ?? '').isEmpty ? 'Enter your current password' : null,
            ),
            const SizedBox(height: 16),
            SecurityQuestionFields(
              questionId: _questionId,
              onQuestionChanged: (id) => setState(() => _questionId = id),
              answer: _answer,
              enabled: !_saving,
              decoration: (label, icon, {helper}) => InputDecoration(
                labelText: label,
                helperText: helper,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: _save,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child:
                  _saving ? const CarLoader() : const Text('Save question'),
            ),
          ],
        ),
      ),
    );
  }
}
