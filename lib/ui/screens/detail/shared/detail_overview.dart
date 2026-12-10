
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:moonfin_design/moonfin_design.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../preference/preference_constants.dart';
import '../../../../preference/user_preferences.dart';
import '../../../../util/focus/dpad_keys.dart';
import '../../../../util/overview_text.dart';
import '../detail_layout_metrics.dart';
import 'detail_focus_helpers.dart';

class OverviewText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final FocusNode? focusNode;
  final VoidCallback? onArrowUp;
  final VoidCallback? onArrowDown;
  final VoidCallback? onArrowLeft;
  final VoidCallback? onCollapse;

  const OverviewText({
    super.key,
    required this.text,
    this.style,
    this.textAlign,
    this.focusNode,
    this.onArrowUp,
    this.onArrowDown,
    this.onArrowLeft,
    this.onCollapse,
  });

  @override
  Widget build(BuildContext context) {
    final prunedText = cleanOverview(text);
    return ExpandableBiography(
      text: prunedText,
      toggleFocusNode: focusNode,
      onArrowUp: onArrowUp,
      onArrowDown: onArrowDown,
      onArrowLeft: onArrowLeft,
      onCollapse: onCollapse,
      style:
          style ??
          Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: AppColorScheme.onBackground,
            shadows: detailTextShadows,
            height: 1.5,
          ),
      textAlign: textAlign,
    );
  }
}

class ExpandableBiography extends StatefulWidget {
  final String text;
  final FocusNode? toggleFocusNode;
  final FocusNode? upTarget;
  final VoidCallback? onArrowUp;
  final VoidCallback? onArrowDown;
  final VoidCallback? onArrowLeft;
  final VoidCallback? onArrowRight;
  final VoidCallback? onCollapse;
  final TextStyle? style;
  final TextAlign? textAlign;

  static DateTime? lastCollapseTime;

  const ExpandableBiography({
    required this.text,
    this.toggleFocusNode,
    this.upTarget,
    this.onArrowUp,
    this.onArrowDown,
    this.onArrowLeft,
    this.onArrowRight,
    this.onCollapse,
    this.style,
    this.textAlign,
  });

  @override
  State<ExpandableBiography> createState() => _ExpandableBiographyState();
}

class _ExpandableBiographyState extends State<ExpandableBiography> {
  bool _expanded = false;
  bool _focused = false;
  // Tracks the padding the toggle container puts around the text, so the
  // measurement runs against the width the text actually gets.
  static const double _contentHorizontalPadding = 12;
  final ScrollController _scrollbarController = ScrollController();

  @override
  void dispose() {
    _scrollbarController.dispose();
    super.dispose();
  }

  bool _handleUpWithoutToggle() {
    if (widget.onArrowUp != null) {
      widget.onArrowUp!();
      return true;
    }
    final upTarget = widget.upTarget;
    if (upTarget != null && upTarget.canRequestFocus) {
      upTarget.requestFocus();
      return true;
    }

    final navbarPosition = GetIt.instance<UserPreferences>().get(
      UserPreferences.navbarPosition,
    );
    if (navbarPosition != NavbarPosition.top) {
      return true;
    }

    if (DetailFocusHelpers.hasNavbarFocusTarget) {
      final scrollable = Scrollable.maybeOf(context);
      if (scrollable != null) {
        animateScrollToTop(scrollable.position);
      }
      return DetailFocusHelpers.focusNavbar();
    }

    return false;
  }

  bool _textOverflows(BoxConstraints constraints, TextStyle? style) {
    final maxWidth = constraints.maxWidth.isFinite
        ? (constraints.maxWidth - (_contentHorizontalPadding * 2)).clamp(
            0.0,
            double.infinity,
          )
        : constraints.maxWidth;
    if (maxWidth <= 0) {
      return false;
    }
    final limit =
        (GetIt.instance<UserPreferences>()
                .get(UserPreferences.desktopUiScale)
                .scaleFactor >=
            1.2)
        ? 2
        : 4;
    final tp = TextPainter(
      text: TextSpan(text: widget.text, style: style),
      maxLines: limit,
      textDirection: TextDirection.ltr,
      // UI scaling arrives as a text scaler, so measuring without it reads
      // short at the larger sizes and the text ends up clipped with no way to
      // expand it.
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: maxWidth);
    return tp.didExceedMaxLines;
  }

  bool _stepScrollDirect({required bool down}) {
    if (!_scrollbarController.hasClients) return false;
    final maxScroll = _scrollbarController.position.maxScrollExtent;
    final currentScroll = _scrollbarController.offset;
    if (down) {
      if (currentScroll < maxScroll) {
        _scrollbarController.animateTo(
          (currentScroll + 40.0).clamp(0.0, maxScroll),
          duration: const Duration(milliseconds: 80),
          curve: Curves.easeOut,
        );
        return true;
      }
    } else {
      if (currentScroll > 0.0) {
        _scrollbarController.animateTo(
          (currentScroll - 40.0).clamp(0.0, double.infinity),
          duration: const Duration(milliseconds: 80),
          curve: Curves.easeOut,
        );
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final style =
        widget.style ??
        Theme.of(context).textTheme.bodyLarge?.copyWith(
          color: Colors.white.withValues(alpha: 0.9),
          shadows: detailTextShadows,
          height: 1.5,
        );
    final l10n = AppLocalizations.of(context);
    final focusColor = Color(
      GetIt.instance<UserPreferences>()
          .get(UserPreferences.focusColor)
          .colorValue,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final overflows = _textOverflows(constraints, style);
        final canToggle = overflows;

        return Focus(
          focusNode: canToggle ? widget.toggleFocusNode : null,
          canRequestFocus: canToggle,
          skipTraversal: !canToggle,
          onFocusChange: (focused) {
            if (_focused != focused) {
              setState(() => _focused = focused);
            }
          },
          onKeyEvent: (_, event) {
            if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
              return KeyEventResult.ignored;
            }

            final isBackKey =
                event.logicalKey == LogicalKeyboardKey.escape ||
                event.logicalKey == LogicalKeyboardKey.goBack ||
                event.logicalKey == LogicalKeyboardKey.browserBack ||
                event.logicalKey == LogicalKeyboardKey.gameButtonB ||
                event.logicalKey == LogicalKeyboardKey.backspace;
            if (_expanded && isBackKey) {
              setState(() {
                _expanded = false;
              });
              ExpandableBiography.lastCollapseTime = DateTime.now();
              widget.onCollapse?.call();
              return KeyEventResult.handled;
            }

            if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
              if (widget.onArrowLeft != null) {
                widget.onArrowLeft!();
                return KeyEventResult.handled;
              }
              return KeyEventResult.handled;
            }

            if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
              if (widget.onArrowRight != null) {
                widget.onArrowRight!();
                return KeyEventResult.handled;
              }
              return KeyEventResult.handled;
            }

            if (event.logicalKey == LogicalKeyboardKey.arrowUp &&
                (!canToggle || !_expanded)) {
              return _handleUpWithoutToggle()
                  ? KeyEventResult.handled
                  : KeyEventResult.ignored;
            }

            if (event.logicalKey == LogicalKeyboardKey.arrowDown &&
                (!canToggle || !_expanded)) {
              if (widget.onArrowDown != null) {
                widget.onArrowDown!();
                return KeyEventResult.handled;
              }
            }

            if (_expanded && event.logicalKey == LogicalKeyboardKey.arrowDown) {
              _stepScrollDirect(down: true);
              return KeyEventResult.handled;
            }
            if (_expanded && event.logicalKey == LogicalKeyboardKey.arrowUp) {
              _stepScrollDirect(down: false);
              return KeyEventResult.handled;
            }
            if (canToggle && isActivateKey(event)) {
              setState(() => _expanded = !_expanded);
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: GestureDetector(
            onTap: canToggle
                ? () => setState(() => _expanded = !_expanded)
                : null,
            child: AnimatedSize(
              alignment: Alignment.topCenter,
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOut,
              child: Container(
                constraints: (canToggle && _expanded)
                    ? const BoxConstraints(maxHeight: 220.0)
                    : const BoxConstraints(),
                padding: canToggle ? const EdgeInsets.all(12) : EdgeInsets.zero,
                decoration: canToggle
                    ? BoxDecoration(
                        borderRadius: AppRadius.circular(12),
                        border: Border.all(
                          color: _focused
                              ? focusColor
                              : Colors.white.withValues(alpha: 0.08),
                          width: _focused ? 1.5 : 1.0,
                        ),
                        color: _focused
                            ? focusColor.withValues(alpha: 0.04)
                            : Colors.white.withValues(alpha: 0.02),
                      )
                    : const BoxDecoration(),
                child: _expanded
                    ? NotificationListener<ScrollNotification>(
                        onNotification: (notification) => true, // Stop bubbling
                        child: SingleChildScrollView(
                          controller: _scrollbarController,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.text,
                                style: style,
                                textAlign: widget.textAlign,
                              ),
                              if (canToggle) ...[
                                const SizedBox(height: 8),
                                Text(
                                  l10n.showLess,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: AppColorScheme.accent,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.text,
                            style: style,
                            maxLines:
                                (GetIt.instance<UserPreferences>()
                                        .get(UserPreferences.desktopUiScale)
                                        .scaleFactor >=
                                    1.2)
                                ? 2
                                : 4,
                            overflow: TextOverflow.ellipsis,
                            textAlign: widget.textAlign,
                          ),
                          if (canToggle) ...[
                            const SizedBox(height: 8),
                            Text(
                              l10n.readMore,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: AppColorScheme.accent,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}
