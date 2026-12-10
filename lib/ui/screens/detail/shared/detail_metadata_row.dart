import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:moonfin_design/moonfin_design.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/models/upcoming_episode_info.dart';
import '../../../../data/viewmodels/seerr_media_detail_view_model.dart';
import '../../../../preference/user_preferences.dart';
import '../../../widgets/seerr/seerr_status_pill.dart';
import '../../../widgets/status_pill.dart';
import '../detail_layout_metrics.dart';
import '../upcoming_episode_badge.dart';
import 'detail_media_helpers.dart';
import 'detail_metadata_resolver.dart';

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
    final prefs = GetIt.instance<UserPreferences>();

    final showTech = prefs.effectiveDetailShowTechnicalDetails;
    final tech = showTech
        ? technicalDetailsFor(item, selectedMediaSource)
        : null;

    if (!technicalOnly) {
      final tokens = DetailMetadataResolver.resolve(
        context: context,
        item: item,
        prefs: prefs,
        profile: DetailMetadataProfile.classicRow,
        selectedMediaSource: selectedMediaSource,
        episodes: episodes,
        upcomingEpisode: upcomingEpisode,
        seerrStatus: seerrStatus,
      );

      for (final token in tokens) {
        switch (token) {
          case DetailMetaTextToken(:final text):
            parts.add(_text(theme, text));
          case DetailMetaBadgeToken(:final label):
            parts.add(_badge(theme, label));
          case DetailMetaRuntimeToken(:final label):
            parts.add(_text(theme, label));
          case DetailMetaStatusToken(:final status):
            parts.add(SeriesStatusPill(status: status));
          case DetailMetaUpcomingToken(:final info):
            parts.add(UpcomingEpisodeBadge(text: info.format(context)));
          case DetailMetaSeerrToken(:final state, :final onlyNoteworthy):
            parts.add(
              SeerrStatusPills(state: state, onlyNoteworthy: onlyNoteworthy),
            );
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
              shadows: detailTextShadows,
            ),
          ),
        );
      }
    }

    final badges = tech?.badges ?? const <String>[];

    final center = centered || !useDesktopDetailLayout(context);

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
        shadows: detailTextShadows,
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
          shadows: detailTextShadows,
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
