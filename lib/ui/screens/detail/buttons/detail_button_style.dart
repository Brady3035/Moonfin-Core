part of '../item_detail_screen.dart';

/// Visual face drawn for buttons in a [DetailActionBar].
enum DetailButtonFaceKind {
  /// Classic square icon tile with label underneath.
  classicTile,

  /// High-contrast Play pill plus circular secondary icon buttons.
  modernPill,

  /// Frost toolbar: white Play pill and bare icons with floating hover/focus
  /// labels.
  frostedCircle,

  /// Nouveau cinematic action bar with playback progress pill.
  nouveauProgress,

  /// Marquee ticket Play button plus square secondary icon buttons.
  marqueeTicket,
}

/// How buttons past the visible cap are revealed.
enum DetailOverflowMode {
  /// Inline More/Less button that expands a second row beneath the bar.
  inlineExpand,

  /// Ellipsis button that opens a popup menu of remaining actions.
  popupMenu,
}

/// Immutable presentation config for [DetailActionBar], replacing the old
/// boolean flags on `DetailActionButtons`.
class DetailButtonStyle {
  final DetailButtonFaceKind faceKind;
  final DetailOverflowMode overflowMode;

  /// When true, the primary Play button spans the full row width (portrait or
  /// narrow column) rather than sitting inline with the secondary buttons.
  final bool fullWidthPrimary;

  /// When true, the row is centered under a centered title rather than aligned
  /// to the leading edge.
  final bool centerRow;

  /// When true, a focused modern circle keeps its resting size and shows its
  /// label underneath instead of expanding horizontally.
  final bool labelsUnderCircles;

  /// When true, the user's "All" (`-1`) button-limit preference still folds
  /// excess actions into overflow rather than scrolling horizontally.
  final bool capsAll;

  /// Leaves Audio, Subtitles, and Version out of the bar when the style offers
  /// them through [DetailActionController.trackChoices] instead.
  final bool omitTrackButtons;

  /// Leaves Seerr download bars out of the bar when the style draws its own.
  final bool omitDownloads;

  /// Ticket stub text shown on the primary button when [isMarquee] is true.
  final String? marqueeStub;

  const DetailButtonStyle({
    this.faceKind = DetailButtonFaceKind.classicTile,
    this.overflowMode = DetailOverflowMode.inlineExpand,
    this.fullWidthPrimary = false,
    this.centerRow = false,
    this.labelsUnderCircles = false,
    this.capsAll = false,
    this.omitTrackButtons = false,
    this.omitDownloads = false,
    this.marqueeStub,
  });

  /// Classic square tiles, centered, inline expand.
  static const DetailButtonStyle classicTile = DetailButtonStyle();

  /// Modern landscape row: inline Play pill + expanding secondary circles.
  static const DetailButtonStyle modernLandscape = DetailButtonStyle(
    faceKind: DetailButtonFaceKind.modernPill,
  );

  /// Modern portrait row: full-width Play pill over secondary tiles.
  static const DetailButtonStyle modernPortrait = DetailButtonStyle(
    faceKind: DetailButtonFaceKind.modernPill,
    fullWidthPrimary: true,
  );

  /// Modern preset parameterized by layout orientation.
  factory DetailButtonStyle.modern({
    bool fullWidthPrimary = false,
    bool labelsUnderCircles = false,
  }) => DetailButtonStyle(
    faceKind: DetailButtonFaceKind.modernPill,
    fullWidthPrimary: fullWidthPrimary,
    labelsUnderCircles: labelsUnderCircles,
  );

  /// Minimalist preset.
  factory DetailButtonStyle.minimalist({
    required bool landscape,
    required bool overflowAsMenu,
  }) => DetailButtonStyle(
    faceKind: DetailButtonFaceKind.modernPill,
    fullWidthPrimary: !landscape,
    overflowMode: overflowAsMenu
        ? DetailOverflowMode.popupMenu
        : DetailOverflowMode.inlineExpand,
  );

  /// Spotlight preset.
  factory DetailButtonStyle.spotlight({
    required bool landscape,
    required bool overflowAsMenu,
  }) => DetailButtonStyle(
    faceKind: DetailButtonFaceKind.modernPill,
    fullWidthPrimary: !landscape,
    overflowMode: overflowAsMenu
        ? DetailOverflowMode.popupMenu
        : DetailOverflowMode.inlineExpand,
  );

  /// Frost toolbar preset.
  factory DetailButtonStyle.frost({required bool compact}) => DetailButtonStyle(
    faceKind: DetailButtonFaceKind.frostedCircle,
    overflowMode: DetailOverflowMode.popupMenu,
    fullWidthPrimary: compact,
    centerRow: true,
    capsAll: true,
    omitTrackButtons: true,
  );

  /// Marquee ticket strip preset.
  factory DetailButtonStyle.marquee({String? stub}) => DetailButtonStyle(
    faceKind: DetailButtonFaceKind.marqueeTicket,
    overflowMode: DetailOverflowMode.popupMenu,
    omitDownloads: true,
    marqueeStub: stub,
  );

  /// Nouveau cinematic preset.
  factory DetailButtonStyle.nouveau({bool fullWidthPrimary = false}) =>
      DetailButtonStyle(
        faceKind: DetailButtonFaceKind.nouveauProgress,
        fullWidthPrimary: fullWidthPrimary,
      );

  /// Premiere preset.
  factory DetailButtonStyle.premiere({
    required bool landscape,
    required bool kidsMode,
  }) => DetailButtonStyle(
    faceKind: DetailButtonFaceKind.modernPill,
    overflowMode: kidsMode
        ? DetailOverflowMode.inlineExpand
        : DetailOverflowMode.popupMenu,
    fullWidthPrimary: !landscape,
    centerRow: true,
    omitTrackButtons: true,
    omitDownloads: true,
    labelsUnderCircles: landscape,
  );

  /// Quick Look preset.
  factory DetailButtonStyle.quickLook({required bool landscape}) =>
      DetailButtonStyle(
        faceKind: DetailButtonFaceKind.modernPill,
        overflowMode: DetailOverflowMode.popupMenu,
        fullWidthPrimary: !landscape,
        capsAll: true,
        omitTrackButtons: true,
        labelsUnderCircles: landscape,
      );

  /// Stage preset.
  factory DetailButtonStyle.stage({
    required bool landscape,
    required bool kidsMode,
  }) => DetailButtonStyle(
    faceKind: DetailButtonFaceKind.modernPill,
    overflowMode: kidsMode
        ? DetailOverflowMode.inlineExpand
        : DetailOverflowMode.popupMenu,
    fullWidthPrimary: true,
    capsAll: true,
    omitTrackButtons: true,
    omitDownloads: true,
    labelsUnderCircles: landscape,
  );

  bool get isModern => faceKind != DetailButtonFaceKind.classicTile;
  bool get isFrosted => faceKind == DetailButtonFaceKind.frostedCircle;
  bool get isNouveau => faceKind == DetailButtonFaceKind.nouveauProgress;
  bool get isMarquee => faceKind == DetailButtonFaceKind.marqueeTicket;
  bool get overflowAsMenu => overflowMode == DetailOverflowMode.popupMenu;

  DetailButtonStyle copyWith({
    DetailButtonFaceKind? faceKind,
    DetailOverflowMode? overflowMode,
    bool? fullWidthPrimary,
    bool? centerRow,
    bool? labelsUnderCircles,
    bool? capsAll,
    bool? omitTrackButtons,
    bool? omitDownloads,
    String? marqueeStub,
  }) => DetailButtonStyle(
    faceKind: faceKind ?? this.faceKind,
    overflowMode: overflowMode ?? this.overflowMode,
    fullWidthPrimary: fullWidthPrimary ?? this.fullWidthPrimary,
    centerRow: centerRow ?? this.centerRow,
    labelsUnderCircles: labelsUnderCircles ?? this.labelsUnderCircles,
    capsAll: capsAll ?? this.capsAll,
    omitTrackButtons: omitTrackButtons ?? this.omitTrackButtons,
    omitDownloads: omitDownloads ?? this.omitDownloads,
    marqueeStub: marqueeStub ?? this.marqueeStub,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DetailButtonStyle &&
          faceKind == other.faceKind &&
          overflowMode == other.overflowMode &&
          fullWidthPrimary == other.fullWidthPrimary &&
          centerRow == other.centerRow &&
          labelsUnderCircles == other.labelsUnderCircles &&
          capsAll == other.capsAll &&
          omitTrackButtons == other.omitTrackButtons &&
          omitDownloads == other.omitDownloads &&
          marqueeStub == other.marqueeStub;

  @override
  int get hashCode => Object.hash(
    faceKind,
    overflowMode,
    fullWidthPrimary,
    centerRow,
    labelsUnderCircles,
    capsAll,
    omitTrackButtons,
    omitDownloads,
    marqueeStub,
  );
}
