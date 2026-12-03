import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../utils/app_exception.dart';

/// A row for the More tab. A username account can link Google here, so the
/// owner can log in either way and see the same data. Once Google is linked,
/// the row only says so.
class GoogleLinkTile extends StatefulWidget {
  const GoogleLinkTile({super.key});

  @override
  State<GoogleLinkTile> createState() => _GoogleLinkTileState();
}

class _GoogleLinkTileState extends State<GoogleLinkTile> {
  final _auth = AuthService();
  bool _busy = false;

  Future<void> _link() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final done = await _auth.linkGoogle();
      messenger.showSnackBar(SnackBar(
        content: Text(done
            ? 'Google linked. You can now log in with Google too.'
            : 'Google linking was cancelled.'),
      ));
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_auth.hasGoogle) {
      return const ListTile(
        leading: Icon(Icons.check_circle_outline),
        title: Text('Google linked'),
        subtitle: Text('You can log in with Google.'),
      );
    }
    return ListTile(
      leading: const Icon(Icons.link),
      title: const Text('Link Google account'),
      subtitle: const Text('Log in either way and keep the same data.'),
      trailing: _busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.chevron_right),
      onTap: _busy ? null : _link,
    );
  }
}
