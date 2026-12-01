import 'package:material_ui/material_ui.dart';

/// Dangerous actions: the user must type [confirmText] before the button works.
Future<bool> showTypeToConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmText,
  String confirmLabel = 'Delete forever',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => _TypeToConfirmDialog(
      title: title,
      message: message,
      confirmText: confirmText,
      confirmLabel: confirmLabel,
    ),
  );
  return result ?? false;
}

class _TypeToConfirmDialog extends StatefulWidget {
  const _TypeToConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmText,
    required this.confirmLabel,
  });

  final String title;
  final String message;
  final String confirmText;
  final String confirmLabel;

  @override
  State<_TypeToConfirmDialog> createState() => _TypeToConfirmDialogState();
}

class _TypeToConfirmDialogState extends State<_TypeToConfirmDialog> {
  final _controller = TextEditingController();

  bool get _matches => _controller.text.trim() == widget.confirmText.trim();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Type "${widget.confirmText}" to confirm',
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _matches ? () => Navigator.of(context).pop(true) : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
