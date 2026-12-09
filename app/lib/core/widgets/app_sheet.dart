import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../localization/localizations.dart';

/// Every sheet's greatest height, as a share of the screen's, so they all
/// end at the same line whatever they hold (N.200): a longer one scrolls,
/// and a list to search ([AppSheet.fill]) is always this tall.
const appSheetMaxHeight = 0.85;

/// Every sheet's greatest width, centred on a wide screen (N.200).
const appSheetMaxWidth = 640.0;

/// Opens [builder]'s [AppSheet] from the bottom of the screen, over the
/// navigation bar, and returns what it pops, like `showDialog` did (N.199).
/// Swiping it down, tapping outside or its close button returns null.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool dismissible = true,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  isDismissible: dismissible,
  enableDrag: dismissible,
  showDragHandle: true,
  useSafeArea: true,
  useRootNavigator: true,
  constraints: const BoxConstraints(maxWidth: appSheetMaxWidth),
  builder: (context) => _Capped(child: builder(context)),
);

/// Holds a sheet to [appSheetMaxHeight] of the space above the keyboard
/// (the whole screen when it is closed), drag handle included, so the part
/// one sees keeps the same proportion while one types.
class const _Capped({required final Widget child}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).height;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final height =
        (screen - keyboard) * appSheetMaxHeight +
        keyboard -
        kMinInteractiveDimension;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: height),
      child: child,
    );
  }
}

/// The app's bottom sheet in place of a dialog (N.199): the title on the
/// left with a close button, the content scrolling under it, and the
/// actions pinned at the bottom, full width and within the thumb's reach,
/// above the keyboard while one types and above the home bar otherwise. With one or two actions they share
/// a row, the last (the main one) on the right; more go one under another,
/// the main one first.
class const AppSheet({
  final Widget? title,
  final Widget? content,
  final List<Widget> actions = const [],

  /// True when [content] scrolls itself (a list to search): the sheet then
  /// takes the whole common height ([appSheetMaxHeight]) and [content] what
  /// is left of it.
  final bool fill = false,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // The modal sheet keeps the bottom safe area for its content: the last
    // line or the actions stay above the iPhone's home bar (N.226).
    final homeBar = MediaQuery.paddingOf(context).bottom;
    final body = content;
    return Padding(
      padding: EdgeInsets.only(bottom: math.max(keyboard, homeBar)),
      child: Column(
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(title: title),
          if (body != null)
            fill
                ? Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                      child: _AtLeast(child: body),
                    ),
                  )
                : Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                      child: DefaultTextStyle.merge(
                        style: theme.textTheme.bodyLarge,
                        child: body,
                      ),
                    ),
                  ),
          if (actions.isNotEmpty) _Actions(actions: actions),
        ],
      ),
    );
  }
}

class const _Header({required final Widget? title}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading = title;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(24, 0, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: heading == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Semantics(
                      header: true,
                      child: DefaultTextStyle.merge(
                        style: theme.textTheme.headlineSmall,
                        child: heading,
                      ),
                    ),
                  ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: context.strings.close,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}

class const _Actions({required final List<Widget> actions})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final row = actions.length <= 2;
    // A text button ("Cancelar") gets an outline here, so it reads as a
    // button beside the filled one at full width.
    final outlined = theme.copyWith(
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(side: BorderSide(color: scheme.outline))
            .merge(theme.textButtonTheme.style),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Theme(
          data: outlined,
          child: row
              ? Row(
                  children: [
                    for (final (i, action) in actions.indexed) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(child: _Sized(action)),
                    ],
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, action) in actions.reversed.indexed) ...[
                      if (i > 0) const SizedBox(height: 8),
                      _Sized(action),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// A list to search ([AppSheet.fill]) at least [_minFill] high: on a small
/// screen with large text and the keyboard open it scrolls as a whole
/// rather than overflowing.
const _minFill = 240.0;

class const _AtLeast({required final Widget child}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => constraints.maxHeight >= _minFill
        ? child
        : SingleChildScrollView(
            child: SizedBox(height: _minFill, child: child),
          ),
  );
}

/// A sheet's button at least 48 high, a comfortable thumb target.
class const _Sized(final Widget child) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: child,
  );
}
