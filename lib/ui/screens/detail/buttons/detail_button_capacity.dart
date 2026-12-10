part of '../item_detail_screen.dart';

/// Pure layout-capacity and cap-resolution helpers for detail action rows.
///
/// Kept free of widget/state dependencies so capacity math is tested directly
/// and shared across every detail style.
abstract final class DetailButtonCapacity {
  /// Focused width floor (at 1.0x UI scale) for an expanded modern circle
  /// button.
  static const double modernFocusedFloor = 200.0;

  /// Resolves the `maxVisibleButtonsOverride` for a detail style given the
  /// user's [prefLimit] (`UserPreferences.detailButtonsMaxVisible`: `0` = Auto,
  /// `-1` = Unlimited, `> 0` = user-chosen secondary count).
  ///
  /// - [autoCap]: cap used when [prefLimit] is `0` (Auto), or `null` to let
  ///   `DetailActionButtons` compute its own default.
  /// - [hardCap]: when true, a positive [prefLimit] is clamped to [autoCap]
  ///   and `-1` (Unlimited) still falls back to [autoCap] (used by Frost,
  ///   QuickLook, Marquee, and narrow Stage).
  /// - [compactAdjustment]: subtracted from the resolved count when non-null
  ///   (Marquee's compact row shows one extra button for the same count).
  static int? resolveMaxVisible({
    required int prefLimit,
    int? autoCap,
    bool hardCap = false,
    int compactAdjustment = 0,
  }) {
    final int? base;
    if (hardCap) {
      assert(autoCap != null, 'hardCap requires a non-null autoCap');
      final cap = autoCap!;
      base = prefLimit > 0 && prefLimit + 1 < cap ? prefLimit + 1 : cap;
    } else if (prefLimit == -1) {
      base = null;
    } else if (prefLimit > 0) {
      base = prefLimit + 1;
    } else {
      base = autoCap;
    }
    return base == null ? null : base - compactAdjustment;
  }

  /// The widest a modern row of [buttonCount] buttons can be. Only one button
  /// holds focus and every grown button stops at the same cap, so the widest
  /// row is that cap plus the rest at rest, and Play rests wider than a
  /// circle. Counting Play grown as well describes a row that cannot happen
  /// and sends buttons to the overflow menu that had room to stay.
  static double modernRowWorstWidth(
    int buttonCount,
    double spacing,
    double playFocused, {
    double scale = 1.0,
  }) {
    final playResting = 54.0 * scale;
    final circleResting = 52.0 * scale;
    final circleFocused = modernFocusedFloor * scale;

    final circles = buttonCount - 1;
    if (circles <= 0) return playFocused;

    return circles * spacing +
        circleFocused +
        playResting +
        (circles - 1) * circleResting;
  }

  /// The count-based overflow decision, extracted pure so the Spotlight cap
  /// (Play + 3 secondaries + ellipsis, strictly) is pinned by tests.
  ///
  /// [totalButtons] counts every button including the primary Play slot.
  /// On the modern mobile layout the full-width primary sits on its own row,
  /// so it neither occupies a visible slot nor counts toward the split. In
  /// [overflowAsMenu] (Spotlight) mode overflow triggers as soon as one more
  /// button exists than the visible slots hold, even when the ellipsis menu
  /// would hold a single action. Otherwise a row exactly at the cap stays
  /// inline.
  static ({int visibleCount, bool needsOverflow}) countSplit({
    required int totalButtons,
    required int maxVisible,
    required bool isModernMobile,
    required bool overflowAsMenu,
    required bool countCapped,
  }) {
    final secondaryCount = isModernMobile ? totalButtons - 1 : totalButtons;
    final visibleCount = isModernMobile ? maxVisible : maxVisible - 1;
    final overflowThreshold = overflowAsMenu
        ? (isModernMobile ? visibleCount - 1 : visibleCount)
        : maxVisible;
    return (
      visibleCount: visibleCount,
      needsOverflow: countCapped && secondaryCount > overflowThreshold,
    );
  }

  /// Whether a Series or Season row puts its everyday buttons inline and only
  /// the management ones behind More. The Modern mobile layout, the
  /// menu-overflow (Spotlight) mode, a button count the user picked and an
  /// order the user arranged all use the count split instead, the same as
  /// every other type. The management split ignores the order, so a button
  /// moved to the front would still end up behind More.
  static bool usesTwoColumnLayout({
    required String? itemType,
    required bool isModernMobile,
    required bool overflowAsMenu,
    required int buttonLimit,
    required bool userArranged,
  }) =>
      (itemType == 'Series' || itemType == 'Season') &&
      !isModernMobile &&
      !overflowAsMenu &&
      buttonLimit == 0 &&
      !userArranged;

  /// How a modern row of [width] lays out the circles under a full-width
  /// Play: how many share the line, the ellipsis among them, and the gap that
  /// spreads a full line to end flush with Play's edge. The gap may close to
  /// three quarters of the usual one to fit one more circle.
  static ({int circles, double spacing}) stackedRowLayout(
    double width, {
    double scale = 1.0,
  }) {
    final slot = 52.0 * scale;
    final usual = 8.0 * scale;
    final tightest = usual * 0.75;
    // A column exactly n slots wide can land a hair under n at some scales.
    final fit = ((width + tightest) / (slot + tightest) + 1e-6).floor();
    if (fit < 2) return (circles: fit < 1 ? 1 : fit, spacing: usual);
    // A hair under the exact gap, so rounding never pushes the last circle
    // onto a line of its own.
    final spacing = (width - fit * slot) / (fit - 1) - 0.01;
    return (circles: fit, spacing: spacing);
  }

  /// How many buttons a modern row of [width] holds with Play inline and the
  /// ellipsis at the end, measured with one circle grown to its widest so
  /// moving focus along the row never wraps it.
  static int inlineRowCapacity(
    double width,
    double spacing, {
    double scale = 1.0,
  }) {
    final grown = modernFocusedFloor * scale;
    var count = 1;
    while (count < 50 &&
        modernRowWorstWidth(count + 1, spacing, grown, scale: scale) <=
            width) {
      count++;
    }
    return count;
  }
}
