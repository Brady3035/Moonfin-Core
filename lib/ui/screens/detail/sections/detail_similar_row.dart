part of '../item_detail_screen.dart';

class DetailSimilarRow extends StatelessWidget {
  final List<AggregatedItem> items;
  final ImageApi imageApi;
  final UserPreferences prefs;
  final ScrollController? scrollController;
  final FocusNode? firstItemFocusNode;
  final KeyEventResult Function(int index, KeyEvent event)? onItemKeyEvent;
  final ValueChanged<AggregatedItem>? onItemLongPress;
  final double? customCardWidth;
  final double? customHeight;

  const DetailSimilarRow({
    required this.items,
    required this.imageApi,
    required this.prefs,
    this.scrollController,
    this.firstItemFocusNode,
    this.onItemKeyEvent,
    this.onItemLongPress,
    this.customCardWidth,
    this.customHeight,
  });

  @override
  Widget build(BuildContext context) {
    final watchedBehavior = prefs.get(UserPreferences.watchedIndicatorBehavior);
    final cardExpansion = prefs.get(UserPreferences.cardFocusExpansion);
    final titleColor =
        AppColorScheme.accentTitles ? AppColorScheme.accent : null;
    final focusColor = Color(prefs.get(UserPreferences.focusColor).colorValue);
    final edgeGlow = AppColorScheme.edgeGlow;
    final isMobile = _isCompact(context);
    final desktopScale = _desktopUiScale(prefs: prefs);
    final cardWidth =
        customCardWidth ?? (isMobile ? 120.0 : 150.0 * desktopScale);
    final baseGap = isMobile ? 8.0 : 12 * desktopScale;
    final separatorWidth = cardExpansion && !isMobile
        ? MediaCard.focusGap(cardWidth, minimum: baseGap)
        : baseGap;

    return SizedBox(
      height: customHeight ?? (isMobile ? 228 : 282 * desktopScale),
      child: ListView.separated(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.only(top: _kDetailRowTopInset),
        itemCount: items.length,
        separatorBuilder: (_, _) => SizedBox(width: separatorWidth),
        itemBuilder: (context, index) {
          final item = items[index];
          final ar = MediaCard.aspectRatioForType(item.type);
          final isSeerrItem =
              item.id.startsWith('tmdb:') || item.serverId == 'seerr';
          return MediaCard(
            posterBadgeItemId: isSeerrItem ? null : item.id,
            title: item.name,
            titleColor: titleColor,
            imageUrl: item.primaryImageTag != null
                ? imageApi.getPrimaryImageUrl(
                    item.id,
                    maxHeight: isMobile ? 300 : (400 * desktopScale).round(),
                    tag: item.primaryImageTag,
                  )
                : (item.rawData['PosterPath'] != null &&
                          (item.rawData['PosterPath'] as String).isNotEmpty
                      ? 'https://image.tmdb.org/t/p/w342${item.rawData['PosterPath']}'
                      : null),
            width: cardWidth,
            aspectRatio: ar,
            focusColor: focusColor,
            cardFocusExpansion: cardExpansion,
            suppressFocusGlow: edgeGlow,
            isFavorite: isSeerrItem ? false : item.isFavorite,
            isPlayed: isSeerrItem ? false : item.isPlayed,
            playedPercentage: isSeerrItem ? null : item.playedPercentage,
            watchedBehavior: isSeerrItem
                ? WatchedIndicatorBehavior.never
                : watchedBehavior,
            itemType: item.type,
            imageOverlays: [
              if (isSeerrItem)
                const Positioned(
                  top: 4,
                  right: 4,
                  child: SeerrBadge(size: 18),
                ),
            ],
            focusNode: index == 0 ? firstItemFocusNode : null,
            onKeyEvent: onItemKeyEvent == null
                ? null
                : (_, event) => onItemKeyEvent!(index, event),
            onLongPress: isSeerrItem || onItemLongPress == null
                ? null
                : () => onItemLongPress!(item),
            onTap: () {
              if (item.serverId == 'seerr') {
                final mediaType =
                    item.seerrMediaType ??
                    (item.type == 'Series' ? 'tv' : 'movie');
                final tmdbId = item.tmdbId;
                final targetId = (tmdbId != null && tmdbId.isNotEmpty)
                    ? tmdbId
                    : item.id.replaceAll(
                        RegExp(r'^tmdb:(?:movie:|tv:)?'),
                        '',
                      );
                context.push(
                  Destinations.seerrMedia(
                    targetId,
                    mediaType: mediaType,
                    title: item.name,
                  ),
                );
              } else {
                context.push(
                  Destinations.itemOrPhoto(
                    item.id,
                    serverId: item.serverId,
                    type: item.type,
                    channelId: item.channelId,
                  ),
                );
              }
            },
          );
        },
      ),
    );
  }
}
