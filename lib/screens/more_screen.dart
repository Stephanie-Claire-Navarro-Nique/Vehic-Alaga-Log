import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';
import '../services/cloudinary_service.dart';
import '../services/pending_photo_service.dart';
import '../utils/app_exception.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/delete_account_tile.dart';
import '../widgets/google_link_tile.dart';
import 'backup_screen.dart';
import 'change_password_screen.dart';
import 'recovery_question_screen.dart';
import 'documents_screen.dart';
import 'reminders_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';
import 'vehicle_list_screen.dart';
import '../widgets/car_loader.dart';

/// VIEW: the More tab.
class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  final _auth = AuthService();
  final _cloudinary = CloudinaryService();
  bool _photoBusy = false;

  /// Asks camera, gallery or remove. Uploads to Cloudinary, then saves the link.
  Future<void> _changePhoto() async {
    final messenger = ScaffoldMessenger.of(context);
    final pending = context.read<PendingPhotoService>();
    final hasPhoto = _auth.photoUrl != null || pending.profileFile != null;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Take a photo'),
              onTap: () => Navigator.of(ctx).pop('camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.of(ctx).pop('gallery'),
            ),
            if (hasPhoto)
              ListTile(
                leading: Icon(Icons.delete_outline,
                    color: Theme.of(ctx).colorScheme.error),
                title: Text('Remove photo',
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                onTap: () => Navigator.of(ctx).pop('remove'),
              ),
          ],
        ),
      ),
    );
    if (choice == null) return;
    try {
      if (choice == 'remove') {
        setState(() => _photoBusy = true);
        await pending.clearProfile();
        if (_auth.photoUrl != null) await _auth.removePhoto();
        messenger.showSnackBar(
          const SnackBar(content: Text('Profile picture removed.')),
        );
        return;
      }
      final source =
          choice == 'camera' ? ImageSource.camera : ImageSource.gallery;
      final file = await _cloudinary.pickImage(source);
      if (file == null) return;
      // No internet: keep the picture on the phone and upload it later.
      if (!await _cloudinary.canReach()) {
        await pending.addProfile(file);
        messenger.showSnackBar(
          const SnackBar(content: Text(
              'No internet. Your picture will upload when you are online.')),
        );
        return;
      }
      if (mounted) setState(() => _photoBusy = true);
      final url = await _cloudinary.upload(file);
      await _auth.setPhotoUrl(url);
      await pending.clearProfile();
      messenger.showSnackBar(
        const SnackBar(content: Text('Profile picture updated.')),
      );
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Future<void> _logout(BuildContext context) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Log out?',
      message: 'You can log in again any time. Your data stays saved.',
      confirmLabel: 'Log out',
    );
    if (!ok) return;
    // The app returns to the login screen by itself.
    await AuthService().signOut();
  }

  /// The picture (or the first letter, until there is one) in a circle,
  /// with a small camera badge to show that it can be changed.
  Widget _avatar(
      BuildContext context, String initial, String? url, File? local) {
    final scheme = Theme.of(context).colorScheme;
    const size = 64.0;
    final letter = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: scheme.primary, shape: BoxShape.circle),
      child: Text(
        initial,
        style: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w600,
          color: scheme.onPrimary,
        ),
      ),
    );
    final picture = local != null
        ? ClipOval(
            child: Image.file(
              local,
              width: size,
              height: size,
              fit: BoxFit.cover,
              cacheWidth: 256,
              errorBuilder: (context, error, stackTrace) => letter,
            ),
          )
        : url == null
        ? letter
        : ClipOval(
            child: Image.network(
              url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              cacheWidth: 256,
              // The letter shows while loading and if the link fails.
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : letter,
              errorBuilder: (context, error, stackTrace) => letter,
            ),
          );
    return Semantics(
      button: true,
      label: 'Change profile picture',
      child: GestureDetector(
        onTap: _photoBusy ? null : _changePhoto,
        child: SizedBox(
          width: size + 6,
          height: size + 6,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(left: 0, top: 0, child: picture),
              if (_photoBusy)
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6, bottom: 6),
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        color: Colors.black38,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: CarLoader(width: 40, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: scheme.outlineVariant,
                    ),
                  ),
                  child: Icon(
                    Icons.photo_camera,
                    size: 14,
                    color: scheme.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The signed-in person at the top: picture, name, and sign-in status.
  Widget _profile(BuildContext context, String username, bool google) {
    final scheme = Theme.of(context).colorScheme;
    final name = username.isEmpty ? 'Signed in' : username;
    final initial = name.characters.first.toUpperCase();
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            _avatar(
              context,
              initial,
              _auth.photoUrl,
              context.watch<PendingPhotoService>().profileFile,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    google ? 'Signed in · Google linked' : 'Signed in',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Tap the picture to change it',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A soft rounded card that holds a group of rows.
  Widget _group(List<Widget> rows) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(children: rows),
    );
  }

  /// A row that opens another screen.
  Widget _link(
    BuildContext context,
    IconData icon,
    String title,
    Widget Function() screen,
  ) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => screen()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = _auth;
    final username = auth.username;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _profile(context, username, auth.hasGoogle),
        const SizedBox(height: 16),
        _group([
          _link(context, Icons.notifications_active_outlined, 'Reminders',
              () => const RemindersScreen()),
          // Always shown: the driver license is there even for a bicycle owner.
          _link(context, Icons.description_outlined, 'Documents',
              () => const DocumentsScreen()),
          _link(context, Icons.bar_chart, 'Stats', () => const StatsScreen()),
          _link(context, Icons.two_wheeler, 'Vehicles',
              () => const VehicleListScreen()),
          _link(context, Icons.settings_outlined, 'Settings',
              () => const SettingsScreen()),
          _link(context, Icons.backup_outlined, 'Backup and export',
              () => const BackupScreen()),
        ]),
        const SizedBox(height: 16),
        _group([
          const GoogleLinkTile(),
          // A Google-only account has no password or recovery question.
          if (auth.hasPassword)
            _link(context, Icons.lock_reset, 'Change password',
                () => const ChangePasswordScreen()),
          if (auth.hasPassword)
            _link(context, Icons.help_outline, 'Recovery question',
                () => const RecoveryQuestionScreen()),
        ]),
        const SizedBox(height: 16),
        _group([
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Log out'),
            onTap: () => _logout(context),
          ),
          const DeleteAccountTile(),
        ]),
      ],
    );
  }
}
