import 'package:material_ui/material_ui.dart';

import 'empty_state.dart';

/// Placeholder for features that are built in the next batches.
class ComingSoon extends StatelessWidget {
  const ComingSoon({super.key, required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: icon,
      title: title,
      message: 'This part of the app is built in the next update.',
    );
  }
}
