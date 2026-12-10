import 'package:flutter/material.dart';
import 'package:moonfin_design/moonfin_design.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/models/upcoming_episode_info.dart';
import '../../../../data/viewmodels/item_detail_view_model.dart';
import '../../../../data/viewmodels/seerr_media_detail_view_model.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../preference/detail_metadata_layout.dart';
import '../../../../preference/user_preferences.dart';
import '../../../../util/date_format_util.dart';
import '../../../../util/playback_time_label.dart';
import '../../../widgets/seerr/seerr_item_status.dart';
import '../../../widgets/seerr/seerr_status_pill.dart';
import '../../../widgets/separated_wrap.dart';
import '../../../widgets/status_pill.dart';
import '../upcoming_episode_badge.dart';
import 'detail_media_helpers.dart';

/// How an Episode's `S#E#` label is formatted inside the metadata line.
enum DetailEpisodeCodeStyle {
  /// Do not emit an episode code token in the metadata line.
  none,

  /// Compact `S2:E5` format (Modern, Spotlight).
  compact,

  /// Localized `l10n.seasonEpisodeLabel(season, episode)` format (Nouveau).
  localized,
}

/// Style profile controlling the subtle per-style differences in metadata
/// token resolution while sharing one ordered `DetailMetadataItem` switch.
@immutable
class DetailMetadataProfile {
  /// Ordered subset of [DetailMetadataItem] values handled by this line.
  final List<DetailMetadataItem> items;

  /// Render parental rating as a bordered badge token instead of plain text.
  final bool ratingAsBadge;

  /// Keep `0m` in hour runtimes (`2h 0m`) instead of `formatRuntimeShort` (`2h`).
  final bool keepZeroMinutesInRuntime;

  /// Show a leading clock icon next to runtime (Modern, Spotlight).
  final bool includeRuntimeIcon;

  /// Emit Season episode count (`8 episodes`).
  final bool includeSeasonEpisodeCount;

  /// How Episode `S#E#` tokens are formatted.
  final DetailEpisodeCodeStyle episodeCodeStyle;

  /// Separator used when joining up to 3 genre names.
  final String genreSeparator;

  /// Whether `detailRuntimeForItem` receives the view-model's episodes list.
  final bool includeEpisodesInRuntime;

  /// Use `formatPlaybackEndsAt` (skipping ends-at when `isSeerrOnly`) instead
  /// of `l10n.endsAt(detailEndsAt(...))`.
  final bool usePlaybackEndsAt;

  /// Apply Marquee's BoxSet / Book / MusicAlbum / Playlist / MusicArtist rules.
  final bool useMarqueeSpecialTypes;

  /// Suppress Seerr availability on Episode and Season items.
  final bool skipSeerrForEpisodeAndSeason;

  /// Require `state.tmdbId != 0` before emitting a Seerr availability pill.
  final bool requireNonZeroSeerrTmdbId;

  /// Drop empty/whitespace-only parental ratings (trimmed).
  final bool trimEmptyRating;

  const DetailMetadataProfile({
    this.items = DetailMetadataItem.values,
    this.ratingAsBadge = false,
    this.keepZeroMinutesInRuntime = false,
    this.includeRuntimeIcon = false,
    this.includeSeasonEpisodeCount = false,
    this.episodeCodeStyle = DetailEpisodeCodeStyle.none,
    this.genreSeparator = ' \u00b7 ',
    this.includeEpisodesInRuntime = true,
    this.usePlaybackEndsAt = false,
    this.useMarqueeSpecialTypes = false,
    this.skipSeerrForEpisodeAndSeason = false,
    this.requireNonZeroSeerrTmdbId = false,
    this.trimEmptyRating = true,
  });

  /// Classic, Frost, Premiere, QuickLook, Stage (`DetailMetadataRow`).
  static const classicRow = DetailMetadataProfile(
    ratingAsBadge: true,
    keepZeroMinutesInRuntime: true,
    genreSeparator: ' \u2022 ',
    trimEmptyRating: false,
  );

  /// Modern detail hero metadata line.
  static const modern = DetailMetadataProfile(
    includeRuntimeIcon: true,
    includeSeasonEpisodeCount: true,
    episodeCodeStyle: DetailEpisodeCodeStyle.compact,
    genreSeparator: ' \u00b7 ',
  );

  /// Spotlight detail hero metadata line (shares Modern's token rules).
  static const spotlight = modern;

  /// Nouveau hero inline metadata line (genres/status/Seerr/upcoming live in
  /// their own hero rows).
  static const nouveau = DetailMetadataProfile(
    items: [
      DetailMetadataItem.year,
      DetailMetadataItem.parentalRating,
      DetailMetadataItem.runtimeAndSeasons,
    ],
    includeSeasonEpisodeCount: true,
    episodeCodeStyle: DetailEpisodeCodeStyle.localized,
  );

  /// Marquee hero info line (text + pill split, BoxSet/Book/Music rules).
  static const marquee = DetailMetadataProfile(
    genreSeparator: ', ',
    includeEpisodesInRuntime: false,
    usePlaybackEndsAt: true,
    useMarqueeSpecialTypes: true,
    skipSeerrForEpisodeAndSeason: true,
    requireNonZeroSeerrTmdbId: true,
    trimEmptyRating: false,
  );
}

/// One resolved piece of primary metadata produced by [DetailMetadataResolver].
sealed class DetailMetaToken {
  final DetailMetadataItem source;
  const DetailMetaToken(this.source);
}

final class DetailMetaTextToken extends DetailMetaToken {
  final String text;
  const DetailMetaTextToken(super.source, this.text);
}

final class DetailMetaBadgeToken extends DetailMetaToken {
  final String label;
  const DetailMetaBadgeToken(super.source, this.label);
}

final class DetailMetaRuntimeToken extends DetailMetaToken {
  final String label;
  final bool showIcon;
  const DetailMetaRuntimeToken(
    super.source,
    this.label, {
    this.showIcon = false,
  });
}

final class DetailMetaStatusToken extends DetailMetaToken {
  final String status;
  const DetailMetaStatusToken(this.status) : super(DetailMetadataItem.status);
}

final class DetailMetaUpcomingToken extends DetailMetaToken {
  final UpcomingEpisodeInfo info;
  const DetailMetaUpcomingToken(this.info)
    : super(DetailMetadataItem.upcomingEpisodeDate);
}

final class DetailMetaSeerrToken extends DetailMetaToken {
  final SeerrMediaDetailState state;
  final bool onlyNoteworthy;
  const DetailMetaSeerrToken(this.state, {required this.onlyNoteworthy})
    : super(DetailMetadataItem.seerrAvailability);
}

/// Single ordered `DetailMetadataItem` resolver shared across Classic
/// (`DetailMetadataRow`), Modern, Spotlight, Nouveau, and Marquee.
abstract final class DetailMetadataResolver {
  /// Returns the user's ordered, non-hidden [DetailMetadataItem] list for
  /// [items].
  static List<DetailMetadataItem> orderedVisible(
    UserPreferences prefs, {
    List<DetailMetadataItem> items = DetailMetadataItem.values,
  }) {
    final hidden = detailMetadataLayout.hidden(prefs);
    return [
      for (final entry in detailMetadataLayout.ordered(
        items,
        (e) => e.id,
        prefs,
      ))
        if (!hidden.contains(entry.id)) entry,
    ];
  }

  /// Resolves [DetailMetaToken]s in the user's preferred order for [profile].
  static List<DetailMetaToken> resolve({
    required BuildContext context,
    required AggregatedItem item,
    required UserPreferences prefs,
    required DetailMetadataProfile profile,
    Map<String, dynamic>? selectedMediaSource,
    List<AggregatedItem> episodes = const [],
    UpcomingEpisodeInfo? upcomingEpisode,
    SeerrMediaDetailState? seerrStatus,
    bool isSeerrOnly = false,
    List<AggregatedItem> collectionItems = const [],
    List<AggregatedItem> missingCollectionItems = const [],
    List<AggregatedItem> tracks = const [],
    List<AggregatedItem> albums = const [],
  }) {
    final l10n = AppLocalizations.of(context);
    final showFullDate = prefs.get(UserPreferences.detailShowFullDate);
    final use24Hour = prefs.get(UserPreferences.use24HourClock);
    final locale = Localizations.localeOf(context).toString();
    final ordered = orderedVisible(prefs, items: profile.items);

    final tokens = <DetailMetaToken>[];

    for (final entry in ordered) {
      switch (entry) {
        case DetailMetadataItem.year:
          if (profile.useMarqueeSpecialTypes && item.type == 'BoxSet') {
            final span = yearSpan([
              ...collectionItems,
              ...missingCollectionItems,
            ]);
            if (span != null) {
              tokens.add(DetailMetaTextToken(entry, span));
            }
          } else {
            final dateText = formatDetailReleaseDate(
              item,
              showFullDate: showFullDate,
              locale: locale,
            );
            if (dateText != null && dateText.isNotEmpty) {
              tokens.add(DetailMetaTextToken(entry, dateText));
            }
          }

        case DetailMetadataItem.parentalRating:
          final rating = item.officialRating;
          if (rating != null &&
              (!profile.trimEmptyRating || rating.trim().isNotEmpty)) {
            if (profile.ratingAsBadge) {
              tokens.add(DetailMetaBadgeToken(entry, rating));
            } else {
              tokens.add(DetailMetaTextToken(entry, rating));
            }
          }

        case DetailMetadataItem.runtimeAndSeasons:
          _resolveRuntimeAndSeasons(
            tokens: tokens,
            context: context,
            l10n: l10n,
            item: item,
            profile: profile,
            selectedMediaSource: selectedMediaSource,
            episodes: episodes,
            use24Hour: use24Hour,
            isSeerrOnly: isSeerrOnly,
            collectionItems: collectionItems,
            missingCollectionItems: missingCollectionItems,
            tracks: tracks,
            albums: albums,
          );

        case DetailMetadataItem.status:
          final status = item.status;
          if (item.type == 'Series' && SeriesStatus.of(status) != null) {
            tokens.add(DetailMetaStatusToken(status!));
          }

        case DetailMetadataItem.upcomingEpisodeDate:
          if (item.type == 'Series' && upcomingEpisode != null) {
            tokens.add(DetailMetaUpcomingToken(upcomingEpisode));
          }

        case DetailMetadataItem.genres:
          if (item.genres.isNotEmpty) {
            tokens.add(
              DetailMetaTextToken(
                entry,
                item.genres.take(3).join(profile.genreSeparator),
              ),
            );
          }

        case DetailMetadataItem.seerrAvailability:
          if (profile.skipSeerrForEpisodeAndSeason &&
              (item.type == 'Episode' || item.type == 'Season')) {
            break;
          }
          final state = seerrStatus;
          if (state == null) break;
          if (profile.requireNonZeroSeerrTmdbId && state.tmdbId == 0) break;
          tokens.add(
            DetailMetaSeerrToken(
              state,
              onlyNoteworthy: profile.useMarqueeSpecialTypes
                  ? !isSeerrOnly
                  : true,
            ),
          );
      }
    }

    return tokens;
  }

  static void _resolveRuntimeAndSeasons({
    required List<DetailMetaToken> tokens,
    required BuildContext context,
    required AppLocalizations l10n,
    required AggregatedItem item,
    required DetailMetadataProfile profile,
    required Map<String, dynamic>? selectedMediaSource,
    required List<AggregatedItem> episodes,
    required bool use24Hour,
    required bool isSeerrOnly,
    required List<AggregatedItem> collectionItems,
    required List<AggregatedItem> missingCollectionItems,
    required List<AggregatedItem> tracks,
    required List<AggregatedItem> albums,
  }) {
    const entry = DetailMetadataItem.runtimeAndSeasons;

    if (profile.useMarqueeSpecialTypes) {
      if (item.type == 'BoxSet') {
        if (collectionItems.isEmpty && missingCollectionItems.isEmpty) return;
        final total = collectionItems.fold(
          Duration.zero,
          (sum, f) => sum + (f.runtime ?? Duration.zero),
        );
        tokens.add(
          DetailMetaTextToken(
            entry,
            l10n.marqueeFilmCount(
              collectionItems.length + missingCollectionItems.length,
            ),
          ),
        );
        if (missingCollectionItems.isNotEmpty) {
          tokens.add(
            DetailMetaTextToken(
              entry,
              l10n.marqueeInLibrary(collectionItems.length),
            ),
          );
        } else if (total > Duration.zero) {
          tokens.add(DetailMetaTextToken(entry, formatRuntimeShort(total)));
        }
        return;
      }
      if (item.type == 'Series') {
        final count = item.childCount;
        if (count != null) {
          tokens.add(DetailMetaTextToken(entry, l10n.seasonCount(count)));
        }
        return;
      }
      // Jellyfin gives every book a one second runtime, read as "0m".
      if (item.type == 'Book') return;
      if (item.type == 'MusicAlbum' || item.type == 'Playlist') {
        if (tracks.isEmpty) return;
        tokens.add(
          DetailMetaTextToken(
            entry,
            item.type == 'Playlist'
                ? l10n.marqueeItemCount(tracks.length)
                : l10n.trackCount(tracks.length),
          ),
        );
        final total = totalRuntimeLabel(tracks);
        if (total != null) {
          tokens.add(DetailMetaTextToken(entry, total));
        }
        return;
      }
      if (item.type == 'MusicArtist') {
        if (albums.isNotEmpty) {
          tokens.add(
            DetailMetaTextToken(entry, l10n.spotlightAlbumsCount(albums.length)),
          );
        }
        if (tracks.isNotEmpty) {
          tokens.add(DetailMetaTextToken(entry, l10n.trackCount(tracks.length)));
        }
        final total = totalRuntimeLabel(tracks);
        if (total != null) {
          tokens.add(DetailMetaTextToken(entry, total));
        }
        return;
      }
    }

    if (item.type == 'Series') {
      final count = item.childCount;
      if (count != null) {
        tokens.add(DetailMetaTextToken(entry, l10n.seasonCount(count)));
      }
      return;
    }

    if (profile.includeSeasonEpisodeCount && item.type == 'Season') {
      final epCount = episodes.isNotEmpty
          ? episodes.length
          : (item.childCount ?? 0);
      if (epCount > 0) {
        tokens.add(DetailMetaTextToken(entry, l10n.episodeCount(epCount)));
      }
    }

    if (profile.episodeCodeStyle != DetailEpisodeCodeStyle.none &&
        item.type == 'Episode') {
      final s = item.parentIndexNumber;
      final e = item.indexNumber;
      if (s != null && e != null) {
        final code = switch (profile.episodeCodeStyle) {
          DetailEpisodeCodeStyle.compact => 'S$s:E$e',
          DetailEpisodeCodeStyle.localized => l10n.seasonEpisodeLabel(s, e),
          DetailEpisodeCodeStyle.none => '',
        };
        if (code.isNotEmpty) {
          tokens.add(DetailMetaTextToken(entry, code));
        }
      }
    }

    final runtime = detailRuntimeForItem(
      item,
      selectedMediaSource,
      episodes: profile.includeEpisodesInRuntime ? episodes : const [],
    );
    if (runtime == null) return;

    final label = profile.keepZeroMinutesInRuntime
        ? _formatRuntimeWithZeroMinutes(runtime)
        : formatRuntimeShort(runtime);
    tokens.add(
      DetailMetaRuntimeToken(
        entry,
        label,
        showIcon: profile.includeRuntimeIcon,
      ),
    );

    if (profile.usePlaybackEndsAt) {
      // A title not in the library has no file to finish.
      if (isSeerrOnly) return;
      final ends = formatPlaybackEndsAt(
        context,
        position: item.playbackPosition ?? Duration.zero,
        duration: runtime,
        use24Hour: use24Hour,
      );
      if (ends.isNotEmpty) {
        tokens.add(DetailMetaTextToken(entry, ends));
      }
    } else {
      final end = detailEndsAt(
        item,
        runtime,
        use24Hour: use24Hour,
        episodes: profile.includeEpisodesInRuntime ? episodes : const [],
      );
      tokens.add(DetailMetaTextToken(entry, l10n.endsAt(end)));
    }
  }

  static String _formatRuntimeWithZeroMinutes(Duration runtime) {
    final h = runtime.inHours;
    final m = runtime.inMinutes.remainder(60);
    return h > 0 ? '${h}h ${m}m' : '${m}m';
  }

  /// `"2001–2003"` from the titles' years, one year when they agree, or null.
  static String? yearSpan(List<AggregatedItem> items) {
    final years = [for (final i in items) ?i.productionYear];
    if (years.isEmpty) return null;
    years.sort();
    return years.first == years.last
        ? '${years.first}'
        : '${years.first}\u2013${years.last}';
  }

  /// Total runtime of [items] in short form (`"1h 14m"`), or null when zero.
  static String? totalRuntimeLabel(Iterable<AggregatedItem> items) {
    var total = Duration.zero;
    for (final item in items) {
      if (item.runtime != null) total += item.runtime!;
    }
    return total > Duration.zero ? formatRuntimeShort(total) : null;
  }

  /// Renders the shared Modern/Spotlight `SeparatedWrap` metadata row from
  /// resolved [DetailMetaToken]s.
  static Widget buildSeparatedRow({
    required BuildContext context,
    required AggregatedItem item,
    required ItemDetailViewModel viewModel,
    required UserPreferences prefs,
    required DetailMetadataProfile profile,
    Map<String, dynamic>? selectedMediaSource,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final muted = AppColorScheme.onBackground.withValues(alpha: 0.75);
    final style = textTheme.bodyMedium?.copyWith(color: muted);

    final tokens = resolve(
      context: context,
      item: item,
      prefs: prefs,
      profile: profile,
      selectedMediaSource: selectedMediaSource,
      episodes: viewModel.episodes,
      upcomingEpisode: viewModel.upcomingEpisode,
      seerrStatus: seerrItemStatus(viewModel),
    );

    final pieces = <Widget>[];
    for (final token in tokens) {
      switch (token) {
        case DetailMetaTextToken(:final text):
          pieces.add(Text(text, style: style));
        case DetailMetaBadgeToken(:final label):
          pieces.add(Text(label, style: style));
        case DetailMetaRuntimeToken(:final label, :final showIcon):
          if (showIcon) {
            pieces.add(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.schedule, size: 14, color: muted),
                  const SizedBox(width: 4),
                  Text(label, style: style),
                ],
              ),
            );
          } else {
            pieces.add(Text(label, style: style));
          }
        case DetailMetaStatusToken(:final status):
          pieces.add(SeriesStatusPill(status: status));
        case DetailMetaUpcomingToken(:final info):
          pieces.add(UpcomingEpisodeBadge(text: info.format(context)));
        case DetailMetaSeerrToken(:final state, :final onlyNoteworthy):
          pieces.add(
            SeerrStatusPills(state: state, onlyNoteworthy: onlyNoteworthy),
          );
      }
    }

    if (pieces.isEmpty) return const SizedBox.shrink();

    return SeparatedWrap(
      separator: Text('\u00b7', style: style),
      spacing: 8,
      runSpacing: 6,
      children: pieces,
    );
  }
}
