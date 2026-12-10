part of '../item_detail_screen.dart';

class DetailFeaturesRow extends StatelessWidget {
  final List<AggregatedItem> items;
  final ImageApi imageApi;
  final UserPreferences prefs;
  final ScrollController? scrollController;
  final FocusNode? firstItemFocusNode;
  final KeyEventResult Function(int index, KeyEvent event)? onItemKeyEvent;
  final void Function(AggregatedItem item)? onItemLongPress;

  const DetailFeaturesRow({
    required this.items,
    required this.imageApi,
    required this.prefs,
    this.scrollController,
    this.firstItemFocusNode,
    this.onItemKeyEvent,
    this.onItemLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final accentTitles = AppColorScheme.accentTitles;
    final watchedBehavior = prefs.get(UserPreferences.watchedIndicatorBehavior);
    final cardExpansion = prefs.get(UserPreferences.cardFocusExpansion);
    final isMobile = _isCompact(context);
    final desktopScale = _desktopUiScale(prefs: prefs);
    final cardWidth = isMobile ? 140.0 : 170.0 * desktopScale;
    const padding = EdgeInsets.fromLTRB(0, _kDetailRowTopInset, 0, 4);

    var tallestCard = 0.0;
    for (final item in items) {
      final cardHeight = MediaCard.layoutHeight(
        context,
        width: cardWidth,
        aspectRatio: MediaCard.aspectRatioForType(item.type),
        hasSubtitle: item.subtitle?.isNotEmpty ?? false,
      );
      if (cardHeight > tallestCard) tallestCard = cardHeight;
    }

    return SizedBox(
      height: tallestCard + padding.vertical,
      child: ListView.separated(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: padding,
        itemCount: items.length,
        separatorBuilder: (_, _) =>
            SizedBox(width: isMobile ? 8 : 12 * desktopScale),
        itemBuilder: (context, index) {
          final item = items[index];
          return MediaCard(
            posterBadgeItemId: item.id,
            title: item.name,
            subtitle: item.subtitle,
            titleColor: accentTitles ? AppColorScheme.onSurface : null,
            subtitleColor: accentTitles
                ? AppColorScheme.accentSecondary.withValues(alpha: 0.85)
                : null,
            imageUrl: item.primaryImageTag != null
                ? imageApi.getPrimaryImageUrl(
                    item.id,
                    maxHeight: isMobile ? 300 : (400 * desktopScale).round(),
                    tag: item.primaryImageTag,
                  )
                : null,
            width: cardWidth,
            aspectRatio: MediaCard.aspectRatioForType(item.type),
            focusColor: Color(prefs.get(UserPreferences.focusColor).colorValue),
            cardFocusExpansion: cardExpansion,
            isFavorite: item.isFavorite,
            isPlayed: item.isPlayed,
            playedPercentage: item.playedPercentage,
            watchedBehavior: watchedBehavior,
            itemType: item.type,
            focusNode: index == 0 ? firstItemFocusNode : null,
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
