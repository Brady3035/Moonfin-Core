part of '../item_detail_screen.dart';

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
          NavigationLayout.focusNavbarNotifier.value?.call();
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
