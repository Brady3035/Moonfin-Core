part of '../item_detail_screen.dart';

class FilmographyRow extends StatelessWidget {
  final List<AggregatedItem> items;
  final ImageApi imageApi;
  final UserPreferences prefs;
  final ScrollController? scrollController;
  final FocusNode? firstFocusNode;
  final KeyEventResult Function(int index, KeyEvent event)? onItemKeyEvent;
  final void Function(AggregatedItem item)? onItemLongPress;

  const FilmographyRow({
    required this.items,
    required this.imageApi,
    required this.prefs,
    this.scrollController,
    this.firstFocusNode,
    this.onItemKeyEvent,
    this.onItemLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final watchedBehavior = prefs.get(UserPreferences.watchedIndicatorBehavior);
    final cardExpansion = prefs.get(UserPreferences.cardFocusExpansion);
    final isMobile = _isCompact(context);
    final desktopScale = _desktopUiScale(prefs: prefs);

    // Aligned with the Home Screen's scaling logic:
    final platformScale = PlatformDetection.isTV
        ? 0.8 * desktopScale
        : desktopScale;
    final metadataScale = desktopScale;
    final posterSize = prefs.get(UserPreferences.posterSize).upToExtraLarge;
    final cardHeight = posterSize.portraitHeight.toDouble() * platformScale;

    // Check if the items are of type 'Episode' (landscape aspect ratio 16/9)
    final isEpisode = items.isNotEmpty && items.first.type == 'Episode';
    final cardAspectRatio = isEpisode ? 16 / 9 : 2 / 3;

    final cardWidth = isMobile
        ? (isEpisode ? 160.0 : 120.0)
        : cardHeight * cardAspectRatio;
    final rowHeight =
        _kDetailRowTopInset +
        (isMobile ? 240.0 : cardHeight + (56 * metadataScale));

    return SizedBox(
      height: rowHeight,
      child: ListView.separated(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.only(top: _kDetailRowTopInset),
        itemCount: items.length,
        separatorBuilder: (_, _) =>
            SizedBox(width: isMobile ? 8 : 12 * desktopScale),
        itemBuilder: (context, index) {
          final item = items[index];
          final year = item.productionYear;

          final String title;
          final String? subtitle;
          if (isEpisode) {
            final s = item.parentIndexNumber;
            final e = item.indexNumber;
            final episodeInfo = switch ((s, e)) {
              (final season?, final episode?) => 'S$season:E$episode',
              _ => null,
            };
            title = item.seriesName ?? item.name;
            subtitle = episodeInfo != null
                ? '$episodeInfo - ${item.name}'
                : item.name;
          } else {
            title = item.name;
            subtitle = item.personRole ?? year?.toString();
          }

          return MediaCard(
            posterBadgeItemId: item.id,
            title: title,
            subtitle: subtitle,
            imageUrl: item.primaryImageTag != null
                ? imageApi.getPrimaryImageUrl(
                    item.id,
                    maxHeight: isMobile ? 300 : (400 * desktopScale).round(),
                    tag: item.primaryImageTag,
                  )
                : null,
            width: cardWidth,
            aspectRatio: cardAspectRatio,
            focusColor: Color(prefs.get(UserPreferences.focusColor).colorValue),
            cardFocusExpansion: cardExpansion,
            isFavorite: item.isFavorite,
            isPlayed: item.isPlayed,
            playedPercentage: item.playedPercentage,
            watchedBehavior: watchedBehavior,
            itemType: item.type,
            focusNode: index == 0 ? firstFocusNode : null,
            onKeyEvent: onItemKeyEvent == null
                ? null
                : (_, event) => onItemKeyEvent!(index, event),
            onLongPress: onItemLongPress != null
                ? () => onItemLongPress!(item)
                : null,
            onTap: () => context.push(
              Destinations.item(item.id, serverId: item.serverId),
            ),
          );
        },
      ),
    );
  }
}

class SeerrAppearancesRow extends StatelessWidget {
  final List<SeerrDiscoverItem> items;
  final UserPreferences prefs;
  final ScrollController? scrollController;
  final FocusNode? firstFocusNode;
  final KeyEventResult Function(int index, KeyEvent event)? onItemKeyEvent;

  /// Sizes the posters to match a row beside it rather than the Home poster
  /// size.
  final double? customCardWidth;

  const SeerrAppearancesRow({
    required this.items,
    required this.prefs,
    this.scrollController,
    this.firstFocusNode,
    this.onItemKeyEvent,
    this.customCardWidth,
  });

  @override
  Widget build(BuildContext context) {
    final cardExpansion = prefs.get(UserPreferences.cardFocusExpansion);
    final isMobile = _isCompact(context);
    final desktopScale = _desktopUiScale(prefs: prefs);

    // Aligned with the Home Screen's scaling logic:
    final platformScale = PlatformDetection.isTV
        ? 0.8 * desktopScale
        : desktopScale;
    final metadataScale = desktopScale;
    final posterSize = prefs.get(UserPreferences.posterSize).upToExtraLarge;
    final custom = customCardWidth;
    final cardHeight = custom != null
        ? custom * 1.5
        : posterSize.portraitHeight.toDouble() * platformScale;

    final cardWidth = custom ?? (isMobile ? 120.0 : cardHeight * (2 / 3));
    final rowHeight =
        _kDetailRowTopInset +
        (isMobile ? 240.0 : cardHeight + (56 * metadataScale));
    final focusColor = Color(prefs.get(UserPreferences.focusColor).colorValue);
    final suppressFocusGlow = ThemeRegistry.active.borders.focusGlow.isNotEmpty;
    final baseGap = isMobile ? 8.0 : 12 * desktopScale;
    final separatorWidth = cardExpansion && !isMobile
        ? MediaCard.focusGap(cardWidth, minimum: baseGap)
        : baseGap;

    return SizedBox(
      height: rowHeight,
      child: ListView.separated(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.only(top: _kDetailRowTopInset),
        itemCount: items.length,
        separatorBuilder: (_, _) => SizedBox(width: separatorWidth),
        itemBuilder: (context, index) {
          final item = items[index];

          return MediaCard(
            title: item.displayTitle,
            subtitle: item.character,
            imageUrl: item.posterPath != null
                ? seerrImageUrl(seerrPosterBase, item.posterPath!)
                : null,
            width: cardWidth,
            aspectRatio: 2 / 3,
            focusColor: focusColor,
            cardFocusExpansion: cardExpansion,
            suppressFocusGlow: suppressFocusGlow,
            seerrMediaType: item.mediaType,
            seerrStatus: item.mediaInfo?.status,
            focusNode: index == 0 ? firstFocusNode : null,
            onKeyEvent: onItemKeyEvent == null
                ? null
                : (_, event) => onItemKeyEvent!(index, event),
            onTap: () {
              final mediaType = item.mediaType ?? 'movie';
              context.push(
                Destinations.seerrMedia(
                  item.id.toString(),
                  mediaType: mediaType,
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class SeerrCrewCreditsRow extends StatelessWidget {
  final List<SeerrDiscoverItem> items;
  final UserPreferences prefs;
  final ScrollController? scrollController;
  final FocusNode? firstFocusNode;
  final KeyEventResult Function(int index, KeyEvent event)? onItemKeyEvent;

  const SeerrCrewCreditsRow({
    required this.items,
    required this.prefs,
    this.scrollController,
    this.firstFocusNode,
    this.onItemKeyEvent,
  });

  @override
  Widget build(BuildContext context) {
    final cardExpansion = prefs.get(UserPreferences.cardFocusExpansion);
    final isMobile = _isCompact(context);
    final desktopScale = _desktopUiScale(prefs: prefs);

    final platformScale = PlatformDetection.isTV
        ? 0.8 * desktopScale
        : desktopScale;
    final metadataScale = desktopScale;
    final posterSize = prefs.get(UserPreferences.posterSize).upToExtraLarge;
    final cardHeight = posterSize.portraitHeight.toDouble() * platformScale;

    final cardWidth = isMobile ? 120.0 : cardHeight * (2 / 3);
    final rowHeight =
        _kDetailRowTopInset +
        (isMobile ? 240.0 : cardHeight + (56 * metadataScale));
    final focusColor = Color(prefs.get(UserPreferences.focusColor).colorValue);
    final suppressFocusGlow = ThemeRegistry.active.borders.focusGlow.isNotEmpty;

    return SizedBox(
      height: rowHeight,
      child: ListView.separated(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.only(top: _kDetailRowTopInset),
        itemCount: items.length,
        separatorBuilder: (_, _) =>
            SizedBox(width: isMobile ? 8 : 12 * desktopScale),
        itemBuilder: (context, index) {
          final item = items[index];

          return MediaCard(
            title: item.displayTitle,
            subtitle: item.job ?? item.department,
            imageUrl: item.posterPath != null
                ? 'https://image.tmdb.org/t/p/w342${item.posterPath}'
                : null,
            width: cardWidth,
            aspectRatio: 2 / 3,
            focusColor: focusColor,
            cardFocusExpansion: cardExpansion,
            suppressFocusGlow: suppressFocusGlow,
            seerrMediaType: item.mediaType,
            seerrStatus: item.mediaInfo?.status,
            focusNode: index == 0 ? firstFocusNode : null,
            onKeyEvent: onItemKeyEvent == null
                ? null
                : (_, event) => onItemKeyEvent!(index, event),
            onTap: () {
              final mediaType = item.mediaType ?? 'movie';
              context.push(
                Destinations.seerrMedia(
                  item.id.toString(),
                  mediaType: mediaType,
                ),
              );
            },
          );
        },
      ),
    );
  }
}
