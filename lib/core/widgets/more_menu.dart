import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'dialogs.dart';
import '../theme/app_motion.dart';

const String _kMore = 'more-options';
const String _kBack = 'more-back';

/// The three dots, with a short menu: what you use often, and the rest one
/// step further under "Meer opties".
class MoreMenuButton extends StatefulWidget {
  const MoreMenuButton({
    super.key,
    required this.items,
    required this.onSelected,
    this.more = const [],
    this.last = const [],
    this.tooltip,
  });

  /// The short menu.
  final List<PopupMenuEntry<String>> items;

  /// Behind "Meer opties", which is there only when this holds something.
  final List<PopupMenuEntry<String>> more;

  /// Under a line at the end: what throws something away.
  final List<PopupMenuEntry<String>> last;

  final ValueChanged<String> onSelected;
  final String? tooltip;

  @override
  State<MoreMenuButton> createState() => _MoreMenuButtonState();
}

class _MoreMenuButtonState extends State<MoreMenuButton> {
  final _button = GlobalKey<PopupMenuButtonState<String>>();

  Future<void> _picked(String value) async {
    if (value != _kMore) {
      widget.onSelected(value);
      return;
    }
    final box = context.findRenderObject()! as RenderBox;
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final next = await showMenu<String>(
      popUpAnimationStyle: AppMotion.popup,
      context: context,
      position: RelativeRect.fromRect(
        box.localToGlobal(Offset.zero, ancestor: overlay) & box.size,
        Offset.zero & overlay.size,
      ),
      items: [
        const PopupMenuItem<String>(
          value: _kBack,
          child: _MoreLabel(icon: Icons.chevron_left, back: true),
        ),
        menuLine(context),
        ...widget.more,
      ],
    );
    if (next == null || !mounted) return;
    if (next == _kBack) {
      _button.currentState?.showButtonMenu();
    } else {
      widget.onSelected(next);
    }
  }

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    popUpAnimationStyle: AppMotion.popup,
    key: _button,
    tooltip: widget.tooltip,
    onSelected: _picked,
    itemBuilder: (context) => [
      ...widget.items,
      if (widget.more.isNotEmpty)
        const PopupMenuItem<String>(
          value: _kMore,
          child: _MoreLabel(icon: Icons.more_vert, back: false),
        ),
      if (widget.last.isNotEmpty) ...[menuLine(context), ...widget.last],
    ],
  );
}

class _MoreLabel extends StatelessWidget {
  const _MoreLabel({required this.icon, required this.back});

  final IconData icon;
  final bool back;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Row(
      children: [
        Icon(icon, size: kMenuIcon, color: muted),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            'Meer opties',
            style: back
                ? theme.textTheme.titleMedium
                : theme.textTheme.bodyLarge,
          ),
        ),
        if (!back) Icon(Icons.chevron_right, size: kMenuIcon, color: muted),
      ],
    );
  }
}
