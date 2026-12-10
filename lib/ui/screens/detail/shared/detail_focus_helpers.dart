part of '../item_detail_screen.dart';

/// Shared focus and navbar helpers for all detail styles.
abstract final class DetailFocusHelpers {
  /// Whether a navigation bar focus callback is currently registered.
  static bool get hasNavbarFocusTarget =>
      NavigationLayout.focusNavbarNotifier.value != null;

  /// Moves D-pad focus to the app's navigation bar.
  ///
  /// When [scrollController] is provided and attached, scrolls back to the top
  /// first (animated when [animate] is true, immediate jump otherwise).
  static bool focusNavbar({
    ScrollController? scrollController,
    bool animate = false,
  }) {
    if (scrollController != null && scrollController.hasClients) {
      if (animate) {
        _animateScrollToTop(scrollController.position);
      } else {
        scrollController.jumpTo(0);
      }
    }
    return NavigationLayout.focusNavbar();
  }
}

/// Remembers the card a horizontal row was last left from, keyed by the row's
/// entry [FocusNode], so re-entering the row lands on the same card while it
/// is still mounted.
class DetailRowFocusMemory {
  final Map<FocusNode, FocusNode> _remembered = {};

  /// Records the currently focused node as the return target for [rowNode].
  void remember(FocusNode rowNode) {
    final card = FocusManager.instance.primaryFocus;
    if (card != null) _remembered[rowNode] = card;
  }

  /// Returns the remembered card for [rowNode] while its context is still
  /// mounted, otherwise drops the stale entry and falls back to [rowNode].
  FocusNode resolve(FocusNode rowNode) {
    final card = _remembered[rowNode];
    if (card == null) return rowNode;
    if (card.context?.mounted == true) return card;
    _remembered.remove(rowNode);
    return rowNode;
  }

  /// Clears all remembered row targets.
  void clear() => _remembered.clear();
}

/// Deduplicates scroll-offset navbar hide/reveal notifications for detail
/// styles that hide the top/left navbar once the user scrolls past [threshold].
class DetailNavbarScrollSync {
  DetailNavbarScrollSync({
    required this.threshold,
    this.hideWhenAtOrAbove = true,
    this.allowOnTv = true,
  });

  final double threshold;
  final bool hideWhenAtOrAbove;
  final bool allowOnTv;
  bool _shown = true;

  bool get isShown => _shown;

  /// Updates the navbar visibility for [offset] and invokes [onToggleNavbar]
  /// only when the visibility state changes.
  void update(double offset, ValueChanged<bool>? onToggleNavbar) {
    if (!allowOnTv && PlatformDetection.isTV) return;
    final shown = hideWhenAtOrAbove ? offset < threshold : offset <= threshold;
    if (shown == _shown) return;
    _shown = shown;
    onToggleNavbar?.call(shown);
  }

  /// Resets the tracked state back to shown.
  void reset() => _shown = true;
}

/// Smoothly scrolls a position back to the top. Ignore if already there.
void _animateScrollToTop(ScrollPosition position) {
  if (position.pixels <= position.minScrollExtent) return;
  unawaited(
    position.animateTo(
      position.minScrollExtent,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    ),
  );
}

class _NavbarFocusPoint extends StatelessWidget {
  final FocusNode focusNode;

  const _NavbarFocusPoint({required this.focusNode});

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: focusNode,
      onFocusChange: (focused) {
        if (!focused) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final scrollable = Scrollable.maybeOf(context);
          if (scrollable == null) return;
          final position = scrollable.position;
          if (position.pixels <= position.minScrollExtent) return;
          position.animateTo(
            position.minScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        });
      },
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
          return KeyEventResult.ignored;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
          DetailFocusHelpers.focusNavbar();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: const SizedBox(height: 1, width: double.infinity),
    );
  }
}

/// An invisible edge strip that brings the hidden navbar back when the
/// pointer reaches it. Mouse only, so it stays out of the way on touch.
class _NavbarRevealZone extends StatelessWidget {
  const _NavbarRevealZone({required this.onReveal});

  final VoidCallback onReveal;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      opaque: false,
      onEnter: (_) => onReveal(),
      onHover: (_) => onReveal(),
    );
  }
}
