part of '../item_detail_screen.dart';

class DetailSeasonsRow extends StatelessWidget {
  final List<AggregatedItem> seasons;
  final ImageApi imageApi;
  final UserPreferences prefs;
  final ScrollController? scrollController;
  final FocusNode? firstItemFocusNode;
  final KeyEventResult Function(int index, KeyEvent event)? onItemKeyEvent;
  final void Function(AggregatedItem item)? onItemLongPress;

  /// Season number to Seerr media status. Drawn in the top left rather than
  /// through MediaCard's own `seerrStatus`, which would take the top right
  /// corner from the watched checkmark.
  final Map<int, int>? seerrSeasonStatus;

  /// Replaces opening the season, for a series with no season to open because
  /// it is not in the library.
  final void Function(int seasonNumber)? onSeasonTap;

  const DetailSeasonsRow({
    required this.seasons,
    required this.imageApi,
    required this.prefs,
    this.scrollController,
    this.firstItemFocusNode,
    this.onItemKeyEvent,
    this.onItemLongPress,
    this.seerrSeasonStatus,
    this.onSeasonTap,
  });

  @override
  Widget build(BuildContext context) {
    final accentTitles = AppColorScheme.accentTitles;
    final watchedBehavior = prefs.get(UserPreferences.watchedIndicatorBehavior);
    final cardExpansion = prefs.get(UserPreferences.cardFocusExpansion);
    final focusColor = Color(prefs.get(UserPreferences.focusColor).colorValue);
    final edgeGlow = AppColorScheme.edgeGlow;
    final isMobile = _isCompact(context);
    final desktopScale = _desktopUiScale(prefs: prefs);
    final cardWidth = isMobile ? 120.0 : 150.0 * desktopScale;

    return SizedBox(
      height: isMobile ? 230 : 290 * desktopScale,
      child: ListView.separated(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.only(top: _kDetailRowTopInset),
        itemCount: seasons.length,
        separatorBuilder: (_, _) =>
            SizedBox(width: isMobile ? 8 : 12 * desktopScale),
        itemBuilder: (context, index) {
          final season = seasons[index];
          final seerrStatus = seerrSeasonStatus?[season.indexNumber];
          final seerrStyle = SeerrMediaStatus.hasDot(seerrStatus)
              ? seerrBadgeStyle(prefs)
              : null;
          final hasSeerrDot = seerrStyle == SeerrBadgeStyle.badge;
          final hasSeerrBanner = seerrStyle == SeerrBadgeStyle.banner;
          return MediaCard(
            title: season.name,
            subtitle: _progressText(season),
            titleColor: accentTitles ? AppColorScheme.accent : null,
            subtitleColor: accentTitles
                ? AppColorScheme.accentSecondary.withValues(alpha: 0.85)
                : null,
            imageUrl: _seasonImageUrl(season, isMobile: isMobile),
            width: cardWidth,
            aspectRatio: 2 / 3,
            // The card draws a banner itself, while its own dot would take the
            // watched corner, so the dot goes top left here.
            seerrStatus: hasSeerrBanner ? seerrStatus : null,
            overlayOccupiesTopLeft: hasSeerrDot,
            imageOverlays: [
              if (hasSeerrDot)
                Positioned(
                  top: 6,
                  left: 6,
                  child: SeerrStatusDot(status: seerrStatus, size: 18),
                ),
              // Top left, dropped below the Seerr dot or banner when there is one so
              // the two stack rather than overlap.
              Positioned(
                top: hasSeerrDot
                    ? 30
                    : (hasSeerrBanner ? kSeerrStatusBannerHeight : 0) + 6,
                left: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimeSeasonAudioBadge(
                      seriesId: season.seriesId,
                      seasonId: season.id,
                      scale: 0.85,
                      padding: onSeasonTap == null
                          ? const EdgeInsets.only(bottom: 4)
                          : EdgeInsets.zero,
                    ),
                    // A Seerr-only season isn't in the library, so it has no labels.
                    if (onSeasonTap == null)
                      PosterBadges(itemId: season.id, scale: 0.85),
                  ],
                ),
              ),
              // The other corners, clear of the Seerr banner and the watched badge.
              if (onSeasonTap == null)
                Positioned.fill(
                  child: PosterBadgeCorners(
                    itemId: season.id,
                    scale: 0.85,
                    top: (hasSeerrBanner ? kSeerrStatusBannerHeight : 0) +
                        (season.isPlayed || (season.unplayedItemCount ?? 0) > 0
                            ? 34
                            : 6),
                  ),
                ),
            ],
            focusColor: focusColor,
            cardFocusExpansion: cardExpansion,
            suppressFocusGlow: edgeGlow,
            isPlayed: season.isPlayed,
            unplayedCount: season.unplayedItemCount,
            watchedBehavior: watchedBehavior,
            itemType: season.type,
            focusNode: index == 0 ? firstItemFocusNode : null,
            onKeyEvent: onItemKeyEvent == null
                ? null
                : (_, event) => onItemKeyEvent!(index, event),
            onTap: onSeasonTap != null
                ? () => onSeasonTap!(season.indexNumber ?? 0)
                : () => context.push(
                    Destinations.item(season.id, serverId: season.serverId),
                  ),
            onLongPress: onItemLongPress != null
                ? () => onItemLongPress!(season)
                : null,
          );
        },
      ),
    );
  }

  String? _seasonImageUrl(AggregatedItem season, {required bool isMobile}) {
    // A season only Seerr knows of has no server artwork, just its TMDB poster.
    if (season.serverId == 'seerr') {
      final path = season.rawData['PosterPath'] as String?;
      return path == null || path.isEmpty ? null : '$seerrPosterBase$path';
    }
    final desktopScale = _desktopUiScale(prefs: prefs);
    final primaryHeight = isMobile ? 300 : (400 * desktopScale).round();
    final secondaryWidth = isMobile ? 200 : (260 * desktopScale).round();

    String? primary(String? id, String? tag) {
      if (id == null || tag == null) return null;
      return imageApi.getPrimaryImageUrl(
        id,
        maxHeight: primaryHeight,
        tag: tag,
      );
    }

    String? thumb(String? id, String? tag) {
      if (id == null) return null;
      return imageApi.getThumbImageUrl(id, maxWidth: secondaryWidth, tag: tag);
    }

    String? backdrop(String? id, List<String> tags) {
      if (id == null || tags.isEmpty) return null;
      return imageApi.getBackdropImageUrl(
        id,
        maxWidth: secondaryWidth,
        index: 0,
        tag: tags.first,
      );
    }

    return primary(season.id, season.primaryImageTag) ??
        primary(season.seriesId, season.seriesPrimaryImageTag) ??
        primary(season.primaryImageItemId, season.primaryImageTagField) ??
        primary(
          season.parentPrimaryImageItemId,
          season.parentPrimaryImageTag,
        ) ??
        thumb(season.id, season.thumbImageTag) ??
        backdrop(season.id, season.backdropImageTags) ??
        thumb(season.seriesId, season.seriesThumbImageTag) ??
        thumb(season.parentThumbItemId, season.parentThumbImageTag) ??
        backdrop(season.parentBackdropItemId, season.parentBackdropImageTags);
  }

  String? _progressText(AggregatedItem season) {
    final total = season.childCount;
    final unplayed = season.unplayedItemCount;
    if (total == null) return null;
    if (unplayed == null || unplayed == 0) return '$total';
    final watched = total - unplayed;
    return '$watched / $total';
  }
}
