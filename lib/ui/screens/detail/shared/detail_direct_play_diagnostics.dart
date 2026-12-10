import 'package:get_it/get_it.dart';
import 'package:playback_core/playback_core.dart';
import 'package:server_core/server_core.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../preference/user_preferences.dart';
import '../../../../util/direct_play_reasons_formatter.dart';

/// Direct-play verdict and user-facing reasons for a detail file-details panel.
class DetailDirectPlayVerdict {
  final bool canDirectPlay;
  final List<DirectPlayReasonItem> reasons;

  const DetailDirectPlayVerdict({
    required this.canDirectPlay,
    required this.reasons,
  });
}

/// Shared direct-play + client Dolby Vision transcode diagnostics for detail
/// screens (Modern, Spotlight, Marquee, Nouveau).
abstract final class DetailDirectPlayDiagnostics {
  /// Evaluates whether [source] can direct play on the current client and
  /// formats the transcode reason list when it cannot.
  static DetailDirectPlayVerdict evaluate({
    required PlaybackMediaSource source,
    required Map<String, dynamic>? rawMediaSource,
    required List<Map<String, dynamic>> fallbackStreams,
    required UserPreferences prefs,
    required AppLocalizations l10n,
    Map<String, dynamic>? deviceProfile,
    int? selectedAudioIndex,
    int? selectedSubtitleIndex,
    int? maxStreamingBitrate,
  }) {
    final mediaStreams =
        source.mediaStreams.isNotEmpty ? source.mediaStreams : fallbackStreams;
    final clientDvReason = checkClientDolbyVisionTranscodeReason(
      mediaStreams,
      prefs,
    );
    final canDirectPlay = source.supportsDirectPlay && clientDvReason == null;
    if (canDirectPlay) {
      return const DetailDirectPlayVerdict(
        canDirectPlay: true,
        reasons: <DirectPlayReasonItem>[],
      );
    }

    final resolvedProfile =
        deviceProfile ??
        (GetIt.instance.isRegistered<PlaybackManager>()
            ? GetIt.instance<PlaybackManager>().backend?.getDeviceProfile()
            : null);
    final resolvedBitrate =
        maxStreamingBitrate ??
        (resolvedProfile?['MaxStreamingBitrate'] as num?)?.toInt();

    final reasons = buildDirectPlayReasonItems(
      serverReasons: source.transcodingReasons,
      mediaSource: <String, dynamic>{
        'Container': source.container ?? rawMediaSource?['Container'],
        'Bitrate': source.bitrate ?? rawMediaSource?['Bitrate'],
        'MediaStreams': mediaStreams,
      },
      deviceProfile: resolvedProfile,
      prefs: prefs,
      l10n: l10n,
      selectedAudioIndex: selectedAudioIndex,
      selectedSubtitleIndex: selectedSubtitleIndex,
      maxStreamingBitrate: resolvedBitrate,
    );

    return DetailDirectPlayVerdict(canDirectPlay: false, reasons: reasons);
  }
}
