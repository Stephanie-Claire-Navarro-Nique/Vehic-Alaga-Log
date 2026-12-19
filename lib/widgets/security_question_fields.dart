import 'package:material_ui/material_ui.dart';

import '../logic/recovery_crypto.dart';
import '../utils/birthday_input.dart';
import '../utils/validators.dart';
import 'date_pickers.dart';

/// Builds the look of a field, so the Register screen (rounded, filled) and
/// the Change password screen (plain outline) can each use their own style.
typedef FieldDecorationBuilder = InputDecoration Function(
  String label,
  IconData icon, {
  String? helper,
});

/// The recovery question dropdown and its answer box. Used when registering
/// and when changing the password. The screen keeps the chosen question id
/// and the answer text.
///
/// The question list opens right under the field and is exactly as wide as
/// the field, so it lines up with the other text fields.
class SecurityQuestionFields extends StatelessWidget {
  const SecurityQuestionFields({
    super.key,
    required this.questionId,
    required this.onQuestionChanged,
    required this.answer,
    required this.decoration,
    this.enabled = true,
    this.onSubmitted,
  });

  final String questionId;
  final ValueChanged<String> onQuestionChanged;
  final TextEditingController answer;
  final FieldDecorationBuilder decoration;
  final bool enabled;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final question = questionById(questionId) ?? securityQuestions.first;
    final isBirthday = question.id == 'birthday';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            return PopupMenuButton<String>(
              enabled: enabled,
              initialValue: question.id,
              position: PopupMenuPosition.under,
              offset: const Offset(0, 4),
              // Same width as the text field above and below it.
              constraints: BoxConstraints.tightFor(width: box.maxWidth),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onSelected: (id) {
                // An answer to the old question does not fit the new one.
                if (id != question.id) answer.clear();
                onQuestionChanged(id);
              },
              itemBuilder: (context) => [
                for (final q in securityQuestions)
                  PopupMenuItem<String>(
                    value: q.id,
                    child: Text(
                      q.text,
                      style: q.id == question.id
                          ? const TextStyle(fontWeight: FontWeight.w600)
                          : null,
                    ),
                  ),
              ],
              child: InputDecorator(
                decoration: decoration('Recovery question', Icons.help_outline)
                    .copyWith(
                  suffixIcon: const Icon(Icons.arrow_drop_down),
                  enabled: enabled,
                ),
                child: Text(
                  question.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: answer,
          enabled: enabled,
          readOnly: isBirthday,
          onTap: isBirthday && enabled
              ? () => pickBirthday(context, answer)
              : null,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          keyboardType: isBirthday ? TextInputType.number : TextInputType.text,
          inputFormatters: isBirthday ? [BirthdayInputFormatter()] : null,
          decoration: decoration(
            'Your answer',
            Icons.question_answer_outlined,
            helper: question.hint ?? 'You will need it if you forget your password',
          ),
          validator: isBirthday ? birthdayError : Validators.securityAnswer,
          onFieldSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
        ),
      ],
    );
  }
}