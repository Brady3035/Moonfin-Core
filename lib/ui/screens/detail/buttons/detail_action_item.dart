import 'package:flutter/material.dart';

import '../detail_buttons.dart';
import 'detail_button_faces.dart';
import 'detail_button_style.dart';

/// Stable identity for an action in [DetailActionBar], used to keep focus
/// nodes and widget elements attached to the same action when earlier buttons
/// appear or disappear.
sealed class DetailActionId {
  const DetailActionId();
}

final class DetailPrimaryActionId extends DetailActionId {
  const DetailPrimaryActionId();

  @override
  bool operator ==(Object other) => other is DetailPrimaryActionId;

  @override
  int get hashCode => (DetailPrimaryActionId).hashCode;

  @override
  String toString() => 'primary';
}

final class DetailExtrasActionId extends DetailActionId {
  const DetailExtrasActionId();

  @override
  bool operator ==(Object other) => other is DetailExtrasActionId;

  @override
  int get hashCode => (DetailExtrasActionId).hashCode;

  @override
  String toString() => 'extras';
}

final class DetailCollectionsActionId extends DetailActionId {
  const DetailCollectionsActionId();

  @override
  bool operator ==(Object other) => other is DetailCollectionsActionId;

  @override
  int get hashCode => (DetailCollectionsActionId).hashCode;

  @override
  String toString() => 'collections';
}

final class DetailButtonActionId extends DetailActionId {
  final DetailButton button;

  const DetailButtonActionId(this.button);

  @override
  bool operator ==(Object other) =>
      other is DetailButtonActionId && button == other.button;

  @override
  int get hashCode => Object.hash(DetailButtonActionId, button);

  @override
  String toString() => button.toString();
}

final class DetailCancelActionId extends DetailActionId {
  final DetailButton button;

  const DetailCancelActionId(this.button);

  @override
  bool operator ==(Object other) =>
      other is DetailCancelActionId && button == other.button;

  @override
  int get hashCode => Object.hash(DetailCancelActionId, button);

  @override
  String toString() => 'cancel:$button';
}

/// Builds a live stateful action widget (e.g. download progress or
/// delete-download) with the bar's style and focus callbacks wired in.
typedef DetailActionWidgetBuilder = Widget Function(
  BuildContext context, {
  required DetailButtonStyle style,
  FocusNode? focusNode,
  VoidCallback? onFocused,
  VoidCallback? onArrowUp,
  VoidCallback? onArrowDown,
  VoidCallback? onArrowLeft,
  VoidCallback? onArrowRight,
  bool suppressAutoScrollToTop,
});

/// Resolves a live action's current snapshot (label, icon, handler) for
/// overflow popup menus and Nouveau's action bar.
typedef DetailActionOverflowResolver = DetailActionItem? Function(
  BuildContext context, {
  BuildContext? labelContext,
});

/// Pure presentation model for one action in [DetailActionBar],
/// `_DetailOverflowMenu`, and [NouveauActionButtons].
class DetailActionItem {
  final DetailActionId id;
  final String label;
  final IconData? icon;
  final Widget Function(double size, Color color)? iconBuilder;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final bool isPrimary;
  final bool isActive;
  final Color? activeColor;
  final Color? neonAccentColor;
  final bool autofocus;
  final FocusNode? focusNode;
  final DetailActionWidgetBuilder? customBuilder;
  final DetailActionOverflowResolver? overflowResolver;

  const DetailActionItem({
    required this.id,
    required this.label,
    this.icon,
    this.iconBuilder,
    required VoidCallback this.onPressed,
    this.onLongPress,
    this.isPrimary = false,
    this.isActive = false,
    this.activeColor,
    this.neonAccentColor,
    this.autofocus = false,
    this.focusNode,
  }) : customBuilder = null,
       overflowResolver = null;

  /// Creates a live stateful action (e.g. download progress or delete-download)
  /// whose row widget is built by [customBuilder] and whose popup/Nouveau
  /// snapshot is supplied by [overflowResolver].
  const DetailActionItem.custom({
    required this.id,
    required DetailActionWidgetBuilder this.customBuilder,
    required DetailActionOverflowResolver this.overflowResolver,
  }) : label = '',
       icon = null,
       iconBuilder = null,
       onPressed = null,
       onLongPress = null,
       isPrimary = false,
       isActive = false,
       activeColor = null,
       neonAccentColor = null,
       autofocus = false,
       focusNode = null;

  /// True for live stateful widgets (download / delete-download) that manage
  /// their own listening and bypass neon accent recoloring.
  bool get isCustomWidget => customBuilder != null;

  /// Resolves this item for popup overflow menus or Nouveau. Standard items
  /// return themselves; live custom items query [overflowResolver].
  DetailActionItem? resolveForOverflow(
    BuildContext context, {
    BuildContext? labelContext,
  }) {
    final resolver = overflowResolver;
    if (resolver != null) {
      return resolver(context, labelContext: labelContext);
    }
    return isCustomWidget ? null : this;
  }

  /// Builds the widget for this action on a [DetailActionBar] row.
  Widget buildWidget(
    BuildContext context, {
    required DetailButtonStyle style,
    FocusNode? focusNode,
    VoidCallback? onFocused,
    VoidCallback? onArrowUp,
    VoidCallback? onArrowDown,
    VoidCallback? onArrowLeft,
    VoidCallback? onArrowRight,
    bool? autofocus,
    bool suppressAutoScrollToTop = false,
  }) {
    final builder = customBuilder;
    if (builder != null) {
      return builder(
        context,
        style: style,
        focusNode: focusNode ?? this.focusNode,
        onFocused: onFocused,
        onArrowUp: onArrowUp,
        onArrowDown: onArrowDown,
        onArrowLeft: onArrowLeft,
        onArrowRight: onArrowRight,
        suppressAutoScrollToTop: suppressAutoScrollToTop,
      );
    }
    return DetailActionButton(
      style: style,
      label: label,
      icon: icon,
      iconBuilder: iconBuilder,
      onPressed: onPressed ?? () {},
      onLongPress: onLongPress,
      onFocused: onFocused,
      onArrowUp: onArrowUp,
      onArrowDown: onArrowDown,
      onArrowLeft: onArrowLeft,
      onArrowRight: onArrowRight,
      isActive: isActive,
      activeColor: activeColor,
      focusNode: focusNode ?? this.focusNode,
      autofocus: autofocus ?? this.autofocus,
      neonAccentColor: neonAccentColor,
      suppressAutoScrollToTop: suppressAutoScrollToTop,
      isPrimary: isPrimary,
    );
  }

  DetailActionItem copyWith({
    Color? neonAccentColor,
    bool? autofocus,
    FocusNode? focusNode,
  }) {
    if (customBuilder != null) {
      return DetailActionItem.custom(
        id: id,
        customBuilder: customBuilder!,
        overflowResolver: overflowResolver!,
      );
    }
    return DetailActionItem(
      id: id,
      label: label,
      icon: icon,
      iconBuilder: iconBuilder,
      onPressed: onPressed!,
      onLongPress: onLongPress,
      isPrimary: isPrimary,
      isActive: isActive,
      activeColor: activeColor,
      neonAccentColor: neonAccentColor ?? this.neonAccentColor,
      autofocus: autofocus ?? this.autofocus,
      focusNode: focusNode ?? this.focusNode,
    );
  }
}

/// Resolved actions for a detail screen, split into the primary slot,
/// optional section shortcuts, and user-ordered secondary actions.
class DetailActionList {
  final DetailActionItem? primary;
  final DetailActionItem? extras;
  final DetailActionItem? collections;
  final List<DetailActionItem> orderedSecondary;

  const DetailActionList({
    required this.primary,
    required this.extras,
    required this.collections,
    required this.orderedSecondary,
  });

  /// All items in row order: primary, extras, collections, then ordered
  /// secondaries.
  List<DetailActionItem> get allItems => [
    ?primary,
    ?extras,
    ?collections,
    ...orderedSecondary,
  ];
}
