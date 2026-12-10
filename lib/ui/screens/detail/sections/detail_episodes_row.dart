part of '../item_detail_screen.dart';

class _EpisodesRow extends StatelessWidget {
  final List<AggregatedItem> episodes;
  final String currentEpisodeId;
  final ImageApi imageApi;
  final ScrollController? scrollController;
  final FocusNode? firstItemFocusNode;

  /// The card that takes [firstItemFocusNode], so the row is entered there.
  final int focusIndex;
  final KeyEventResult Function(int index, KeyEvent event)? onItemKeyEvent;
  final VoidCallback? onChanged;

  /// The season these episodes are listed under — see
  /// [DetailEpisodeCard.contextSeasonId].
  final String? contextSeasonId;

  const _EpisodesRow({
    required this.episodes,
    required this.currentEpisodeId,
    required this.imageApi,
    this.scrollController,
    this.firstItemFocusNode,
    this.focusIndex = 0,
    this.onItemKeyEvent,
    this.onChanged,
    this.contextSeasonId,
  });

  static const _compactCardWidth = 180.0;
  static const _cardWidth = 220.0;
  static const _compactGap = 8.0;
  static const _gap = 12.0;

  static double cardWidth({required bool isMobile}) =>
      isMobile ? _compactCardWidth : _cardWidth * _desktopUiScale();

  static double gap({required bool isMobile}) =>
      isMobile ? _compactGap : _gap * _desktopUiScale();

  /// One card and the gap after it, as [build] lays them out.
  static double strideFor(BuildContext context) {
    final isMobile = _isCompact(context);
    return cardWidth(isMobile: isMobile) + gap(isMobile: isMobile);
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = _isCompact(context);
    final desktopScale = _desktopUiScale();

    // The card is a fixed-height poster plus a single label line. The poster
    // tracks the desktop scale while the label tracks the text scaler, so size
    // the row from both. Folding the text scaler in keeps a larger system font
    // from overflowing the row and clipping the labels.
    final imageHeight = isMobile ? 100.0 : 124 * desktopScale;
    final labelStyle = Theme.of(context).textTheme.bodySmall;
    final labelLine = MediaQuery.textScalerOf(
      context,
    ).scale((labelStyle?.fontSize ?? 12) * (labelStyle?.height ?? 1.4));

    return SizedBox(
      height: _kDetailRowTopInset + imageHeight + 10 + labelLine + 6,
      child: ListView.separated(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.only(top: _kDetailRowTopInset),
        itemCount: episodes.length,
        separatorBuilder: (_, _) =>
            SizedBox(width: gap(isMobile: isMobile)),
        itemBuilder: (context, index) {
          final ep = episodes[index];
          final isCurrent = ep.id == currentEpisodeId;
          return _EpisodeListCard(
            episode: ep,
            isCurrent: isCurrent,
            imageApi: imageApi,
            isMobile: isMobile,
            focusNode: index == focusIndex.clamp(0, episodes.length - 1)
                ? firstItemFocusNode
                : null,
            onKeyEvent: onItemKeyEvent == null
                ? null
                : (event) => onItemKeyEvent!(index, event),
            onChanged: onChanged,
            contextSeasonId: contextSeasonId,
          );
        },
      ),
    );
  }
}

class _EpisodeListCard extends StatefulWidget {
  final AggregatedItem episode;
  final bool isCurrent;
  final ImageApi imageApi;
  final bool isMobile;
  final FocusNode? focusNode;
  final KeyEventResult Function(KeyEvent event)? onKeyEvent;
  final VoidCallback? onChanged;

  /// The season this card is listed under — see
  /// [DetailEpisodeCard.contextSeasonId].
  final String? contextSeasonId;

  const _EpisodeListCard({
    required this.episode,
    required this.isCurrent,
    required this.imageApi,
    required this.isMobile,
    this.focusNode,
    this.onKeyEvent,
    this.onChanged,
    this.contextSeasonId,
  });

  @override
  State<_EpisodeListCard> createState() => _EpisodeListCardState();
}

class _EpisodeListCardState extends State<_EpisodeListCard>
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

  // The row only shows on an episode, so the one picked takes this page's place.
  void _open() {
    if (widget.isCurrent) {
      playItemOnScreen(context);
      return;
    }
    _openEpisodeDetails(
      context,
      widget.episode,
      contextSeasonId: widget.contextSeasonId,
      replacePage: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ep = widget.episode;
    final desktopScale = _desktopUiScale();
    final epNum = ep.indexNumber;
    final runtime = ep.runtime;
    final runtimeText = runtime != null
        ? (runtime.inHours > 0
              ? '${runtime.inHours}h ${runtime.inMinutes.remainder(60)}m'
              : '${runtime.inMinutes}m')
        : null;
    final prefs = GetIt.instance<UserPreferences>();
    final focusColor = Color(prefs.get(UserPreferences.focusColor).colorValue);
    final maxH = widget.isMobile ? 250 : (250 * desktopScale).round();
    final seriesThumbUrl = prefs.get(UserPreferences.detailUseSeriesThumbnails)
        ? resolveSeriesLandscapeThumbnailUrl(
            ep,
            widget.imageApi,
            maxWidth: landscapeWidthFor(maxH),
          )
        : null;

    final epImageUrl =
        seriesThumbUrl ??
        (ep.primaryImageTag != null
            ? widget.imageApi.getPrimaryImageUrl(
                ep.id,
                maxHeight: maxH,
                tag: ep.primaryImageTag,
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
          child: Container(
            width: _EpisodesRow.cardWidth(isMobile: widget.isMobile),
            decoration: BoxDecoration(borderRadius: AppRadius.circular(8)),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: widget.isMobile ? 100 : 124 * desktopScale,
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
                            )
                          else
                            Container(
                              color: Colors.white.withValues(alpha: 0.05),
                              child: const AdaptiveIcon(
                                Icons.movie,
                                color: Colors.white24,
                                size: 32,
                              ),
                            ),
                          if ((ep.playedPercentage ?? 0) > 0)
                            _EpisodeProgressBar(
                              percentage: ep.playedPercentage!,
                            ),
                          if (ep.isPlayed && (ep.playedPercentage ?? 0) == 0)
                            const Positioned(
                              top: 6,
                              right: 6,
                              child: AdaptiveIcon(
                                Icons.check_circle,
                                color: Colors.green,
                                size: 18,
                              ),
                            ),
                          Positioned(
                            top: 6,
                            left: 6,
                            child: PosterBadges(itemId: ep.id, scale: 0.8),
                          ),
                          Positioned.fill(
                            child: PosterBadgeCorners(
                              itemId: ep.id,
                              scale: 0.8,
                              top: ep.isPlayed && (ep.playedPercentage ?? 0) == 0
                                  ? 30
                                  : 6,
                              bottom: (ep.playedPercentage ?? 0) > 0 ? 12 : 6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                      child: Row(
                        children: [
                          if (epNum != null)
                            Text(
                              'E$epNum',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: AppColorScheme.onSurface.withValues(
                                      alpha: 0.85,
                                    ),
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          if (epNum != null) const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              ep.name,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: AppColorScheme.accentTitles
                                        ? AppColorScheme.accent
                                        : AppColorScheme.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (runtimeText != null) ...[
                            const SizedBox(width: 4),
                            Text(
                              runtimeText,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: AppColorScheme.onSurface.withValues(
                                      alpha: 0.8,
                                    ),
                                  ),
                            ),
                          ],
                          AnimeMarkerBadge(
                            seriesId: widget.episode.seriesId,
                            episodeId: widget.episode.id,
                            scale: 0.9,
                            padding: const EdgeInsets.only(left: 6),
                          ),
                          IncompleteRecordingBadge(
                            itemId: widget.episode.id,
                            height: 18,
                            padding: const EdgeInsets.only(left: 6),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (showFocusBorder || widget.isCurrent)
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
    );
  }
}

/// With [replacePage] the episode takes the current page's place, so Back
/// leaves the run of episodes in one press.
void _openEpisodeDetails(
  BuildContext context,
  AggregatedItem episode, {
  String? contextSeasonId,
  bool replacePage = false,
}) {
  final location = Destinations.item(
    episode.id,
    serverId: episode.serverId,
    seasonContext: seasonContextParam(
      contextSeasonId: contextSeasonId,
      episodeSeasonId: episode.seasonId,
    ),
  );
  replacePage ? context.pushReplacement(location) : context.push(location);
}
