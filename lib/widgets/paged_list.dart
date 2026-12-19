import 'package:material_ui/material_ui.dart';

import '../utils/app_constants.dart';

/// Shows a long list a few items at a time with a "Show more" button, so the
/// screen is not flooded once there are many records.
///
/// [builder] gets how many items to show now, and a [footer] to put after the
/// last visible item (null when the whole list already fits on one page).
class PagedList extends StatefulWidget {
  const PagedList({
    super.key,
    required this.total,
    required this.builder,
    this.pageSize = AppConstants.pageSize,
  });

  final int total;
  final int pageSize;
  final Widget Function(BuildContext context, int visible, Widget? footer)
      builder;

  @override
  State<PagedList> createState() => _PagedListState();
}

class _PagedListState extends State<PagedList> {
  late int _limit = widget.pageSize;

  @override
  Widget build(BuildContext context) {
    final visible = _limit < widget.total ? _limit : widget.total;
    final footer = widget.total <= widget.pageSize
        ? null
        : _Footer(
            visible: visible,
            total: widget.total,
            pageSize: widget.pageSize,
            onMore: () => setState(() => _limit = visible + widget.pageSize),
            onLess: () => setState(() => _limit = widget.pageSize),
          );
    return widget.builder(context, visible, footer);
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.visible,
    required this.total,
    required this.pageSize,
    required this.onMore,
    required this.onLess,
  });

  final int visible;
  final int total;
  final int pageSize;
  final VoidCallback onMore;
  final VoidCallback onLess;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final remaining = total - visible;
    final next = remaining < pageSize ? remaining : pageSize;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Text('Showing $visible of $total',
              style: theme.textTheme.bodySmall),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (remaining > 0)
                TextButton(
                  onPressed: onMore,
                  child: Text('Show $next more'),
                ),
              if (visible > pageSize)
                TextButton(onPressed: onLess, child: const Text('Show less')),
            ],
          ),
        ],
      ),
    );
  }
}
