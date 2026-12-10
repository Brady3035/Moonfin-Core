part of '../item_detail_screen.dart';

class DetailNextUpCard extends StatefulWidget {
  final AggregatedItem episode;
  final ImageApi imageApi;
  final FocusNode? focusNode;
  final KeyEventResult Function(KeyEvent event)? onKeyEvent;

  /// The season this card is listed under — see
  /// [DetailEpisodeCard.contextSeasonId].
  final String? contextSeasonId;

  /// See [DetailEpisodeCard.replacePage].
  final bool replacePage;

  const DetailNextUpCard({
    required this.episode,
    required this.imageApi,
    this.focusNode,
    this.onKeyEvent,
    this.contextSeasonId,
    this.replacePage = false,
  });

  @override
  State<DetailNextUpCard> createState() => DetailNextUpCardState();
}

class DetailNextUpCardState extends State<DetailNextUpCard>
    with FocusStateMixin {
  void _open() {
    _openEpisodeDetails(
      context,
      widget.episode,
      contextSeasonId: widget.contextSeasonId,
      replacePage: widget.replacePage,
    );
  }

  @override
  Widget build(BuildContext context) {
    final episode = widget.episode;
    final desktopScale = _desktopUiScale();
    final s = episode.parentIndexNumber;
    final e = episode.indexNumber;
    final label = s != null && e != null ? 'S$s:E$e' : null;
    final subtitle = [?label, episode.name].join(' - ');

    final isMobile = _isCompact(context);
    final prefs = GetIt.instance<UserPreferences>();
    final focusColor = Color(prefs.get(UserPreferences.focusColor).colorValue);
    final cardExpansion = prefs.get(UserPreferences.cardFocusExpansion);
    final maxH = isMobile ? 240 : (240 * desktopScale).round();
    final seriesThumbUrl = prefs.get(UserPreferences.detailUseSeriesThumbnails)
        ? resolveSeriesLandscapeThumbnailUrl(
            episode,
            widget.imageApi,
            maxWidth: landscapeWidthFor(maxH),
          )
        : null;

    final epThumbTag = episode.primaryImageTag;
    final epImageUrl =
        seriesThumbUrl ??
        (epThumbTag != null
            ? widget.imageApi.getPrimaryImageUrl(
                episode.id,
                maxHeight: maxH,
                tag: epThumbTag,
              )
            : null);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setHovered(true),
      onExit: (_) => setHovered(false),
      child: Focus(
        focusNode: widget.focusNode,
        onFocusChange: (focused) => setFocused(focused),
        onKeyEvent: (_, event) {
          final customResult = widget.onKeyEvent?.call(event);
          if (customResult != null && customResult != KeyEventResult.ignored) {
            return customResult;
          }
          if (isActivateKey(event)) {
            _open();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: GestureDetector(
          onTap: _open,
          child: AnimatedScale(
            scale: cardExpansion && showFocusBorder ? 1.02 : 1.0,
            duration: const Duration(milliseconds: 120),
            child: Container(
              height: isMobile ? 100.0 : 120.0 * desktopScale,
              decoration: BoxDecoration(
                color: AppColorScheme.outlinePanels
                    ? Colors.transparent
                    : Colors.white.withValues(alpha: 0.08),
                borderRadius: AppRadius.circular(8),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.passthrough,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: isMobile ? 178.0 : 213.0 * desktopScale,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (epImageUrl != null)
                              OfflineAwareImage(
                                imageUrl: epImageUrl,
                                fit: BoxFit.cover,
                                errorWidget: (_, _, _) =>
                                    const SizedBox.shrink(),
                              ),
                            if ((episode.playedPercentage ?? 0) > 0)
                              _EpisodeProgressBar(
                                percentage: episode.playedPercentage!,
                              ),
                            Positioned(
                              top: 6,
                              left: 6,
                              child: PosterBadges(itemId: episode.id, scale: 0.8),
                            ),
                            Positioned.fill(
                              child: PosterBadgeCorners(
                                itemId: episode.id,
                                scale: 0.8,
                                bottom: (episode.playedPercentage ?? 0) > 0 ? 12 : 6,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: isMobile ? 16 : 16 * desktopScale),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              subtitle,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(
                                    color: AppColorScheme.accentTitles
                                        ? AppColorScheme.accent
                                        : AppColorScheme.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            // The next episode is the one someone is about to start, so
                            // whether it is filler belongs here as much as in the list.
                            AnimeMarkerBadge(
                              seriesId: episode.seriesId,
                              episodeId: episode.id,
                              padding: const EdgeInsets.only(top: 4),
                            ),
                            if (_showsEpisodeOverview(episode, prefs)) ...[
                              const SizedBox(height: 4),
                              Text(
                                episode.overview!,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: AppColorScheme.accentTitles
                                          ? AppColorScheme.accentSecondary
                                          : AppColorScheme.onSurface.withValues(
                                              alpha: 0.7,
                                            ),
                                    ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                      SizedBox(width: isMobile ? 16 : 16 * desktopScale),
                      AdaptiveIcon(
                        Icons.play_circle_outline,
                        color: Colors.white54,
                        size: isMobile ? 40 : 40 * desktopScale,
                      ),
                      SizedBox(width: isMobile ? 16 : 16 * desktopScale),
                    ],
                  ),
                  if (showFocusBorder)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: AppRadius.circular(8),
                            border: Border.fromBorderSide(
                              ThemeRegistry.active.borders.focusBorder.copyWith(
                                color: focusColor,
                                width: 1.5,
                              ),
                            ),
                          ),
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
