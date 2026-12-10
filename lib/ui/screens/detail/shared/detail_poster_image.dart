import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:moonfin_design/moonfin_design.dart';
import 'package:server_core/server_core.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/repositories/offline_repository.dart';
import '../../../../data/services/download_service.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../preference/user_preferences.dart';
import '../../../../util/artwork_request_size.dart';
import '../../../widgets/adaptive/sf_symbol.dart';
import '../../../widgets/bounded_network_image.dart';
import '../../../widgets/media_badge.dart';
import '../../../widgets/offline_aware_image.dart';
import '../../../widgets/seerr/seerr_image_urls.dart';
import '../detail_episode_images.dart';
import '../detail_layout_metrics.dart';

class _DownloadedBadge extends StatefulWidget {
  final String itemId;
  const _DownloadedBadge({required this.itemId});

  @override
  State<_DownloadedBadge> createState() => _DownloadedBadgeState();
}

class _DownloadedBadgeState extends State<_DownloadedBadge> {
  bool _downloaded = false;
  DownloadService? _downloadService;

  @override
  void initState() {
    super.initState();
    if (GetIt.instance.isRegistered<DownloadService>()) {
      _downloadService = GetIt.instance<DownloadService>();
      _downloadService!.addListener(_onDownloadChanged);
    }
    _check();
  }

  @override
  void dispose() {
    _downloadService?.removeListener(_onDownloadChanged);
    super.dispose();
  }

  void _onDownloadChanged() => _check();

  Future<void> _check() async {
    final repo = GetIt.instance<OfflineRepository>();
    final available = await repo.isAvailableOffline(widget.itemId);
    if (mounted && available != _downloaded) {
      setState(() => _downloaded = available);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_downloaded) return const SizedBox.shrink();
    return Positioned(
      bottom: 8,
      left: 6,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFF4CAF50),
          borderRadius: AppRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AdaptiveIcon(
              Icons.download_done,
              color: Colors.white,
              size: 12,
            ),
            const SizedBox(width: 3),
            Text(
              AppLocalizations.of(context).downloaded,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                overflow: TextOverflow.clip,
              ),
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }
}

class DetailPosterImage extends StatelessWidget {
  final AggregatedItem item;
  final ImageApi imageApi;

  /// Classic's own poster size when left out.
  final Size? size;

  const DetailPosterImage({
    super.key,
    required this.item,
    required this.imageApi,
    this.size,
  });

  @override
  Widget build(BuildContext context) {
    final posterSize = size ?? classicDetailPosterSize(context);
    final w = posterSize.width;
    final h = posterSize.height;
    final dpr = MediaQuery.devicePixelRatioOf(context);

    final posterPath = item.rawData['PosterPath'] as String?;
    if (item.primaryImageTag == null &&
        (posterPath == null || posterPath.isEmpty)) {
      return SizedBox(width: w, height: h);
    }

    return SizedBox(
      width: w,
      height: h,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: AppRadius.circular(8),
            child: OfflineAwareImage(
              imageUrl: item.primaryImageTag == null
                  ? '$seerrPosterBase$posterPath'
                  : imageApi.getPrimaryImageUrl(
                      item.id,
                      maxHeight: artworkRequestWidth(
                        h,
                        dpr,
                        ArtworkShape.poster,
                      ),
                      tag: item.primaryImageTag,
                    ),
              width: w,
              height: h,
              memCacheWidth: BoundedNetworkImage.cacheWidthFor(w, dpr),
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => SizedBox(width: w, height: h),
            ),
          ),
          if (item.isFavorite)
            Positioned(
              top: 6,
              left: 6,
              child: MediaFavoriteBadge(size: 26),
            ),
          if (item.isPlayed)
            Positioned(
              top: 6,
              right: 6,
              child: MediaWatchedBadge(size: 26),
            ),
          if ((item.playedPercentage ?? 0) > 0)
            Positioned(
              left: 6,
              right: 6,
              bottom: 6,
              child: ClipRRect(
                borderRadius: AppRadius.circular(3),
                child: LinearProgressIndicator(
                  value: item.playedPercentage! / 100.0,
                  minHeight: 6,
                  backgroundColor: Colors.black54,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColorScheme.accent,
                  ),
                ),
              ),
            ),
          _DownloadedBadge(itemId: item.id),
        ],
      ),
    );
  }
}

class EpisodeThumbnail extends StatelessWidget {
  final AggregatedItem item;
  final ImageApi imageApi;

  const EpisodeThumbnail({
    super.key,
    required this.item,
    required this.imageApi,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = !useDesktopDetailLayout(context);
    final desktopScale = detailDesktopScale();
    final w = isMobile ? 200.0 : 280.0 * desktopScale;
    final h = isMobile ? 113.0 : 158.0 * desktopScale;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final maxW = artworkRequestWidth(w, dpr, ArtworkShape.landscape);

    final seriesThumbUrl =
        GetIt.instance<UserPreferences>().get(
          UserPreferences.detailUseSeriesThumbnails,
        )
        ? resolveSeriesLandscapeThumbnailUrl(item, imageApi, maxWidth: maxW)
        : null;

    final imageUrl =
        seriesThumbUrl ??
        (item.primaryImageTag != null
            ? imageApi.getPrimaryImageUrl(
                item.id,
                maxWidth: maxW,
                tag: item.primaryImageTag,
              )
            : null);

    if (imageUrl == null) return SizedBox(width: w, height: h);

    return SizedBox(
      width: w,
      height: h,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: AppRadius.circular(8),
            child: OfflineAwareImage(
              imageUrl: imageUrl,
              width: w,
              height: h,
              memCacheWidth: BoundedNetworkImage.cacheWidthFor(w, dpr),
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => SizedBox(width: w, height: h),
            ),
          ),
          if (item.isFavorite)
            Positioned(
              top: 6,
              left: 6,
              child: MediaFavoriteBadge(size: 24),
            ),
          if (item.isPlayed)
            Positioned(
              top: 6,
              right: 6,
              child: MediaWatchedBadge(size: 24),
            ),
          if ((item.playedPercentage ?? 0) > 0)
            Positioned(
              left: 6,
              right: 6,
              bottom: 6,
              child: ClipRRect(
                borderRadius: AppRadius.circular(3),
                child: LinearProgressIndicator(
                  value: item.playedPercentage! / 100.0,
                  minHeight: 6,
                  backgroundColor: Colors.black54,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColorScheme.accent,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
