import 'package:flutter/material.dart';
import 'package:server_core/server_core.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../preference/user_preferences.dart';
import '../../../../util/original_title.dart';
import '../../../widgets/logo_view.dart';

/// Resolved logo identity for a detail screen header.
class DetailResolvedLogo {
  final String itemId;
  final String tag;

  const DetailResolvedLogo({required this.itemId, required this.tag});

  String imageUrl(ImageApi imageApi, {required int maxWidth}) =>
      imageApi.getLogoImageUrl(itemId, maxWidth: maxWidth, tag: tag);
}

/// Shared logo / title / original-title resolution and rendering across detail
/// screen styles.
class DetailTitleHeader extends StatelessWidget {
  final AggregatedItem item;
  final UserPreferences prefs;
  final ImageApi imageApi;
  final bool showLogo;

  /// When true, episodes (and seasons when [includeSeasonInFallback] is true)
  /// fall back to [AggregatedItem.seriesLogoImageTag] (or
  /// [fallbackSeriesLogoTag]).
  final bool allowSeriesFallback;
  final bool includeSeasonInFallback;
  final String? fallbackSeriesLogoTag;

  /// Optional explicit title override (for example `item.seriesName` on
  /// Episode/Season headers). When omitted, uses [item.name].
  final String? title;

  /// Item passed to [detailHeading] / [detailOriginalTitleLine]. Defaults to
  /// [item].
  final AggregatedItem? titleItem;

  final double logoMaxWidth;
  final double logoMaxHeight;
  final int logoFetchMaxWidth;

  /// When non-null, wraps the [LogoView] in a fixed-height box aligned with
  /// [logoAlignment] so content below doesn't shift while the logo loads.
  final double? fixedLogoBoxHeight;
  final AlignmentGeometry logoAlignment;

  final TextStyle? titleStyle;
  final TextAlign? textAlign;
  final int maxLines;
  final bool uppercase;
  final List<Widget> trailing;

  final bool showOriginalTitle;
  final double originalTitleSpacing;
  final double originalTitleFontSize;
  final TextAlign originalTitleAlign;
  final Color? originalTitleColor;
  final List<Shadow>? originalTitleShadows;
  final CrossAxisAlignment crossAxisAlignment;
  final Widget? below;

  const DetailTitleHeader({
    super.key,
    required this.item,
    required this.prefs,
    required this.imageApi,
    required this.showLogo,
    this.allowSeriesFallback = true,
    this.includeSeasonInFallback = true,
    this.fallbackSeriesLogoTag,
    this.title,
    this.titleItem,
    required this.logoMaxWidth,
    required this.logoMaxHeight,
    this.logoFetchMaxWidth = 700,
    this.fixedLogoBoxHeight,
    this.logoAlignment = Alignment.bottomLeft,
    this.titleStyle,
    this.textAlign,
    this.maxLines = 2,
    this.uppercase = false,
    this.trailing = const [],
    this.showOriginalTitle = true,
    this.originalTitleSpacing = 4,
    this.originalTitleFontSize = 14,
    this.originalTitleAlign = TextAlign.start,
    this.originalTitleColor,
    this.originalTitleShadows,
    this.crossAxisAlignment = CrossAxisAlignment.start,
    this.below,
  });

  /// Resolves the logo item ID and tag for [item], optionally falling back to
  /// its series logo for Episode/Season items.
  static DetailResolvedLogo? resolveLogo(
    AggregatedItem item, {
    required bool showLogo,
    bool allowSeriesFallback = true,
    bool includeSeasonInFallback = true,
    String? fallbackSeriesLogoTag,
  }) {
    if (!showLogo) return null;
    if (item.logoImageTag != null) {
      return DetailResolvedLogo(itemId: item.id, tag: item.logoImageTag!);
    }
    if (!allowSeriesFallback) return null;
    final isPartOfShow =
        item.type == 'Episode' ||
        (includeSeasonInFallback && item.type == 'Season');
    if (!isPartOfShow) return null;
    final seriesTag = item.seriesLogoImageTag ?? fallbackSeriesLogoTag;
    final seriesId = item.seriesId;
    if (seriesTag == null || seriesId == null || seriesId.isEmpty) return null;
    return DetailResolvedLogo(itemId: seriesId, tag: seriesTag);
  }

  @override
  Widget build(BuildContext context) {
    final resolved = resolveLogo(
      item,
      showLogo: showLogo,
      allowSeriesFallback: allowSeriesFallback,
      includeSeasonInFallback: includeSeasonInFallback,
      fallbackSeriesLogoTag: fallbackSeriesLogoTag,
    );
    final hasLogo = resolved != null;
    final effectiveTitleItem = titleItem ?? item;
    final origSubtitle = showOriginalTitle
        ? detailOriginalTitleLine(
            prefs,
            effectiveTitleItem,
            title: title,
            hasLogo: hasLogo,
          )
        : null;

    Widget mark;
    if (hasLogo) {
      final logo = LogoView(
        imageUrl: resolved.imageUrl(imageApi, maxWidth: logoFetchMaxWidth),
        maxWidth: logoMaxWidth,
        maxHeight: logoMaxHeight,
      );
      mark = trailing.isEmpty
          ? logo
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [logo, ...trailing],
            );
      if (fixedLogoBoxHeight != null) {
        mark = SizedBox(
          height: fixedLogoBoxHeight,
          child: Align(alignment: logoAlignment, child: mark),
        );
      }
    } else {
      final heading = detailHeading(prefs, effectiveTitleItem, title: title);
      final text = Text(
        uppercase ? heading.toUpperCase() : heading,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: titleStyle,
      );
      mark = trailing.isEmpty
          ? text
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [Flexible(child: text), ...trailing],
            );
    }

    if (origSubtitle == null && below == null) return mark;
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        if (origSubtitle != null) ...[
          SizedBox(height: originalTitleSpacing),
          OriginalTitleSubtitle(
            text: origSubtitle,
            color: originalTitleColor,
            fontSize: originalTitleFontSize,
            textAlign: originalTitleAlign,
            shadows: originalTitleShadows,
          ),
        ],
        ?below,
      ],
    );
  }
}
