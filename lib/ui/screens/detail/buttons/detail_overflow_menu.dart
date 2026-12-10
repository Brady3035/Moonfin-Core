part of '../item_detail_screen.dart';

extension _DetailOverflowMenu on DetailActionButtonsState {
  /// Spotlight overflow: opens the remaining actions as a popup menu. Each
  /// row invokes the original button's handler after the menu closes, so no
  /// action logic is duplicated. Focus returns to the ellipsis through the
  /// dialog's focus-restore wrapper.
  Future<void> _showOverflowMenu(
    BuildContext context,
    List<Widget> extraButtons,
  ) async {
    final l10n = AppLocalizations.of(context);
    final actions = <_DetailActionButton>[
      for (final btn in extraButtons)
        ?_actionForOverflow(context, btn),
    ];
    if (actions.isEmpty) return;
    // Rebuilt on download ticks and controller changes, so a download row
    // shows live progress like the button on the row does.
    final listenable = Listenable.merge([
      _actions,
      if (GetIt.instance.isRegistered<DownloadService>())
        GetIt.instance<DownloadService>(),
    ]);
    final selected = await showStyledPlayerDialog<VoidCallback>(
      context,
      title: l10n.spotlightMoreActions,
      builder: (dialogContext) => ListenableBuilder(
        listenable: listenable,
        builder: (listContext, _) {
          // Labels from the menu's own context: the row's may be gone by
          // now (another page opened over it). The actions still run from
          // the row, as they did before the menu went live.
          final live = <_DetailActionButton>[
            for (final btn in extraButtons)
              ?_actionForOverflow(context, btn, labelContext: listContext),
          ];
          return ListView.builder(
            shrinkWrap: true,
            itemCount: live.length,
            itemBuilder: (rowContext, index) {
              final action = live[index];
              return _SpotlightOverflowTile(
                action: action,
                autofocus: index == 0,
                onTap: () => Navigator.pop(rowContext, action.onPressed),
                onLongPress: action.onLongPress == null
                    ? null
                    : () => Navigator.pop(rowContext, action.onLongPress),
              );
            },
          );
        },
      ),
    );
    if (selected != null) {
      // Let the pop and focus restore settle first, since several actions
      // immediately open a dialog of their own.
      // The actions run from the row, so not once it has gone: the menu
      // stays up while the page under it changes.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) selected();
      });
    }
  }

  _DetailActionButton? _actionForOverflow(
    BuildContext context,
    Widget button, {
    BuildContext? labelContext,
  }) {
    if (button is _DetailActionButton) {
      return button;
    }
    if (button is _DownloadButton) {
      return _actions._downloadAction(
        context,
        button.item,
        resolveAudioStreamIndex: button.resolveAudioStreamIndex,
        labelContext: labelContext,
      );
    }
    if (button is _DeleteDownloadButton) {
      return _actions._deleteDownloadAction(
        context,
        button.item,
        labelContext: labelContext,
      );
    }
    return null;
  }
}

class _SpotlightOverflowTile extends StatefulWidget {
  final _DetailActionButton action;
  final bool autofocus;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _SpotlightOverflowTile({
    required this.action,
    this.autofocus = false,
    required this.onTap,
    this.onLongPress,
  });

  @override
  State<_SpotlightOverflowTile> createState() => _SpotlightOverflowTileState();
}

class _SpotlightOverflowTileState extends State<_SpotlightOverflowTile> {
  final _focusNode = FocusNode();
  bool _isFocused = false;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (mounted) {
        final hasFocus = _focusNode.hasFocus;
        setState(() => _isFocused = hasFocus);
        if (hasFocus) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              Scrollable.ensureVisible(
                context,
                alignment: 0.5,
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeOut,
              );
            }
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.action;
    final isTv = PlatformDetection.isTV;
    final showHighlight = _isFocused || _isHovered;

    final focusBg = AppColorScheme.buttonFocused;
    final focusedFg = readableOnFocusFill(focusBg);

    final textColor = showHighlight
        ? (isTv ? focusedFg : Colors.white)
        : Colors.white;

    final iconColor = showHighlight
        ? (isTv ? focusedFg : AppColorScheme.accent)
        : (action.isActive
            ? (action.activeColor ?? AppColorScheme.accent)
            : Colors.white.withValues(alpha: 0.85));

    // The plain icon first. The builders draw for the button row, where the
    // rating one pairs a thumb up and down and the star one part fills, and
    // both come out a smudge at 22. The label carries the rating anyway.
    final Widget? leadingWidget;
    if (action.icon != null) {
      leadingWidget = AdaptiveIcon(action.icon!, color: iconColor, size: 22);
    } else if (action.iconBuilder != null) {
      leadingWidget = action.iconBuilder!(22, iconColor);
    } else {
      leadingWidget = null;
    }

    final focusColor = Color(
      GetIt.instance<UserPreferences>()
          .get(UserPreferences.focusColor)
          .colorValue,
    );

    return Focus(
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      onKeyEvent: (_, event) {
        if (!event.logicalKey.isSelectKey) return KeyEventResult.ignored;
        if (event is KeyDownEvent) {
          widget.onTap();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                color: showHighlight
                    ? (isTv
                        ? focusBg
                        : AppColorScheme.accent.withValues(alpha: 0.16))
                    : Colors.transparent,
                borderRadius: AppRadius.circular(10),
                border: Border.all(
                  color: showHighlight
                      ? (isTv
                          ? focusColor
                          : AppColorScheme.accent.withValues(alpha: 0.6))
                      : Colors.white.withValues(alpha: 0.15),
                  width: showHighlight ? 1.5 : 1.0,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  if (leadingWidget != null) ...[
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Center(child: leadingWidget),
                    ),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Text(
                      action.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textColor,
                        fontWeight: action.isActive ? FontWeight.w600 : FontWeight.w500,
                        fontSize: 15,
                      ),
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
