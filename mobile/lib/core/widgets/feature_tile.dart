import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import '../theme/app_theme.dart';

/// What a smart tool works with. The three AI names are the same in both languages, as on the website.
enum AiBadge { rag, camera, vision, range }

class _Badge extends StatelessWidget {
  const _Badge(this.badge);

  final AiBadge badge;

  @override
  Widget build(BuildContext context) {
    final (label, icon) = switch (badge) {
      AiBadge.rag => ('RAG AI', Icons.auto_awesome),
      AiBadge.camera => ('Camera AI', Icons.photo_camera_outlined),
      AiBadge.vision => ('Vision AI', Icons.document_scanner_outlined),
      AiBadge.range => (L10n.of(context).badgeRange, Icons.straighten),
    };
    final color = context.colors.onPrimaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: context.colors.primaryContainer, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Icon(icon, size: 13, color: color),
          Flexible(
            child: Text(label, style: context.text.labelSmall!.copyWith(color: color)),
          ),
        ],
      ),
    );
  }
}

/// A large card that opens one tool.
class FeatureTile extends StatefulWidget {
  const FeatureTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
    this.tone = 0,
    this.note,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final AiBadge? badge;

  /// Picks the colour of the picture area.
  final int tone;

  /// Such as "Unavailable now".
  final String? note;

  /// Null when it cannot be opened now.
  final VoidCallback? onTap;

  @override
  State<FeatureTile> createState() => _FeatureTileState();
}

class _FeatureTileState extends State<FeatureTile> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final dark = Color.lerp(colors.primary, Colors.black, 0.35)!;
    final (from, to) = [(colors.primary, dark), (dark, colors.primary)][widget.tone % 2];
    // Always light enough or dark enough for the picture on it.
    final onPicture = ThemeData.estimateBrightnessForColor(Color.lerp(from, to, 0.5)!) == Brightness.dark ? Colors.white : Colors.black;
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      child: AnimatedScale(
        scale: _isPressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 120),
        child: Opacity(
          opacity: widget.onTap == null ? 0.6 : 1,
          child: Material(
            color: colors.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: colors.outline),
            ),
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (isPressed) => setState(() => _isPressed = isPressed),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Ink(
                    height: 104,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.topStart,
                        end: AlignmentDirectional.bottomEnd,
                        colors: [from, to],
                      ),
                    ),
                    child: Icon(widget.icon, size: 56, color: onPicture),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        if (widget.badge case final badge?) _Badge(badge),
                        Text(widget.title, style: context.text.titleLarge),
                        Text(widget.subtitle, style: context.text.bodyMedium!.copyWith(color: context.nabd.muted)),
                        if (widget.note case final note?)
                          Text(note, style: context.text.labelMedium!.copyWith(color: context.nabd.warning)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cards of equal height side by side, as many as fit when each is at least [minWidth] wide. Large text needs wider cards.
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children, this.minWidth = 160, this.maxColumns = 4});

  final List<Widget> children;
  final double minWidth;
  final int maxColumns;

  static const _gap = 14.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final needed = MediaQuery.textScalerOf(context).scale(minWidth);
      final fitting = (box.maxWidth + _gap) ~/ (needed + _gap);
      var columns = max(1, min(fitting, min(maxColumns, children.length)));
      // Four cards look better in two rows of two than as three and one.
      if (columns == 3 && children.length == 4) columns = 2;
      return Column(
        spacing: _gap,
        children: [
          for (var row = 0; row < children.length; row += columns)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: _gap,
                children: [
                  for (var i = row; i < row + columns; i++) Expanded(child: i < children.length ? children[i] : const SizedBox.shrink()),
                ],
              ),
            ),
        ],
      );
    },
  );
}

/// The name of a group of tiles, with one line about it.
class TileSection extends StatelessWidget {
  const TileSection({super.key, required this.title, required this.lead, required this.children});

  final String title;
  final String lead;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(header: true, child: Text(title, style: context.text.headlineSmall)),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          width: 48,
          height: 4,
          margin: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: context.nabd.accent, borderRadius: BorderRadius.circular(2)),
        ),
      ),
      Text(lead, style: context.text.bodyMedium!.copyWith(color: context.nabd.muted)),
      const SizedBox(height: 16),
      ...children,
    ],
  );
}

/// A page title that shrinks on a narrow phone instead of being cut off.
class FitTitle extends StatelessWidget {
  const FitTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(fit: BoxFit.scaleDown, child: Text(text));
}

/// Page content in one column, not wider than is easy to read on a tablet.
class PageColumn extends StatelessWidget {
  const PageColumn({super.key, required this.children, this.controller, this.maxWidth = 720});

  final List<Widget> children;
  final ScrollController? controller;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: controller,
    padding: const EdgeInsets.all(16),
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: children),
      ),
    ),
  );
}
