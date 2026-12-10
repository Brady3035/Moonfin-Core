part of '../item_detail_screen.dart';

class _EpisodeProgressBar extends StatelessWidget {
  final double percentage;

  const _EpisodeProgressBar({required this.percentage});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: LinearProgressIndicator(
        value: percentage / 100.0,
        minHeight: 3,
        backgroundColor: Colors.black38,
        valueColor: AlwaysStoppedAnimation<Color>(AppColorScheme.accent),
      ),
    );
  }
}

/// The request slot for one quality track: Request or Request More, and
/// nothing when there is nothing left to ask for on that track.
DetailActionItem? _seerrRequestAction(
  BuildContext context,
  SeerrMediaDetailViewModel? seerr,
  AppLocalizations l10n, {
  required DetailActionId id,
  required bool is4k,
  bool qualityToggle = false,
  bool isPrimary = false,
  FocusNode? focusNode,
  bool autofocus = false,
}) {
  if (seerr == null) return null;
  // A series counts as continuing until it has settled. An unknown status
  // stays false, so a lookup that found nothing never opens the button.
  final status = (seerr.state.tv?.status ?? '').toLowerCase();
  final isContinuing =
      status.isNotEmpty && status != 'ended' && status != 'canceled';
  final quality = seerr.state.quality(is4k: is4k);
  // The same set the request sheet reads to decide which seasons it may offer.
  final hasUnrequestedSeasons =
      seerr.state.isTv &&
      seerrSeasonNumbersOf(
        seerr.state.tv?.seasons ?? const [],
        seerr.state.numberOfSeasons ?? 0,
      ).any((s) => !quality.unavailableOrRequestedSeasons.contains(s));
  final action = seerrRequestActionFor(
    quality,
    l10n,
    allowed: is4k ? seerr.canRequest4k : seerr.canRequest,
    isTv: seerr.state.isTv,
    isContinuing: isContinuing,
    hasUnrequestedSeasons: hasUnrequestedSeasons,
  );
  if (action.kind != SeerrRequestActionKind.request) return null;
  return DetailActionItem(
    id: id,
    label: action.label,
    icon: Icons.add,
    isPrimary: isPrimary,
    focusNode: focusNode,
    autofocus: autofocus,
    onPressed: () => showSeerrRequestDialog(
      context: context,
      vm: seerr,
      is4k: is4k,
      qualityToggle: qualityToggle,
      isContinuing: isContinuing,
    ),
  );
}

/// Takes this track's open request back. Rides in the same arrangement slot
/// as the track's request button, so an open request on a partially available
/// series shows Request More and Cancel Request side by side.
DetailActionItem? _seerrCancelAction(
  BuildContext context,
  SeerrMediaDetailViewModel? seerr,
  AppLocalizations l10n, {
  required DetailActionId id,
  required bool is4k,
  bool isPrimary = false,
  FocusNode? focusNode,
  bool autofocus = false,
}) {
  if (seerr == null) return null;
  final label = seerrCancelLabelFor(seerr.state.quality(is4k: is4k), l10n);
  if (label == null) return null;
  return DetailActionItem(
    id: id,
    label: label,
    icon: Icons.close,
    isPrimary: isPrimary,
    focusNode: focusNode,
    autofocus: autofocus,
    onPressed: () =>
        showSeerrCancelRequestDialog(context: context, vm: seerr, is4k: is4k),
  );
}
