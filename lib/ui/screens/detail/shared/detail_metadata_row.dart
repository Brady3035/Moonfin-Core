part of '../item_detail_screen.dart';

class DetailMetadataRow extends StatelessWidget {
  final AggregatedItem item;
  final Map<String, dynamic>? selectedMediaSource;
  final List<AggregatedItem> episodes;
  final UpcomingEpisodeInfo? upcomingEpisode;
  final SeerrMediaDetailState? seerrStatus;

  /// When true, render only the file size and technical badges (no year, rating,
  /// runtime, seasons, status, ends-at or genres). Used by the Modern Details
  /// tab, where those fields already live in the hero metadata row.
  final bool technicalOnly;

  /// Trailing badges from elsewhere, laid out with the technical chips.
  final List<Widget> extraBadges;

  /// Centers both lines on any screen, for a title block that's centered.
  final bool centered;

  const DetailMetadataRow({
    required this.item,
    this.selectedMediaSource,
    this.episodes = const [],
    this.upcomingEpisode,
    this.seerrStatus,
    this.technicalOnly = false,
    this.extraBadges = const [],
    this.centered = false,
  });

  @override
  Widget build(BuildContext context) {
    final parts = <Widget>[];
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final prefs = GetIt.instance<UserPreferences>();

    final showTech = prefs.effectiveDetailShowTechnicalDetails;
    final tech = showTech
        ? technicalDetailsFor(item, selectedMediaSource)
        : null;

    if (!technicalOnly) {
      final hidden = detailMetadataLayout.hidden(prefs);
      final ordered = detailMetadataLayout.ordered(
        DetailMetadataItem.values,
        (entry) => entry.id,
        prefs,
      );

      final runtime = detailRuntimeForItem(
        item,
        selectedMediaSource,
        episodes: episodes,
      );
      final showFullDate = prefs.get(UserPreferences.detailShowFullDate);
      final locale = Localizations.localeOf(context).toString();

      for (final entry in ordered) {
        if (hidden.contains(entry.id)) continue;
        switch (entry) {
          case DetailMetadataItem.year:
            final dateText = formatDetailReleaseDate(
              item,
              showFullDate: showFullDate,
              locale: locale,
            );
            if (dateText != null) {
              parts.add(_text(theme, dateText));
            }
          case DetailMetadataItem.parentalRating:
            if (item.officialRating != null) {
              parts.add(_badge(theme, item.officialRating!));
            }
          case DetailMetadataItem.runtimeAndSeasons:
            if (item.type == 'Series') {
              final count = item.childCount;
              if (count != null) {
                parts.add(_text(theme, l10n.seasonCount(count)));
              }
            } else if (runtime != null) {
              final h = runtime.inHours;
              final m = runtime.inMinutes.remainder(60);
              parts.add(_text(theme, h > 0 ? '${h}h ${m}m' : '${m}m'));
              final endsAt = detailEndsAt(
                item,
                runtime,
                use24Hour: prefs.get(UserPreferences.use24HourClock),
                episodes: episodes,
              );
              parts.add(_text(theme, l10n.endsAt(endsAt)));
            }
          case DetailMetadataItem.status:
            if (item.type == 'Series' && SeriesStatus.of(item.status) != null) {
              parts.add(SeriesStatusPill(status: item.status));
            }
          case DetailMetadataItem.upcomingEpisodeDate:
            if (item.type == 'Series' && upcomingEpisode != null) {
              parts.add(
                UpcomingEpisodeBadge(text: upcomingEpisode!.format(context)),
              );
            }
          case DetailMetadataItem.genres:
            if (item.genres.isNotEmpty) {
              parts.add(_text(theme, item.genres.take(3).join(' \u2022 ')));
            }
          case DetailMetadataItem.seerrAvailability:
            if (seerrStatus != null) {
              parts.add(
                SeerrStatusPills(state: seerrStatus!, onlyNoteworthy: true),
              );
            }
        }
      }
    }

    if (tech?.formattedSize != null) {
      parts.add(_text(theme, tech!.formattedSize!));
    }

    if (parts.isEmpty) return const SizedBox.shrink();

    final separated = <Widget>[];
    for (var i = 0; i < parts.length; i++) {
      separated.add(parts[i]);
      if (i < parts.length - 1) {
        separated.add(
          Text(
            ' \u2022 ',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColorScheme.onBackground.withValues(alpha: 0.6),
              shadows: _textShadows,
            ),
          ),
        );
      }
    }

    final badges = tech?.badges ?? const <String>[];

    final center = centered || !_useDesktopDetailLayout(context);

    return Column(
      crossAxisAlignment: center
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: center ? WrapAlignment.center : WrapAlignment.start,
          spacing: 2,
          runSpacing: 4,
          children: separated,
        ),
        if (badges.isNotEmpty || extraBadges.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              alignment: center ? WrapAlignment.center : WrapAlignment.start,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                ...badges.map((b) => _techChip(theme, b)),
                ...extraBadges,
              ],
            ),
          ),
      ],
    );
  }

  Widget _text(ThemeData theme, String value) {
    return Text(
      value,
      style: theme.textTheme.bodySmall?.copyWith(
        color: AppColorScheme.onSurface,
        fontWeight: FontWeight.w700,
        shadows: _textShadows,
      ),
    );
  }

  Widget _badge(ThemeData theme, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColorScheme.accent.withValues(alpha: 0.15),
        border: AppColorScheme.edgeGlow
            ? Border.fromBorderSide(
                ThemeRegistry.active.borders.chipBorder.copyWith(
                  color: AppColorScheme.accent,
                ),
              )
            : null,
        borderRadius: AppRadius.circular(4),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: AppColorScheme.onSurface,
          shadows: _textShadows,
        ),
      ),
    );
  }

  Widget _techChip(ThemeData theme, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        border: Border.fromBorderSide(
          ThemeRegistry.active.borders.chipBorder.copyWith(
            color: AppColorScheme.edgeGlow
                ? AppColorScheme.accent.withValues(alpha: 0.7)
                : Colors.white.withValues(alpha: 0.3),
          ),
        ),
        borderRadius: AppRadius.circular(4),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: AppColorScheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
