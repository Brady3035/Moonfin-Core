import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/viewmodels/item_detail_view_model.dart';
import '../../../../preference/detail_metadata_layout.dart';
import '../../../../preference/seerr_preferences.dart';
import '../../../../preference/user_preferences.dart';
import '../../../widgets/seerr/seerr_item_status.dart';
import '../../../widgets/seerr/seerr_status_pill.dart';
import '../../../widgets/status_pill.dart';
import '../item_detail_screen.dart';
import '../upcoming_episode_badge.dart';
import 'marquee_layout.dart';
import 'marquee_theme.dart';

/// Whether [entry] draws as a pill rather than as text.
bool marqueeInfoIsPill(DetailMetadataItem entry) => switch (entry) {
  DetailMetadataItem.status ||
  DetailMetadataItem.seerrAvailability ||
  DetailMetadataItem.upcomingEpisodeDate => true,
  _ => false,
};

/// The user's info line entries split into text first and pills after, each
/// group in the user's order.
({List<DetailMetadataItem> text, List<DetailMetadataItem> pills})
marqueeInfoGroups(Iterable<DetailMetadataItem> ordered) => (
  text: [
    for (final e in ordered)
      if (!marqueeInfoIsPill(e)) e,
  ],
  pills: [
    for (final e in ordered)
      if (marqueeInfoIsPill(e)) e,
  ],
);

/// Which of the info line's entries a [MarqueeInfoLine] draws.
enum MarqueeInfoParts { all, text, pills }

/// The info line under the title: the text entries joined by "·", then the
/// pills side by side. On the phone the pills go on a second line.
class MarqueeInfoLine extends StatelessWidget {
  final AggregatedItem item;
  final ItemDetailViewModel vm;

  /// The version picked for [item], whose runtime the line shows.
  final String? selectedMediaSourceId;
  final MarqueeMetrics metrics;

  /// A show's Series tab draws its pills after the Seasons title, and a
  /// title not in the library beside the strip.
  final MarqueeInfoParts parts;

  /// Room after the pills, only when there are some (pills only).
  final double endGap;

  const MarqueeInfoLine({
    super.key,
    required this.item,
    required this.vm,
    this.selectedMediaSourceId,
    required this.metrics,
    this.parts = MarqueeInfoParts.all,
    this.endGap = 0,
  });

  @override
  Widget build(BuildContext context) {
    final prefs = GetIt.instance<UserPreferences>();
    final ordered = DetailMetadataResolver.orderedVisible(prefs);
    final groups = marqueeInfoGroups(ordered);

    final seerrState =
        vm.isSeerrOnly && GetIt.instance<SeerrPreferences>().showRequestStatus
        ? vm.seerr?.state
        : seerrItemStatus(vm);

    final resolved = DetailMetadataResolver.resolve(
      context: context,
      item: item,
      prefs: prefs,
      profile: DetailMetadataProfile.marquee,
      selectedMediaSource: selectedMediaSourceForItem(
        item,
        selectedMediaSourceId,
      ),
      upcomingEpisode: vm.upcomingEpisode,
      seerrStatus: seerrState,
      isSeerrOnly: vm.isSeerrOnly,
      collectionItems: vm.collectionItems,
      missingCollectionItems: vm.missingCollectionItems,
      tracks: vm.tracks,
      albums: vm.albums,
    );

    final textSet = groups.text.toSet();
    final pillSet = groups.pills.toSet();
    final texts = parts == MarqueeInfoParts.pills
        ? const <String>[]
        : [
            for (final token in resolved)
              if (textSet.contains(token.source))
                switch (token) {
                  DetailMetaTextToken(:final text) => text,
                  DetailMetaRuntimeToken(:final label) => label,
                  _ => '',
                },
          ].where((t) => t.isNotEmpty).toList();
    final pills = parts == MarqueeInfoParts.text
        ? const <Widget>[]
        : [
            for (final token in resolved)
              if (pillSet.contains(token.source))
                ?_pillFor(token, context),
          ];
    if (texts.isEmpty && pills.isEmpty) return const SizedBox.shrink();
    final m = metrics;
    if (parts == MarqueeInfoParts.pills) {
      return Padding(
        padding: EdgeInsetsDirectional.only(end: endGap),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8 * m.scale,
          runSpacing: 4,
          children: pills,
        ),
      );
    }

    final style = TextStyle(
      fontSize: m.infoFont,
      fontWeight: FontWeight.w600,
      color: MarqueeTheme.muted,
    );
    final line = texts.isEmpty
        ? null
        : Text(
            texts.join(' · '),
            maxLines: m.isPhone ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            textAlign: m.isPhone ? TextAlign.center : TextAlign.start,
            style: style,
          );
    if (m.isPhone) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          ?line,
          if (pills.isNotEmpty)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: pills,
            ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8 * m.scale,
      children: [
        if (line != null) Flexible(child: line),
        ...pills,
      ],
    );
  }

  Widget? _pillFor(DetailMetaToken token, BuildContext context) =>
      switch (token) {
        DetailMetaStatusToken(:final status) => SeriesStatusPill(
          status: status,
          fontSize: StatusPill.size * metrics.scale,
        ),
        DetailMetaSeerrToken(:final state, :final onlyNoteworthy) =>
          SeerrStatusPills(
            state: state,
            onlyNoteworthy: onlyNoteworthy,
            fontSize: StatusPill.size * metrics.scale,
          ),
        DetailMetaUpcomingToken(:final info) => UpcomingEpisodeBadge(
          text: info.format(context),
          fontSize: StatusPill.size * metrics.scale,
        ),
        _ => null,
      };
}

/// "2001–2003" from the titles' years, one year when they agree, null with
/// none.
String? marqueeYearSpan(List<AggregatedItem> items) {
  final years = [for (final i in items) ?i.productionYear];
  if (years.isEmpty) return null;
  years.sort();
  return years.first == years.last
      ? '${years.first}'
      : '${years.first}–${years.last}';
}

