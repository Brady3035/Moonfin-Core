part of '../item_detail_screen.dart';

class DetailChaptersRow extends StatelessWidget {
  final AggregatedItem item;
  final ImageApi imageApi;
  final ValueChanged<Duration> onPlayFromChapter;
  final ScrollController? scrollController;
  final FocusNode? firstItemFocusNode;
  final KeyEventResult Function(int index, KeyEvent event)? onItemKeyEvent;

  const DetailChaptersRow({
    required this.item,
    required this.imageApi,
    required this.onPlayFromChapter,
    this.scrollController,
    this.firstItemFocusNode,
    this.onItemKeyEvent,
  });

  @override
  Widget build(BuildContext context) {
    final chapters = item.chapters;
    final isMobile = _isCompact(context);
    final desktopScale = _desktopUiScale();
    final chapterCardWidth = isMobile ? 220.0 : 280.0 * desktopScale;
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final chapterImageWidth = (chapterCardWidth * devicePixelRatio).ceil();
    final seriesThumbUrl =
        GetIt.instance<UserPreferences>().get(
          UserPreferences.detailUseSeriesThumbnails,
        )
        ? resolveSeriesLandscapeThumbnailUrl(
            item,
            imageApi,
            maxWidth: chapterImageWidth,
          )
        : null;

    return SizedBox(
      height: isMobile ? 180 : 210 * desktopScale,
      child: ListView.separated(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.only(top: _kDetailRowTopInset),
        itemCount: chapters.length,
        separatorBuilder: (_, _) =>
            SizedBox(width: isMobile ? 8 : 12 * desktopScale),
        itemBuilder: (context, index) {
          final chapter = chapters[index];
          final ticks = chapter['StartPositionTicks'] as int? ?? 0;
          final position = Duration(microseconds: ticks ~/ 10);
          final name = (chapter['Name'] as String?)?.trim().isNotEmpty == true
              ? (chapter['Name'] as String)
              : AppLocalizations.of(context).chapterNumber(index + 1);
          final imageTag = chapter['ImageTag'] as String?;
          final chapterImageUrl =
              seriesThumbUrl ??
              imageApi.getChapterImageUrl(
                item.id,
                index: index,
                maxWidth: chapterImageWidth,
                tag: imageTag,
              );

          return _ChapterListCard(
            chapterName: name,
            chapterImageUrl: chapterImageUrl,
            chapterCardWidth: chapterCardWidth,
            isMobile: isMobile,
            position: position,
            focusNode: index == 0 ? firstItemFocusNode : null,
            onKeyEvent: onItemKeyEvent == null
                ? null
                : (event) => onItemKeyEvent!(index, event),
            onTap: () => onPlayFromChapter(position),
            formatDuration: _formatDuration,
          );
        },
      ),
    );
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (h > 0) {
      return '$h:$m:$s';
    }
    return '${d.inMinutes}:$s';
  }
}

class _ChapterListCard extends StatefulWidget {
  final String chapterName;
  final String chapterImageUrl;
  final double chapterCardWidth;
  final bool isMobile;
  final Duration position;
  final FocusNode? focusNode;
  final KeyEventResult Function(KeyEvent event)? onKeyEvent;
  final VoidCallback onTap;
  final String Function(Duration) formatDuration;

  const _ChapterListCard({
    required this.chapterName,
    required this.chapterImageUrl,
    required this.chapterCardWidth,
    required this.isMobile,
    required this.position,
    this.focusNode,
    this.onKeyEvent,
    required this.onTap,
    required this.formatDuration,
  });

  @override
  State<_ChapterListCard> createState() => _ChapterListCardState();
}

class _ChapterListCardState extends State<_ChapterListCard>
    with FocusStateMixin {
  String _normalizeTimeString(String s) {
    s = s.trim();
    final parts = s.split(':');
    if (parts.length == 2) {
      final m = int.tryParse(parts[0]);
      final sec = parts[1];
      if (m != null) return '$m:$sec';
    } else if (parts.length == 3) {
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final sec = parts[2];
      if (h != null && m != null) {
        if (h == 0) return '$m:$sec';
        return '$h:${m.toString().padLeft(2, '0')}:$sec';
      }
    }
    return s;
  }

  String _cleanChapterDisplay(
    String rawName,
    Duration position,
    String Function(Duration) formatDuration,
  ) {
    final lDuration = formatDuration(position);
    final normDuration = _normalizeTimeString(lDuration);

    final parts = rawName.split(RegExp(r'\s*-\s*'));
    final normalizedParts = parts.map(_normalizeTimeString).toList();

    final uniqueParts = <String>[];
    for (final part in normalizedParts) {
      if (part.isEmpty) continue;
      if (!uniqueParts.contains(part)) {
        uniqueParts.add(part);
      }
    }

    if (uniqueParts.isNotEmpty && uniqueParts.last == normDuration) {
      uniqueParts.removeLast();
    }

    if (uniqueParts.isEmpty) {
      return normDuration;
    }
    return '${uniqueParts.join(' - ')} - $normDuration';
  }

  @override
  Widget build(BuildContext context) {
    final focusColor = Color(
      GetIt.instance<UserPreferences>()
          .get(UserPreferences.focusColor)
          .colorValue,
    );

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
            widget.onTap();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: GestureDetector(
          onTap: widget.onTap,
          child: SizedBox(
            width: widget.chapterCardWidth,
            child: Column(
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.circular(10),
                      border: showFocusBorder
                          ? Border.fromBorderSide(
                              ThemeRegistry.active.borders.focusBorder.copyWith(
                                color: focusColor,
                                width: 2,
                              ),
                            )
                          : Border.fromBorderSide(
                              ThemeRegistry.active.borders.cardBorder.copyWith(
                                color: Colors.white.withValues(alpha: 0.1),
                              ),
                            ),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: AppRadius.circular(10),
                      ),
                      child: ClipRRect(
                        borderRadius: AppRadius.circular(9),
                        child: SizedBox(
                          width: double.infinity,
                          child: Image.network(
                            widget.chapterImageUrl,
                            headers: serverImageHeaders,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.high,
                            errorBuilder: (_, _, _) => Container(
                              color: Colors.white.withValues(alpha: 0.08),
                              alignment: Alignment.center,
                              child: AdaptiveIcon(
                                Icons.movie,
                                size: widget.isMobile ? 22 : 26,
                                color: Colors.white.withValues(alpha: 0.4),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _cleanChapterDisplay(
                    widget.chapterName,
                    widget.position,
                    widget.formatDuration,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontWeight: FontWeight.w600,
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
