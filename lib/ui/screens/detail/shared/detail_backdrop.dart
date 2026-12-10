import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:moonfin_design/moonfin_design.dart';

import '../../../../preference/user_preferences.dart';
import '../../../widgets/bounded_network_image.dart';
import '../../../widgets/fullscreen_backdrop_switcher.dart';
import '../../../widgets/offline_aware_image.dart';
import '../detail_layout_metrics.dart';

/// How [DetailBackdrop] renders its background artwork layer.
enum DetailBackdropBlurMode {
  /// Renders via [FullscreenBackdropSwitcher] with [BoundedNetworkImage] and
  /// Gaussian blur when [UserPreferences.detailsBackgroundBlurAmount] > 0.
  gaussianBlur,

  /// Renders crisp artwork (via [FullscreenBackdropSwitcher] or
  /// [OfflineAwareImage]) and leaves darkening to [DetailBackdrop.overlays].
  scrimOnly,
}

/// Shared detail-screen backdrop wrapper handling `detailsBackdropEnabled`,
/// [ValueListenableBuilder], [DetailBackdropFit], [FullscreenBackdropSwitcher]
/// vs [OfflineAwareImage], optional Gaussian blur, and per-style scrim layers.
class DetailBackdrop extends StatelessWidget {
  final UserPreferences prefs;
  final Color baseColor;

  /// Reactive backdrop URL (preferred when provided).
  final ValueListenable<String?>? backdropUrlListenable;

  /// Static or fallback backdrop URL used when [backdropUrlListenable] is null
  /// or currently holds null.
  final String? fallbackUrl;

  final DetailBackdropBlurMode blurMode;
  final bool applyBackdropFit;
  final bool useOfflineAwareImage;
  final Alignment alignment;
  final Duration transitionDuration;
  final Duration? fadeInDuration;

  /// Blur sigma used in [DetailBackdropBlurMode.gaussianBlur] when blur > 0.
  /// Defaults to `GlassSettings.capSigma(blurAmount(prefs))`.
  final double? blurSigmaOverride;

  /// When true, keeps [FullscreenBackdropSwitcher] mounted even when no URL is
  /// active so a subsequent null-to-URL transition cross-fades in via
  /// `didUpdateWidget` instead of popping in on mount.
  final bool keepSwitcherMounted;

  /// Optional widget rendered directly above the image only when an image URL
  /// is active (e.g. Modern's Person portrait [BackdropFilter] blur + scrim).
  final List<Widget> imageOverlays;

  /// Style-specific gradient/scrim layers always rendered above the backdrop.
  final List<Widget> overlays;

  const DetailBackdrop({
    super.key,
    required this.prefs,
    required this.baseColor,
    this.backdropUrlListenable,
    this.fallbackUrl,
    this.blurMode = DetailBackdropBlurMode.scrimOnly,
    this.applyBackdropFit = true,
    this.useOfflineAwareImage = false,
    this.alignment = Alignment.center,
    this.transitionDuration = const Duration(milliseconds: 350),
    this.fadeInDuration,
    this.blurSigmaOverride,
    this.keepSwitcherMounted = false,
    this.imageOverlays = const [],
    this.overlays = const [],
  });

  /// Clamped backdrop blur/dimming preference (0..25).
  static double blurAmount(UserPreferences prefs) => prefs
      .get(UserPreferences.detailsBackgroundBlurAmount)
      .toDouble()
      .clamp(0.0, 25.0);

  Widget _buildStack(String? resolvedUrl) {
    final showImage = prefs.get(UserPreferences.detailsBackdropEnabled);
    final activeUrl =
        showImage && resolvedUrl != null && resolvedUrl.isNotEmpty
            ? resolvedUrl
            : null;

    Widget? imageLayer;
    if (activeUrl != null || (!useOfflineAwareImage && keepSwitcherMounted)) {
      final Widget rawImage;
      if (useOfflineAwareImage) {
        rawImage = OfflineAwareImage(
          imageUrl: activeUrl!,
          fit: BoxFit.cover,
          alignment: alignment,
          fadeInDuration: fadeInDuration ?? Duration.zero,
          sourceAspectRatio: 16 / 9,
          maxDecodeWidth: ArtworkDecode.maxSourceWidth,
          priority: ImageFetchPriority.high,
          errorWidget: (context, url, error) => const SizedBox.shrink(),
        );
      } else {
        final amount = blurAmount(prefs);
        final useBlur =
            blurMode == DetailBackdropBlurMode.gaussianBlur &&
            GlassSettings.blursBackdrop &&
            amount > 0;
        final sigma = blurSigmaOverride ?? GlassSettings.capSigma(amount);
        rawImage = FullscreenBackdropSwitcher(
          imageUrl: activeUrl,
          duration: transitionDuration,
          alignment: alignment,
          fadeInDuration: fadeInDuration ?? Duration.zero,
          imageBuilder: useBlur
              ? (imageUrl) => BoundedNetworkImage(
                    imageUrl: imageUrl,
                    alignment: alignment,
                    sourceAspectRatio: 16 / 9,
                    maxWidth: ArtworkDecode.maxSourceWidth,
                    blurSigma: sigma,
                    priority: ImageFetchPriority.high,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  )
              : null,
        );
      }
      imageLayer = applyBackdropFit
          ? DetailBackdropFit(prefs: prefs, child: rawImage)
          : rawImage;
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: baseColor),
        ?imageLayer,
        if (activeUrl != null) ...imageOverlays,
        ...overlays,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final listenable = backdropUrlListenable;
    if (listenable == null) {
      return RepaintBoundary(child: _buildStack(fallbackUrl));
    }
    return RepaintBoundary(
      child: ValueListenableBuilder<String?>(
        valueListenable: listenable,
        builder: (context, value, _) => _buildStack(value ?? fallbackUrl),
      ),
    );
  }
}
