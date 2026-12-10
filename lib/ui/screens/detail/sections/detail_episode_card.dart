part of '../item_detail_screen.dart';

class DetailEpisodeCard extends StatefulWidget {
  final AggregatedItem episode;
  final ImageApi imageApi;
  final VoidCallback? onChanged;
  final FocusNode? focusNode;
  final FocusOnKeyEventCallback? onKeyEvent;

  /// The season this card is listed under, forwarded so an inlined special
  /// opens in the season the viewer is browsing instead of Specials.
  final String? contextSeasonId;

  final bool isActive;

  /// Set on an episode's own page, so the episode picked takes that page's place.
  final bool replacePage;

  /// The episode whose page this is, which plays rather than opens.
  final bool isOnScreen;

  const DetailEpisodeCard({
    required this.episode,
    required this.imageApi,
    this.onChanged,
    this.focusNode,
    this.onKeyEvent,
    this.contextSeasonId,
    this.isActive = false,
    this.replacePage = false,
    this.isOnScreen = false,
  });

  @override
  State<DetailEpisodeCard> createState() => DetailEpisodeCardState();
}

class DetailEpisodeCardState extends State<DetailEpisodeCard>
    with FocusStateMixin {
  final _selectKeyHandler = LongPressSelectKeyHandler();

  @override
  void dispose() {
    _selectKeyHandler.dispose();
    super.dispose();
  }

  void _handleLongPress() {
    showContextMenu(context, widget.episode, onChanged: widget.onChanged);
  }

  void _open() {
    if (widget.isOnScreen) {
      playItemOnScreen(context);
      return;
    }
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
    final epNum = episode.indexNumber;
    final runtime = episode.runtime;
    final runtimeText = runtime != null
        ? (runtime.inHours > 0
              ? '${runtime.inHours}h ${runtime.inMinutes.remainder(60)}m'
              : '${runtime.inMinutes}m')
        : null;

    final prefs = GetIt.instance<UserPreferences>();
    final focusColor = Color(prefs.get(UserPreferences.focusColor).colorValue);
    final cardExpansion = prefs.get(UserPreferences.cardFocusExpansion);
    final isMobile = _isCompact(context);
    final maxH = isMobile ? 220 : (220 * desktopScale).round();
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
        onKeyEvent: (node, event) {
          if (widget.onKeyEvent != null) {
            final res = widget.onKeyEvent!(node, event);
            if (res != KeyEventResult.ignored) return res;
          }
          final handlerResult = _selectKeyHandler.handleKeyEvent(
            event,
            onTap: _open,
            onLongPress: _handleLongPress,
          );
          if (handlerResult != KeyEventResult.ignored) {
            return handlerResult;
          }
          return KeyEventResult.ignored;
        },
        child: GestureDetector(
          onTap: _open,
          onLongPress: _handleLongPress,
          onSecondaryTap: _handleLongPress,
          child: AnimatedScale(
            scale: cardExpansion && showFocusBorder ? 1.02 : 1.0,
            duration: const Duration(milliseconds: 120),
            child: Container(
              height: isMobile ? 90.0 : 110.0 * desktopScale,
              decoration: BoxDecoration(
                color: AppColorScheme.outlinePanels
                    ? Colors.transparent
                    : Colors.white.withValues(alpha: 0.06),
                borderRadius: AppRadius.circular(8),
              ),
              clipBehavior: Clip.none,
              child: Stack(
                clipBehavior: Clip.none,
                fit: StackFit.passthrough,
                children: [
                  ClipRRect(
                    borderRadius: AppRadius.circular(8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: isMobile ? 160.0 : 196.0 * desktopScale,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (epImageUrl != null)
                                OfflineAwareImage(
                                  imageUrl: epImageUrl,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) => Container(
                                    color: Colors.white.withValues(alpha: 0.05),
                                    child: const AdaptiveIcon(
                                      Icons.movie,
                                      color: Colors.white24,
                                      size: 32,
                                    ),
                                  ),
                                ),
                              if ((episode.playedPercentage ?? 0) > 0)
                                _EpisodeProgressBar(
                                  percentage: episode.playedPercentage!,
                                ),
                              // Top left, opposite the played tick and above the progress
                              // bar. The anime pill draws only when the server picked this
                              // placement, and pads itself only when it does.
                              Positioned(
                                top: 6,
                                left: 6,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    AnimeMarkerBadge(
                                      seriesId: episode.seriesId,
                                      episodeId: episode.id,
                                      scale: 0.8,
                                      slot: AnimeMarkerPlacement.thumbnail,
                                      filled: true,
                                      padding: const EdgeInsets.only(bottom: 4),
                                    ),
                                    PosterBadges(itemId: episode.id, scale: 0.8),
                                  ],
                                ),
                              ),
                              Positioned.fill(
                                child: PosterBadgeCorners(
                                  itemId: episode.id,
                                  scale: 0.8,
                                  top: episode.isPlayed ? 30 : 6,
                                  bottom: (episode.playedPercentage ?? 0) > 0
                                      ? 12
                                      : 6,
                                ),
                              ),
                              if (episode.isPlayed)
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: AppColorScheme.accent,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Padding(
                                      padding: EdgeInsets.all(3),
                                      child: AdaptiveIcon(
                                        Icons.check,
                                        color: Colors.white,
                                        size: 14,
                                      ),
                                    ),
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
                                episodeCardTitle(context, episode.name, epNum),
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
                              if (runtimeText != null) ...[
                                const SizedBox(height: 2),
                                // A phone's card is a fixed height with no room for the
                                // Incomplete badge on a line of its own.
                                Row(
                                  children: [
                                    Flexible(
                                      // The runtime and the pills share a line, and the pills
                                      // wrap underneath it when the row runs out of room.
                                      child: AnimeMarkerBadge(
                                        seriesId: episode.seriesId,
                                        episodeId: episode.id,
                                        scale: desktopScale,
                                        slot: AnimeMarkerPlacement.beside,
                                        leading: Text(
                                          runtimeText,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: AppColorScheme.onSurface
                                                    .withValues(alpha: 0.8),
                                              ),
                                          maxLines: 1,
                                        ),
                                      ),
                                    ),
                                    IncompleteRecordingBadge(
                                      itemId: episode.id,
                                      height: 18,
                                      padding: const EdgeInsets.only(left: 6),
                                    ),
                                  ],
                                ),
                              ] else
                                IncompleteRecordingBadge(
                                  itemId: episode.id,
                                  height: 18,
                                  padding: const EdgeInsets.only(top: 4),
                                ),
                              AnimeMarkerBadge(
                                seriesId: episode.seriesId,
                                episodeId: episode.id,
                                scale: desktopScale,
                                slot: AnimeMarkerPlacement.below,
                                padding: const EdgeInsets.only(top: 4),
                              ),
                              if (showsEpisodeOverview(episode, prefs)) ...[
                                const SizedBox(height: 4),
                                Text(
                                  episode.overview!,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: AppColorScheme.accentTitles
                                            ? AppColorScheme.accentSecondary
                                            : AppColorScheme.onSurface
                                                  .withValues(alpha: 0.7),
                                      ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                        SizedBox(width: isMobile ? 12 : 12 * desktopScale),
                      ],
                    ),
                  ),
                  if (showFocusBorder || widget.isActive)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: AppRadius.circular(8),
                            border: showFocusBorder
                                ? Border.fromBorderSide(
                                    ThemeRegistry.active.borders.focusBorder
                                        .copyWith(
                                          color: focusColor,
                                          width: 1.5,
                                        ),
                                  )
                                : Border.fromBorderSide(
                                    ThemeRegistry.active.borders.focusBorder
                                        .copyWith(
                                          color: AppColorScheme.edgeGlow
                                              ? AppColorScheme.accentSecondary
                                              : AppColorScheme.accent
                                                    .withValues(alpha: 0.7),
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

class _EpisodeProgressBar extends StatelessWidget {
  final double percentage;

  const _EpisodeProgressBar({required this.percentage});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: LinearProgressIndicator(
        value: percentage / 100.0,
        minHeight: 3,
        backgroundColor: Colors.black38,
        valueColor: AlwaysStoppedAnimation<Color>(AppColorScheme.accent),
      ),
    );
  }
}
