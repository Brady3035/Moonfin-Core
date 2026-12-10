part of '../item_detail_screen.dart';

class DetailCastRow extends StatelessWidget {
  final List<Map<String, dynamic>> people;
  final ImageApi imageApi;
  final String? serverId;
  final ScrollController? scrollController;
  final FocusNode? firstItemFocusNode;
  final KeyEventResult Function(int index, KeyEvent event)? onItemKeyEvent;
  final VoidCallback? onNavigateUp;

  const DetailCastRow({
    required this.people,
    required this.imageApi,
    this.serverId,
    this.scrollController,
    this.firstItemFocusNode,
    this.onItemKeyEvent,
    this.onNavigateUp,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = _isCompact(context);
    final desktopScale = _desktopUiScale();
    final cardWidth = isMobile ? 80.0 : 100.0 * desktopScale;
    final avatarRadius = isMobile ? 35.0 : 45.0 * desktopScale;

    return SizedBox(
      height: isMobile ? 172 : 196 * desktopScale,
      child: ListView.separated(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        // The ring around each avatar adds the other 3.5.
        padding: const EdgeInsets.fromLTRB(
          4,
          _kDetailRowTopInset - 3.5,
          4,
          12,
        ),
        itemCount: people.length,
        separatorBuilder: (_, _) =>
            SizedBox(width: isMobile ? 12 : 16 * desktopScale),
        itemBuilder: (context, index) {
          final person = people[index];
          final name = person['Name'] as String? ?? '';
          final role = person['Role'] as String?;
          final personId = person['Id']?.toString();
          final tag = person['PrimaryImageTag'] as String?;

          final profilePath = person['ProfilePath'] as String?;
          String? imageUrl;
          if (personId != null && tag != null) {
            imageUrl = imageApi.getPrimaryImageUrl(
              personId,
              maxHeight: isMobile ? 140 : (200 * desktopScale).round(),
              tag: tag,
            );
          } else if (profilePath != null && profilePath.isNotEmpty) {
            imageUrl = '$seerrProfileBase$profilePath';
          }

          return _CastPersonCard(
            cardWidth: cardWidth,
            avatarRadius: avatarRadius,
            name: name,
            role: role,
            imageUrl: imageUrl,
            isMobile: isMobile,
            focusNode: index == 0 ? firstItemFocusNode : null,
            onNavigateUp: onNavigateUp,
            onKeyEvent: onItemKeyEvent == null
                ? null
                : (event) => onItemKeyEvent!(index, event),
            onTap: personId == null
                ? null
                : () => context.push(
                    // A person who only exists in Seerr has a TMDB id, which
                    // the library wouldn't know what to do with.
                    serverId == 'seerr'
                        ? Destinations.seerrPerson(personId)
                        : Destinations.item(personId, serverId: serverId),
                  ),
          );
        },
      ),
    );
  }
}

class _CastPersonCard extends StatefulWidget {
  final double cardWidth;
  final double avatarRadius;
  final String name;
  final String? role;
  final String? imageUrl;
  final bool isMobile;
  final FocusNode? focusNode;
  final KeyEventResult Function(KeyEvent event)? onKeyEvent;
  final VoidCallback? onTap;
  final VoidCallback? onNavigateUp;

  const _CastPersonCard({
    required this.cardWidth,
    required this.avatarRadius,
    required this.name,
    required this.role,
    required this.imageUrl,
    required this.isMobile,
    this.focusNode,
    this.onKeyEvent,
    this.onTap,
    this.onNavigateUp,
  });

  @override
  State<_CastPersonCard> createState() => _CastPersonCardState();
}

class _CastPersonCardState extends State<_CastPersonCard> with FocusStateMixin {
  @override
  Widget build(BuildContext context) {
    final cardExpansion = GetIt.instance<UserPreferences>().get(
      UserPreferences.cardFocusExpansion,
    );
    final focusColor = Color(
      GetIt.instance<UserPreferences>()
          .get(UserPreferences.focusColor)
          .colorValue,
    );

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      onEnter: (_) => setHovered(true),
      onExit: (_) => setHovered(false),
      child: Focus(
        focusNode: widget.focusNode,
        onFocusChange: (focused) => setFocused(focused),
        onKeyEvent: (_, event) {
          final isNavigationEvent =
              event is KeyDownEvent || event is KeyRepeatEvent;
          if (isNavigationEvent &&
              event.logicalKey == LogicalKeyboardKey.arrowUp &&
              widget.onNavigateUp != null) {
            widget.onNavigateUp!();
            return KeyEventResult.handled;
          }
          final customResult = widget.onKeyEvent?.call(event);
          if (customResult != null && customResult != KeyEventResult.ignored) {
            return customResult;
          }
          if (widget.onTap != null && isActivateKey(event)) {
            widget.onTap!();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: cardExpansion && showFocusBorder ? 1.05 : 1.0,
            duration: const Duration(milliseconds: 120),
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: widget.cardWidth,
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.fromBorderSide(
                        ThemeRegistry.active.borders.focusBorder.copyWith(
                          color: showFocusBorder
                              ? focusColor
                              : Colors.transparent,
                          width: 1.5,
                        ),
                      ),
                    ),
                    child: CircleAvatar(
                      radius: widget.avatarRadius,
                      backgroundColor: Colors.white.withValues(alpha: 0.1),
                      backgroundImage: widget.imageUrl != null
                          ? offlineAwareImageProvider(widget.imageUrl!)
                          : null,
                      child: widget.imageUrl == null
                          ? AdaptiveIcon(
                              Icons.person,
                              color: Colors.white54,
                              size: widget.isMobile ? 24 : 32,
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.name,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColorScheme.accentTitles
                          ? AppColorScheme.accent
                          : AppColorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                      fontSize: widget.isMobile ? 11 : null,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (widget.role != null)
                    Text(
                      widget.role!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColorScheme.accentTitles
                            ? AppColorScheme.accentSecondary
                            : AppColorScheme.onSurface.withValues(alpha: 0.6),
                        fontSize: widget.isMobile ? 10 : 11,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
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
