import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:moonfin_design/moonfin_design.dart';

import '../../../../auth/repositories/user_repository.dart';
import '../../../../data/models/aggregated_item.dart';
import '../../../../data/services/download_service.dart';
import '../../../../data/services/plugin_sync_service.dart';
import '../../../../data/utils/merged_copies.dart';
import '../../../../data/viewmodels/item_detail_view_model.dart';
import '../../../../data/viewmodels/seerr_media_detail_view_model.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../preference/preference_constants.dart';
import '../../../../preference/seerr_preferences.dart';
import '../../../../preference/user_preferences.dart';
import '../../../../util/detail_trailer.dart';
import '../../../../util/download_utils.dart';
import '../../../../util/episode_playability.dart';
import '../../../../util/focus/dpad_keys.dart';
import '../../../../util/item_watch_state.dart';
import '../../../../util/platform_detection.dart';
import '../../../../util/signed_in_server_features.dart';
import '../../../navigation/destinations.dart';
import '../../../theme/focus_foreground.dart';
import '../../../widgets/adaptive/sf_symbol.dart';
import '../../../widgets/add_to_playlist_dialog.dart';
import '../../../widgets/focus/can_claim_initial_focus.dart';
import '../../../widgets/live_tv/incomplete_recording.dart';
import '../../../widgets/merged_copy_picker.dart';
import '../../../widgets/navigation_layout.dart';
import '../../../widgets/overlay_sheet.dart';
import '../../../widgets/seerr/seerr_cancel_request_dialog.dart';
import '../../../widgets/seerr/seerr_different_release_dialog.dart';
import '../../../widgets/seerr/seerr_item_status.dart';
import '../../../widgets/seerr/seerr_manage_requests_sheet.dart';
import '../../../widgets/seerr/seerr_report_issue_dialog.dart';
import '../../../widgets/seerr/seerr_request_action.dart';
import '../../../widgets/seerr/seerr_request_dialog.dart';
import '../../../widgets/seerr_icons.dart';
import '../../../widgets/settings/settings_panel.dart';
import '../../../widgets/silo_report_issue_dialog.dart';
import '../../../widgets/track_selector_dialog.dart';
import '../actions/detail_action_controller.dart';
import '../actions/detail_action_host.dart';
import '../detail_buttons.dart';
import '../detail_layout_metrics.dart';
import '../nouveau/hero/nouveau_action_buttons.dart';
import '../person/person_display_settings_dialog.dart';
import '../person_links_row.dart';
import '../shared/detail_media_helpers.dart';
import '../shared/detail_navigator.dart';
import '../shared/detail_overview.dart';
import 'detail_action_item.dart';
import 'detail_button_capacity.dart';
import 'detail_button_faces.dart';
import 'detail_button_style.dart';
import 'horizontal_action_row.dart';

part 'detail_overflow_menu.dart';

/// Types a personal rating can attach to. The servers store user data per
/// item, so a series, season and episode each carry their own rating with no
/// propagation between them. People, photos and playlists stay out.
const _ratableItemTypes = {
  'Movie',
  'Series',
  'Season',
  'Episode',
  'Video',
  'MusicVideo',
  'MusicAlbum',
  'MusicArtist',
  'Audio',
  'AudioBook',
  'Book',
  'BoxSet',
};

class DetailActionBar extends StatefulWidget {
  /// The actions this row draws, when its screen owns them. The screen then
  /// starts, updates and disposes it, and runs autoPlay. Null: the row makes
  /// its own from its other fields.
  final DetailActionController? controller;
  final ItemDetailViewModel viewModel;
  final String? itemId;
  final String? selectedMediaSourceId;
  final ValueChanged<String?> onSelectedMediaSourceChanged;
  final DetailButtonStyle style;
  final FocusNode? tvPlayFocusNode;
  final FocusNode? upTarget;
  final FocusNode? downTarget;
  final KeyEventResult Function(FocusNode? target)? onRequestFocus;
  final bool autoPlay;

  /// When set, caps the number of buttons shown before the rest collapse under
  /// "More", regardless of form factor. Used by layouts (e.g. Modern) that
  /// host the buttons in a narrow pane where the width-based heuristic would
  /// otherwise show too many.
  final int? maxVisibleButtonsOverride;

  /// Invoked when the right arrow is pressed on the rightmost visible button.
  /// Lets a host layout move focus out of the button cluster (e.g. into a tab
  /// rail) instead of trapping it.
  final VoidCallback? onArrowRightAtEnd;

  /// How wide the column hosting the row is. The two column layout measures
  /// its buttons against this to decide when they stop fitting on one line,
  /// which the per device count gets wrong in a column this narrow. With
  /// [DetailButtonStyle.fullWidthPrimary] or
  /// [DetailButtonStyle.overflowAsMenu] it also caps how many buttons show
  /// before the rest move behind the ellipsis.
  final double? rowMaxWidth;
  final FocusNode? actionRowRightFocusNode;
  final FocusNode? extraFirstFocusNode;
  final ValueChanged<bool>? onFocusExtra;
  final bool? actionsExpanded;
  final ValueChanged<bool>? onActionsExpandedChanged;

  /// When set, overrides the tracks played by the primary Play action and
  /// shuffle action for playlist items (e.g. honoring active sorting or filtering).
  final List<AggregatedItem>? playlistTracksOverride;

  /// Callback when the Extras action button is pressed. When non-null, an Extras
  /// button is included in the actions row.
  final VoidCallback? onExtrasPressed;

  /// Adds a Collections button to the row when set.
  final VoidCallback? onCollectionsPressed;

  /// Names that button for what it opens, when that isn't Collections.
  final String? collectionsLabel;

  const DetailActionBar({
    super.key,
    this.controller,
    required this.viewModel,
    this.itemId,
    this.selectedMediaSourceId,
    required this.onSelectedMediaSourceChanged,
    this.style = DetailButtonStyle.classicTile,
    this.tvPlayFocusNode,
    this.upTarget,
    this.downTarget,
    this.onRequestFocus,
    this.autoPlay = false,
    this.maxVisibleButtonsOverride,
    this.onArrowRightAtEnd,
    this.rowMaxWidth,
    this.actionRowRightFocusNode,
    this.extraFirstFocusNode,
    this.onFocusExtra,
    this.actionsExpanded,
    this.onActionsExpandedChanged,
    this.playlistTracksOverride,
    this.onExtrasPressed,
    this.onCollectionsPressed,
    this.collectionsLabel,
  });

  @override
  State<DetailActionBar> createState() => DetailActionBarState();
}

class DetailActionBarState extends State<DetailActionBar>
    implements DetailActionHost {
  /// Everything the buttons do; this state only draws them and moves focus.
  late DetailActionController _actions;

  /// Whether this row made [_actions] and so runs its lifecycle.
  bool get _ownsActions => widget.controller == null;

  DetailButtonStyle get _style => widget.style;

  bool _localExpanded = false;
  bool get _expanded => widget.actionsExpanded ?? _localExpanded;
  set _expanded(bool val) {
    if (widget.onActionsExpandedChanged != null) {
      widget.onActionsExpandedChanged!(val);
    } else {
      setState(() => _localExpanded = val);
    }
  }

  StreamSubscription<Object?>? _userSub;
  final FocusNode _localTvPlayFocusNode = FocusNode(
    debugLabel: 'detail_play_button',
  );
  final FocusNode _overflowMoreFocusNode = FocusNode(
    debugLabel: 'detail_more_button',
  );
  final FocusNode _overflowFirstExtraFocusNode = FocusNode(
    debugLabel: 'detail_overflow_first_extra',
  );
  final List<FocusNode> _primaryFocusNodes = [];
  final List<FocusNode> _extraFocusNodes = [];

  FocusNode _primaryFocusNode(int index) {
    if (index == 0) return _tvPlayFocusNode;
    final listIndex = index - 1;
    while (_primaryFocusNodes.length <= listIndex) {
      _primaryFocusNodes.add(
        FocusNode(debugLabel: 'primary_btn_${_primaryFocusNodes.length + 1}'),
      );
    }
    return _primaryFocusNodes[listIndex];
  }

  /// Focus nodes of the row's actions, one per action rather than per slot.
  /// An action that comes or goes (Restart once the resume point is cleared)
  /// shifts the slots after it, and a node tied to a slot would leave focus on
  /// whichever button slid under it.
  final Map<DetailActionId, FocusNode> _actionFocusNodes = {};

  /// What sits in each slot of the first and second row in the last build.
  List<DetailActionId> _rowPrimaryIds = const [];
  List<DetailActionId> _rowExtraIds = const [];

  /// The node each action was given in the last build.
  Map<DetailActionId, FocusNode> _nodeByAction = const {};

  FocusNode _actionFocusNode(DetailActionId id) => _actionFocusNodes.putIfAbsent(
    id,
    () => FocusNode(debugLabel: 'detail_action_$id'),
  );

  /// Returns the focus node for extra-row button [index], matching the same
  /// logic used when assigning focus nodes during build so index 0 always
  /// resolves to [widget.extraFirstFocusNode] when provided.
  FocusNode _extraFocusNode(int index) {
    if (index == 0 && widget.extraFirstFocusNode != null) {
      return widget.extraFirstFocusNode!;
    }
    if (index < _rowExtraIds.length) {
      return _actionFocusNode(_rowExtraIds[index]);
    }
    while (_extraFocusNodes.length <= index) {
      _extraFocusNodes.add(
        FocusNode(debugLabel: 'extra_btn_${_extraFocusNodes.length}'),
      );
    }
    return _extraFocusNodes[index];
  }

  void _focusSecondRowButton(int index, int extraCount) {
    if (extraCount <= 0) return;
    final targetIndex = index.clamp(0, extraCount - 1);
    _extraFocusNode(targetIndex).requestFocus();
  }

  /// Resolves the focus node for primary-row button [index] in a full (non-
  /// overflow) row, where the last slot shares the right-edge node.
  FocusNode _primaryNodeAt(int index, int count) {
    if (index == 0) return widget.tvPlayFocusNode ?? _primaryFocusNode(0);
    if (index == count - 1) {
      return widget.actionRowRightFocusNode ?? _primaryNodePlain(index);
    }
    return _primaryNodePlain(index);
  }

  /// Resolves the focus node for primary-row button [index] in an overflow row,
  /// where the More button owns the right-edge node separately.
  FocusNode _primaryNodePlain(int index) {
    if (index == 0) return widget.tvPlayFocusNode ?? _primaryFocusNode(0);
    if (index < _rowPrimaryIds.length) {
      return _actionFocusNode(_rowPrimaryIds[index]);
    }
    return _primaryFocusNode(index);
  }

  /// Focuses the nearest mounted button along [nodeAt], scanning from [from] by
  /// [step]. Skips slots that currently render nothing (unattached focus node),
  /// e.g. the hidden delete-download action, so the d-pad chain is never
  /// stranded on an invisible button. A node keeps its context after its
  /// button goes away, so check that the context is still mounted.
  bool _focusAdjacent(
    FocusNode Function(int) nodeAt,
    int from,
    int step,
    int count,
  ) {
    for (var i = from; i >= 0 && i < count; i += step) {
      final node = nodeAt(i);
      if (node.context?.mounted == true) {
        node.requestFocus();
        return true;
      }
    }
    return false;
  }

  void _focusFirstRowButton(int index, int primaryCount) {
    final targetIndex = index.clamp(0, primaryCount - 1);
    _primaryNodePlain(targetIndex).requestFocus();
  }

  String? _tvPlayFocusAppliedForItemId;
  String? _tvPlayFocusRetryItemId;
  bool _rowHasFocus = false;

  FocusNode get _tvPlayFocusNode =>
      widget.tvPlayFocusNode ?? _localTvPlayFocusNode;

  @override
  ItemDetailViewModel get viewModel => widget.viewModel;

  @override
  String? get itemId => widget.itemId;

  @override
  String? get selectedMediaSourceId => widget.selectedMediaSourceId;

  @override
  ValueChanged<String?> get onSelectedMediaSourceChanged =>
      widget.onSelectedMediaSourceChanged;

  @override
  List<AggregatedItem>? get playlistTracksOverride =>
      widget.playlistTracksOverride;

  /// Plays [item] as this row's Play button does, for a style that starts
  /// playback from elsewhere on the page.
  Future<void> playItem(
    BuildContext context,
    AggregatedItem item, {
    bool resume = false,
  }) => _actions.playItem(context, item, resume: resume);

  /// Shuffles [item] as this row's Shuffle button does.
  void shuffleItem(BuildContext context, AggregatedItem item) =>
      _actions.shuffleItem(context, item);

  /// See [DetailActionController.trackChoices].
  List<DetailTrackChoice> trackChoices(AppLocalizations l10n) =>
      _actions.trackChoices(l10n);

  /// See [DetailActionController.openTrackPicker].
  void openTrackPicker(DetailButton kind) => _actions.openTrackPicker(kind);

  @override
  void initState() {
    super.initState();
    _actions = (widget.controller ?? DetailActionController(this))
      ..addListener(_onActionsChanged);
    _userSub = GetIt.instance<UserRepository>().currentUserStream.listen((_) {
      if (!mounted) return;
      setState(() {});
    });
    if (_ownsActions) {
      _actions
        ..start()
        ..maybeAutoPlay(requested: widget.autoPlay);
    }
  }

  void _onActionsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _actions.removeListener(_onActionsChanged);
    if (_ownsActions) _actions.dispose();
    _userSub?.cancel();
    _localTvPlayFocusNode.dispose();
    _overflowMoreFocusNode.dispose();
    _overflowFirstExtraFocusNode.dispose();
    for (final node in _primaryFocusNodes) {
      node.dispose();
    }
    for (final node in _extraFocusNodes) {
      node.dispose();
    }
    for (final node in _actionFocusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  NouveauAction _toNouveauAction(
    DetailActionItem item, {
    FocusNode? focusNode,
    VoidCallback? onFocused,
    VoidCallback? onArrowUp,
    VoidCallback? onArrowDown,
    VoidCallback? onArrowLeft,
    VoidCallback? onArrowRight,
    double? progress,
    String? trailingLabel,
  }) {
    return NouveauAction(
      label: item.label,
      icon: item.icon,
      iconBuilder: item.iconBuilder,
      onPressed: item.onPressed ?? () {},
      onLongPress: item.onLongPress,
      onFocused: onFocused,
      onArrowUp: onArrowUp,
      onArrowDown: onArrowDown,
      onArrowLeft: onArrowLeft,
      onArrowRight: onArrowRight,
      focusNode: focusNode ?? item.focusNode,
      autofocus: item.autofocus,
      isActive: item.isActive,
      activeColor: item.activeColor,
      progress: progress,
      trailingLabel: trailingLabel,
    );
  }

  bool _tryFocusSidebar() {
    if (GetIt.instance<UserPreferences>().get(UserPreferences.navbarPosition) !=
        NavbarPosition.left) {
      return false;
    }
    final focusNavbar = NavigationLayout.focusNavbarNotifier.value;
    if (focusNavbar != null) {
      focusNavbar();
      return true;
    }
    return FocusScope.of(context).previousFocus();
  }

  void _focusSidebar() {
    _tryFocusSidebar();
  }

  void _focusTarget(FocusNode? target, {double alignment = 0.2}) {
    if (target == null) {
      if (GetIt.instance<UserPreferences>().get(
            UserPreferences.navbarPosition,
          ) ==
          NavbarPosition.top) {
        NavigationLayout.focusNavbarNotifier.value?.call();
      }
      return;
    }

    final requestFocus = widget.onRequestFocus;
    if (requestFocus != null) {
      final result = requestFocus(target);
      if (result != KeyEventResult.ignored) {
        return;
      }
    }

    if (target.context?.mounted != true) {
      if (GetIt.instance<UserPreferences>().get(
            UserPreferences.navbarPosition,
          ) ==
          NavbarPosition.top) {
        NavigationLayout.focusNavbarNotifier.value?.call();
      }
      return;
    }

    if (target.canRequestFocus) {
      target.requestFocus();
      if (target.context
              ?.findAncestorWidgetOfExactType<ExpandableBiography>() !=
          null) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final targetContext = target.context;
        if (targetContext == null) return;
        Scrollable.ensureVisible(
          targetContext,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: alignment,
          alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
        );
      });
    }
  }

  void _focusDownTarget() {
    _focusTarget(widget.downTarget, alignment: 0.42);
  }

  /// A full width Play sits over the other buttons rather than beside them,
  /// so Right from it leaves the row when the host has somewhere to send it.
  bool get _rightFromPlayLeavesRow =>
      _style.fullWidthPrimary && widget.onArrowRightAtEnd != null;

  /// The narrowest the focused Play pill is drawn at, below
  /// [DetailButtonCapacity.modernFocusedFloor] so a short label does not
  /// reserve the width of a long one.
  static const _modernPlayFocusedFloor = 140.0;

  /// The width the focused Play pill actually takes, which is its label plus
  /// the icon, the gap and the padding around them. Bounded by the same cap
  /// the pill is drawn within, so a label too long to fit is measured at the
  /// width it ends up ellipsised to rather than the width it wanted.
  double _modernPlayFocusedWidth(String? label) {
    final scale = detailModernButtonScale(context);
    if (label == null) return DetailButtonCapacity.modernFocusedFloor * scale;
    // Matching what _buildModernChild lays out around the label.
    final iconWidth = 54.0 * scale - 4; // height - 4
    final iconGap = 6.0 * scale;
    final horizontalPadding = 22.0 * scale; // left (6) + right (16)
    const borderWidth = 5.0; // showHighlight ? 2.5 * 2
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.bold,
          fontSize: 13,
          height: 1.1,
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final measured =
        painter.width + iconWidth + iconGap + horizontalPadding + borderWidth;
    painter.dispose();
    return measured.clamp(
      _modernPlayFocusedFloor * scale,
      DetailButtonCapacity.modernFocusedFloor * scale,
    );
  }

  void _focusUpTarget() {
    final upTarget = widget.upTarget;
    if (upTarget != null &&
        upTarget.context?.mounted == true &&
        upTarget.canRequestFocus) {
      upTarget.requestFocus();
    } else if (NavigationLayout.focusNavbarNotifier.value != null) {
      final isAlbumOrPlaylist =
          widget.viewModel.item?.type == 'MusicAlbum' ||
          widget.viewModel.item?.type == 'Playlist';
      if (!isAlbumOrPlaylist) {
        NavigationLayout.focusNavbarNotifier.value?.call();
      }
    } else {
      _focusTarget(widget.upTarget);
    }
  }

  void _ensureOverflowButtonVisible(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        alignment: 0.82,
        alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
      );
    });
  }

  /// [node] defaults to Play's. A person page leads with Favorite instead.
  void _ensureTvPlayFocus(String itemId, {FocusNode? node}) {
    if (PlatformDetection.useMobileUi) return;
    // Marquee swaps rows as episodes are picked and claims Play once itself.
    if (_style.isMarquee) return;
    if (_tvPlayFocusAppliedForItemId == itemId) return;
    // Every build asks until focus lands, so only the first one retries.
    if (_tvPlayFocusRetryItemId == itemId) return;
    _tvPlayFocusRetryItemId = itemId;
    _tryRequestPlayFocus(itemId, 0, node);
  }

  void _tryRequestPlayFocus(String itemId, int attempt, FocusNode? target) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _tvPlayFocusRetryItemId != itemId) return;
      // Inside the retry rather than on the way in, since it runs for
      // seconds and a panel can open partway through it.
      if (!canClaimInitialFocus(context)) {
        _tvPlayFocusRetryItemId = null;
        return;
      }
      final node = target ?? _tvPlayFocusNode;
      if (node.context != null && node.canRequestFocus) node.requestFocus();
      // The request lands in a microtask. Checking after it, rather than on
      // the next try, keeps an arrow pressed in between from being undone.
      scheduleMicrotask(() {
        if (!mounted || _tvPlayFocusRetryItemId != itemId) return;
        final landed = node.hasFocus;
        if (landed) _tvPlayFocusAppliedForItemId = itemId;
        if (landed || !PlatformDetection.isTV || attempt + 1 >= 60) {
          _tvPlayFocusRetryItemId = null;
          return;
        }
        Future<void>.delayed(const Duration(milliseconds: 50), () {
          if (!mounted) return;
          _tryRequestPlayFocus(itemId, attempt + 1, target);
        });
      });
    });
  }

  /// The actions behind More, as of the last build.
  List<DetailActionItem> _overflowItems = const [];

  /// Opens the More menu, as its button does, for a style that offers it
  /// elsewhere too (Marquee's long press on a season poster). Does nothing
  /// when every action fits on the row.
  void openOverflowMenu() {
    if (!mounted || !_style.overflowAsMenu) return;
    unawaited(_showOverflowMenu(context, _overflowItems));
  }

  /// The count that fits the host's column on a desktop or TV: the [stacked]
  /// line under a full-width Play plus Play's own slot when there is one, or
  /// what an ellipsis row holds inline with Play. Null when the host gives no
  /// width, for an inline row that expands its extras, and on a compact
  /// layout, which keeps the host's count.
  int? _rowFit(
    BuildContext context,
    ({int circles, double spacing})? stacked, {
    required bool hasPrimary,
  }) {
    if (stacked != null) return stacked.circles + (hasPrimary ? 1 : 0);
    final width = widget.rowMaxWidth;
    if (!_style.isModern ||
        !_style.overflowAsMenu ||
        width == null ||
        detailIsCompact(context)) {
      return null;
    }
    final scale = detailDesktopScale();
    return DetailButtonCapacity.inlineRowCapacity(
      width,
      8.0 * scale,
      scale: scale,
    );
  }

  /// [DetailButtonCapacity.stackedRowLayout] for this row, or null when Play
  /// doesn't span a column the host measured, or the layout is compact.
  ({int circles, double spacing})? _stackedLayout(BuildContext context) {
    final width = widget.rowMaxWidth;
    if (!_style.isModern ||
        !_style.fullWidthPrimary ||
        width == null ||
        detailIsCompact(context)) {
      return null;
    }
    return DetailButtonCapacity.stackedRowLayout(
      width,
      scale: detailDesktopScale(),
    );
  }

  int _calculateMaxVisibleButtons(BuildContext context, int? fit) {
    final override = widget.maxVisibleButtonsOverride;
    if (override != null || fit != null) {
      final count = override == null
          ? fit!
          : (fit == null || override < fit ? override : fit);
      return count > 2 ? count : 2;
    }
    final prefs = GetIt.instance<UserPreferences>();
    final prefLimit = prefs.get(UserPreferences.detailButtonsMaxVisible);
    if (prefLimit > 0) {
      final target = prefLimit + 1;
      return target > 2 ? target : 2;
    }
    if (PlatformDetection.isTV) {
      final maxItems = _style.isModern ? 11 : 7;
      final desktopScale = detailDesktopScale();
      final maxTVButtons = (maxItems / desktopScale).floor();
      return maxTVButtons > 2 ? maxTVButtons : 2;
    }
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compact =
        (_style.isModern && detailIsCompact(context)) ||
        !useDesktopDetailLayout(context);
    final desktopScale = detailDesktopScale();
    // On mobile, secondary buttons are labelled vertical tiles 66 wide; the
    // spacing and content padding below mirror the real layout exactly so the
    // row packs as many tiles as physically fit before the rest fold into More.
    final buttonWidth = compact ? 66.0 : 108.0 * desktopScale;
    final spacing = compact ? 4.0 : 8.0 * desktopScale;
    final horizontalPadding = compact ? 40.0 : 64.0;

    final availableWidth = screenWidth - horizontalPadding;
    final maxButtons = ((availableWidth + spacing) / (buttonWidth + spacing))
        .floor();

    return maxButtons > 2 ? maxButtons : 2;
  }

  @override
  void didUpdateWidget(covariant DetailActionBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      _actions.removeListener(_onActionsChanged);
      if (oldWidget.controller == null) _actions.dispose();
      _actions = (widget.controller ?? DetailActionController(this))
        ..addListener(_onActionsChanged);
      if (_ownsActions) {
        _actions
          ..start()
          ..maybeAutoPlay(requested: widget.autoPlay);
      }
      return;
    }
    if (!_ownsActions) return;
    if (oldWidget.selectedMediaSourceId != widget.selectedMediaSourceId ||
        oldWidget.itemId != widget.itemId) {
      _actions.selectedAudioIndex = null;
      _actions.selectedSubtitleIndex = null;
    }
    _actions
      ..widgetUpdated(itemChanged: oldWidget.itemId != widget.itemId)
      ..maybeAutoPlay(requested: widget.autoPlay);
  }

  bool _isManagementAction(DetailActionItem item) {
    return item.icon == Icons.check_circle ||
        item.icon == Icons.check_circle_outline ||
        item.icon == Icons.favorite ||
        item.icon == Icons.playlist_add ||
        item.icon == Icons.delete_outline ||
        item.icon == Icons.movie_outlined;
  }

  bool _isSeasonManagementAction(DetailActionItem item) {
    return item.icon == Icons.check_circle ||
        item.icon == Icons.check_circle_outline ||
        item.icon == Icons.favorite ||
        item.icon == Icons.playlist_add ||
        item.icon == Icons.settings;
  }

  bool _isSeriesManagementAction(DetailActionItem item) {
    return item.icon == Icons.check_circle ||
        item.icon == Icons.check_circle_outline ||
        item.icon == Icons.favorite ||
        item.icon == Icons.playlist_add ||
        item.icon == Icons.settings ||
        item.icon == Icons.movie_outlined;
  }

  /// The buttons in the order they should be laid out.
  ///
  /// Kids Mode uses its own order rather than the saved arrangement, which
  /// belongs to the parent.
  List<DetailButton> _orderedButtons(UserPreferences prefs) =>
      prefs.get(UserPreferences.kidsModeEnabled)
      ? DetailButton.kidsModeOrder
      : detailButtonLayout.ordered(
          DetailButton.values,
          (button) => button.id,
          prefs,
        );

  /// Builds the ordered list of [DetailActionItem]s for [item] from the
  /// view model, controller, and user preferences, independent of how the bar
  /// renders them.
  DetailActionList _buildActionList(
    BuildContext context,
    AggregatedItem item,
    AggregatedItem? featuredBook,
    AppLocalizations l10n,
    UserPreferences prefs, {
    required bool autofocusPlay,
  }) {
    final shows = _actions.buttonVisibility();

    final isPhoto = item.type == 'Photo';
    final isBook = isReadableBookItem(item);
    final isSeries = item.type == 'Series';
    final mediaType = item.rawData['MediaType'] as String?;
    final isAudio =
        item.type == 'Audio' ||
        item.type == 'MusicAlbum' ||
        item.type == 'AudioBook' ||
        mediaType == 'Audio';
    final isVideo = !isPhoto && !isBook && !isAudio;
    final isPlayableVideo =
        item.type == 'Movie' ||
        item.type == 'Episode' ||
        item.type == 'Video' ||
        item.type == 'MusicVideo';
    final isPlayableMedia =
        isPlayableVideo || item.type == 'Audio' || item.type == 'AudioBook';
    final ws = watchStateOf(item);
    final isFullyWatched = ws.isFullyWatched;
    final isFullyUnwatched = ws.isFullyUnwatched;
    final hasProgress = ws.hasProgress;
    final bool isBoxSet = item.type == 'BoxSet';
    final bool boxSetAllWatched;
    final bool boxSetAllUnwatched;
    if (isBoxSet) {
      final items = viewModel.collectionItems;
      if (items.isEmpty) {
        boxSetAllWatched = item.isPlayed;
        boxSetAllUnwatched = !item.isPlayed;
      } else {
        // A watched set with an item being rewatched resumes like a set in
        // progress.
        boxSetAllWatched =
            items.every((e) => e.isPlayed) && latestRewatch(items) == null;
        boxSetAllUnwatched = items.every(
          (e) =>
              !e.isPlayed &&
              (e.playbackPosition == null ||
                  e.playbackPosition == Duration.zero),
        );
      }
    } else {
      boxSetAllWatched = false;
      boxSetAllUnwatched = false;
    }
    final isSeason = item.type == 'Season';
    bool seasonAllWatched = false;
    bool seasonAllUnwatched = false;
    AggregatedItem? seasonNextUpEp;
    AggregatedItem? seasonRewatchEp;
    if (isSeason && viewModel.episodes.isNotEmpty) {
      seasonAllWatched = viewModel.episodes.every((e) => e.isPlayed);
      if (seasonAllWatched) {
        seasonRewatchEp = latestRewatch(
          viewModel.episodes.where(isEligibleNextEpisodeCandidate),
        );
      }
      seasonAllUnwatched = viewModel.episodes.every(
        (e) =>
            !e.isPlayed &&
            (e.playedPercentage == null || e.playedPercentage == 0),
      );
      if (!seasonAllWatched && !seasonAllUnwatched) {
        try {
          seasonNextUpEp = viewModel.episodes.firstWhere((e) => !e.isPlayed);
        } catch (_) {}
      }
    }
    final selectedSource = selectedMediaSourceForItem(
      item,
      widget.selectedMediaSourceId,
    );
    final mediaStreams = mediaStreamsForItem(item, selectedSource);
    final subtitleStreams = mediaStreams
        .where((s) => s['Type'] == 'Subtitle')
        .toList();
    final audioStreams = _actions.streamsForTrackSelectors(
      item,
      selectedSource,
    ).where((s) => s['Type'] == 'Audio').toList();

    final canShowDownloadActions =
        isDownloadable(item.type) && userCanDownload();

    final String playButtonLabel;
    if (isPhoto) {
      playButtonLabel = l10n.view;
    } else if (isBook) {
      playButtonLabel = hasProgress ? l10n.resumeReading : l10n.read;
    } else if (isSeason) {
      if (seasonRewatchEp != null) {
        playButtonLabel = l10n.resume;
      } else if (seasonAllWatched) {
        playButtonLabel = l10n.replay;
      } else if (seasonAllUnwatched) {
        playButtonLabel = l10n.play;
      } else {
        playButtonLabel = l10n.resume;
      }
    } else if (isSeries) {
      if (isFullyWatched) {
        playButtonLabel = l10n.replay;
      } else if (isFullyUnwatched) {
        playButtonLabel = l10n.play;
      } else {
        final nextUp = viewModel.nextUp;
        if (nextUp != null) {
          final s = nextUp.parentIndexNumber;
          final e = nextUp.indexNumber;
          if (s != null && e != null) {
            if (s == 1 && e == 1) {
              playButtonLabel = l10n.play;
            } else {
              playButtonLabel = l10n.resume;
            }
          } else {
            playButtonLabel = l10n.resume;
          }
        } else {
          playButtonLabel = l10n.resume;
        }
      }
    } else if (isBoxSet) {
      playButtonLabel = (boxSetAllWatched || boxSetAllUnwatched)
          ? l10n.play
          : l10n.resume;
    } else if (hasProgress) {
      playButtonLabel = l10n.resumeFrom(
        _formatResumePosition(item.playbackPosition),
      );
    } else {
      playButtonLabel = l10n.play;
    }

    final playAction = DetailActionItem(
      id: const DetailPrimaryActionId(),
      label: playButtonLabel,
      isPrimary: true,
      icon: isPhoto
          ? Icons.photo
          : isBook
          ? Icons.menu_book
          : Icons.play_arrow,
      focusNode: _tvPlayFocusNode,
      autofocus: autofocusPlay,
      onPressed: () {
        if (isSeason && viewModel.episodes.isNotEmpty) {
          final targetEp =
              seasonRewatchEp ?? seasonNextUpEp ?? viewModel.episodes[0];
          _actions.play(
            context,
            targetEp,
            resume: seasonRewatchEp != null || seasonNextUpEp != null,
          );
        } else {
          // A watched series or box set may have an episode being rewatched,
          // which only the queue fetched on play can tell.
          _actions.play(
            context,
            item,
            resume: isBoxSet
                ? !boxSetAllUnwatched
                : (!isPhoto && (hasProgress || (isSeries && isFullyWatched))),
          );
        }
      },
      onLongPress: isVideo
          ? () => _actions.showAdvancedPlaybackMenu(context, item)
          : null,
    );

    // Null until the lookup lands, and null when it found nothing, so a title
    // Seerr doesn't have never grows a request button.
    final overlay = viewModel.seerr;
    final seerr = overlay != null && overlay.state.tmdbId != 0 ? overlay : null;
    final onWatchlist = seerr?.state.onUserWatchlist ?? false;
    final seerrTrailer = seerr?.state.bestTrailer;
    final seriesName = item.seriesName?.trim() ?? '';
    final copies = openedCopiesOf(item.serverId, item.id);
    final downloadItem = withPreferredMediaSource(
      item,
      widget.selectedMediaSourceId,
    );
    int? resolveDownloadAudio() => _actions.effectiveAudioStreamIndex(
      _actions.mediaStreamsForCurrentSelection(item),
    );

    final byButton = <DetailButton, DetailActionItem>{
      if (_actions.supportsShuffle(item) && shows(DetailButton.shuffle))
        DetailButton.shuffle: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.shuffle),
          label: (item.type == 'MusicArtist' || item.type == 'AlbumArtist')
              ? l10n.shuffleAll
              : l10n.shuffle,
          icon: Icons.shuffle_rounded,
          onPressed: () => _actions.shuffle(context, item),
        ),
      if (item.type == 'Series' ||
          (isBoxSet
              ? !(boxSetAllWatched || boxSetAllUnwatched)
              : (hasProgress && !isPhoto)))
        DetailButton.restart: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.restart),
          label: isBook ? l10n.startOver : l10n.restart,
          icon: Icons.restart_alt,
          onPressed: () => _actions.play(context, item),
          onLongPress: isVideo
              ? () => _actions.showAdvancedPlaybackMenu(
                  context,
                  item,
                  forceStartOver: true,
                )
              : null,
        ),
      if (!_style.omitTrackButtons &&
          isPlayableVideo &&
          audioStreams.length > 1 &&
          shows(DetailButton.audio))
        DetailButton.audio: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.audio),
          label: l10n.audio,
          icon: Icons.audiotrack,
          onPressed: () => _actions.showAudioSelector(context, audioStreams),
        ),
      if (!_style.omitTrackButtons &&
          isPlayableVideo &&
          (subtitleStreams.isNotEmpty ||
              _actions.canDownloadRemoteSubtitles(item)) &&
          shows(DetailButton.subtitles))
        DetailButton.subtitles: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.subtitles),
          label: l10n.subtitles,
          icon: Icons.subtitles,
          onPressed: () => _actions.openSubtitleSelector(context, item),
        ),
      if (!_style.omitTrackButtons &&
          isPlayableMedia &&
          item.mediaSources.length > 1 &&
          shows(DetailButton.version))
        DetailButton.version: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.version),
          label: l10n.version,
          icon: Icons.video_file,
          onPressed: () =>
              _actions.showVersionSelector(context, item.mediaSources),
          isActive: widget.selectedMediaSourceId != null,
          activeColor: AppColorScheme.accent,
        ),
      // Copies on one server alone, such as two libraries' editions, have
      // no other server to switch to.
      if (copies.map((copy) => copy.serverId).toSet().length > 1 &&
          !viewModel.isSeerrOnly &&
          shows(DetailButton.server))
        DetailButton.server: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.server),
          label: mergedServerName(item.serverId),
          icon: Icons.dns_rounded,
          onPressed: () => _actions.switchServer(context, item, copies),
        ),
      if (!isBook && !PlatformDetection.isTV && shows(DetailButton.cast))
        DetailButton.cast: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.cast),
          label: l10n.cast,
          icon: Icons.cast,
          onPressed: () => _actions.castToDevice(context, item),
        ),
      if (viewModel.isSeerrOnly
          ? seerrTrailer != null && shows(DetailButton.trailer)
          // A series keeps the button even when nothing was counted for it,
          // since a trailer in a season folder belongs to that season and
          // isn't counted against the series it came from.
          : (item.type == 'Series' ||
                    hasTrailer(item, viewModel.features) ||
                    (item.type == 'Movie' &&
                        viewModel.searchesYouTubeForTrailer)) &&
                shows(DetailButton.trailer))
        DetailButton.trailer: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.trailer),
          label: l10n.trailer,
          icon: Icons.movie_outlined,
          onPressed: () => viewModel.isSeerrOnly
              ? _actions.playSeerrTrailer(
                  context,
                  item.name,
                  seerr!.state.relatedVideos,
                  seerrTrailer!,
                )
              : _actions.playTrailer(context, item),
        ),
      if (!isBook &&
          !isPhoto &&
          (_actions.isInSyncPlayGroup() || _actions.canPickForWatchParty()) &&
          shows(DetailButton.watchWithGroup))
        DetailButton.watchWithGroup: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.watchWithGroup),
          label: l10n.watchWithGroup,
          icon: Icons.groups_rounded,
          onPressed: () => _actions.isInSyncPlayGroup()
              ? _actions.watchWithGroup(context, item)
              : _actions.pickForWatchParty(context, item),
        ),
      if (shows(DetailButton.watched))
        DetailButton.watched: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.watched),
          label: isBook
              ? (item.isPlayed ? l10n.finished : l10n.unread)
              : (item.isPlayed ? l10n.watched : l10n.unwatched),
          icon: item.isPlayed ? Icons.check_circle : Icons.check_circle_outline,
          onPressed: viewModel.togglePlayed,
          isActive: item.isPlayed,
          activeColor: AppColorScheme.accent,
        ),
      if (shows(DetailButton.favorite))
        DetailButton.favorite: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.favorite),
          label: item.isFavorite ? l10n.favorited : l10n.favorite,
          icon: Icons.favorite,
          onPressed: viewModel.toggleFavorite,
          isActive: item.isFavorite,
          activeColor: const Color(0xFFFF4757),
        ),
      if (_ratableItemTypes.contains(item.type) &&
          viewModel.supportsPersonalRating &&
          shows(DetailButton.personalRating))
        DetailButton.personalRating: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.personalRating),
          label: _actions.personalRatingActionLabel(l10n, item),
          icon: switch (_actions.personalRatingStyle()) {
            PersonalRatingStyle.thumbs =>
              _actions.displayRatingLikes(item) == true
                  ? Icons.thumb_up
                  : _actions.displayRatingLikes(item) == false
                  ? Icons.thumb_down
                  : Icons.thumb_up_outlined,
            PersonalRatingStyle.stars => Icons.star_outline,
            PersonalRatingStyle.numeric => Icons.numbers,
          },
          iconBuilder: (size, color) => PersonalRatingActionIcon(
            style: _actions.personalRatingStyle(),
            intervals: _actions.personalRatingIntervals(),
            rating: item.personalRating,
            likes: _actions.displayRatingLikes(item),
            size: size,
            color: color,
          ),
          onPressed: viewModel.isRatingMutationInProgress
              ? () {}
              : () => _actions.showPersonalRatingDialog(context),
          isActive: _actions.displayRatingLikes(item) != null,
          activeColor: Colors.amber,
        ),
      if (!isBook &&
          shows(DetailButton.playlist) &&
          itemServerSupports(item.serverId, (f) => f.supportsPlaylists))
        DetailButton.playlist: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.playlist),
          label: l10n.addToPlaylist,
          icon: Icons.playlist_add,
          onPressed: () => AddToPlaylistDialog.show(
            context,
            itemIds: [item.id],
            serverId: item.serverId,
          ),
        ),
      if (canShowDownloadActions && shows(DetailButton.download))
        DetailButton.download: DetailActionItem.custom(
          id: const DetailButtonActionId(DetailButton.download),
          customBuilder: (
            _, {
            required style,
            focusNode,
            onFocused,
            onArrowUp,
            onArrowDown,
            onArrowLeft,
            onArrowRight,
            suppressAutoScrollToTop = false,
          }) => DownloadButton(
            actions: _actions,
            style: style,
            // Led by the picked version so the size estimate and the download
            // follow it.
            item: downloadItem,
            resolveAudioStreamIndex: resolveDownloadAudio,
            viewModel: viewModel,
            focusNode: focusNode,
            onFocused: onFocused,
            onArrowUp: onArrowUp,
            onArrowDown: onArrowDown,
            onArrowLeft: onArrowLeft,
            onArrowRight: onArrowRight,
            suppressAutoScrollToTop: suppressAutoScrollToTop,
          ),
          overflowResolver: (ctx, {labelContext}) => _actions.downloadAction(
            ctx,
            downloadItem,
            resolveAudioStreamIndex: resolveDownloadAudio,
            labelContext: labelContext,
          ),
        ),
      if (canShowDownloadActions &&
          shows(DetailButton.deleteFiles) &&
          _actions.availableOffline)
        DetailButton.deleteFiles: DetailActionItem.custom(
          id: const DetailButtonActionId(DetailButton.deleteFiles),
          customBuilder: (
            _, {
            required style,
            focusNode,
            onFocused,
            onArrowUp,
            onArrowDown,
            onArrowLeft,
            onArrowRight,
            suppressAutoScrollToTop = false,
          }) => DeleteDownloadButton(
            actions: _actions,
            style: style,
            item: item,
            focusNode: focusNode,
            onFocused: onFocused,
            onArrowUp: onArrowUp,
            onArrowDown: onArrowDown,
            onArrowLeft: onArrowLeft,
            onArrowRight: onArrowRight,
            suppressAutoScrollToTop: suppressAutoScrollToTop,
          ),
          overflowResolver: (ctx, {labelContext}) =>
              _actions.deleteDownloadAction(
                ctx,
                item,
                labelContext: labelContext,
              ),
        ),
      if ((item.type == 'Episode' || item.type == 'Season') &&
          item.seriesId != null &&
          shows(DetailButton.goToSeries))
        DetailButton.goToSeries: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.goToSeries),
          label: l10n.goToSeries,
          icon: Icons.tv,
          onPressed: () => context.push(
            Destinations.item(item.seriesId!, serverId: item.serverId),
          ),
        ),
      // A series page features one of its own books, which mustn't link back.
      if (item.type == 'Book' &&
          featuredBook == null &&
          seriesName.isNotEmpty &&
          shows(DetailButton.goToSeries))
        DetailButton.goToSeries: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.goToSeries),
          label: l10n.goToSeries,
          icon: Icons.book,
          onPressed: () async {
            final libraryId = await viewModel.libraryIdOf(item);
            if (!context.mounted) return;
            context.push(
              Destinations.item(
                'bookSeries:$seriesName',
                serverId: item.serverId,
                libraryId: libraryId,
              ),
            );
          },
        ),
      if (shows(DetailButton.seerrRequest))
        DetailButton.seerrRequest: ?_seerrRequestAction(
          context,
          seerr,
          l10n,
          id: const DetailButtonActionId(DetailButton.seerrRequest),
          is4k: false,
        ),
      if (shows(DetailButton.seerrRequest4k))
        DetailButton.seerrRequest4k: ?_seerrRequestAction(
          context,
          seerr,
          l10n,
          id: const DetailButtonActionId(DetailButton.seerrRequest4k),
          is4k: true,
        ),
      if (seerr != null && shows(DetailButton.seerrWatchlist))
        DetailButton.seerrWatchlist: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.seerrWatchlist),
          label: onWatchlist ? l10n.removeFromWatchlist : l10n.addToWatchlist,
          icon: onWatchlist ? Icons.bookmark : Icons.bookmark_border,
          onPressed: () => seerr.toggleWatchlist(),
          isActive: onWatchlist,
          activeColor: AppColorScheme.accent,
        ),
      if (viewModel.siloIssueKind != null &&
          shows(DetailButton.seerrReportIssue))
        DetailButton.seerrReportIssue: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.seerrReportIssue),
          label: l10n.reportIssue,
          icon: Icons.report_problem_outlined,
          onPressed: () =>
              showSiloReportIssueDialog(context: context, vm: viewModel),
        )
      else if (seerr != null &&
          seerr.canReportIssue &&
          shows(DetailButton.seerrReportIssue))
        DetailButton.seerrReportIssue: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.seerrReportIssue),
          label: l10n.reportIssue,
          icon: Icons.report_problem_outlined,
          onPressed: () => showSeerrReportIssueDialog(
            context: context,
            vm: seerr,
            initialSeason: item.type == 'Episode'
                ? item.parentIndexNumber
                : (item.type == 'Season' ? item.indexNumber : null),
            initialEpisode: item.type == 'Episode' ? item.indexNumber : null,
          ),
        ),
      if (seerr != null &&
          seerr.canManageRequests &&
          seerrPendingRequests(seerr.state).isNotEmpty &&
          shows(DetailButton.seerrManage))
        DetailButton.seerrManage: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.seerrManage),
          label: l10n.manageRequests,
          icon: Icons.rule,
          onPressed: () =>
              showSeerrManageRequestsSheet(context: context, vm: seerr),
        ),
      if (incompleteRecordingFor(item.id) != null &&
          shows(DetailButton.keepAsComplete))
        DetailButton.keepAsComplete: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.keepAsComplete),
          label: l10n.keepAsComplete,
          icon: DetailButton.keepAsComplete.icon,
          onPressed: () => keepRecordingAsComplete(context, item.id),
        ),
      if (_actions.canClaimRecording(item) &&
          shows(DetailButton.addToMyRecordings))
        DetailButton.addToMyRecordings: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.addToMyRecordings),
          label: l10n.addToMyRecordings,
          icon: DetailButton.addToMyRecordings.icon,
          onPressed: () => _actions.claimRecording(context, item),
        ),
      if (_actions.adminActionsFor(item).isNotEmpty &&
          shows(DetailButton.admin))
        DetailButton.admin: DetailActionItem(
          id: const DetailButtonActionId(DetailButton.admin),
          label: l10n.admin,
          icon: Icons.settings,
          onPressed: () => _actions.showAdminDialog(context, item),
          isActive: true,
          activeColor: const Color(0xFFD32F2F),
        ),
    };

    // Taking a request back rides in the same arrangement slot as the track's
    // request button, so moving or hiding seerrRequest carries its cancel
    // along with it. Swapping a stuck download for another release rides with
    // Manage Requests the same way, since both are an admin's request tools,
    // and that keeps the synced button arrangement free of a new id.
    final cancelByButton = <DetailButton, DetailActionItem>{
      if (shows(DetailButton.seerrRequest))
        DetailButton.seerrRequest: ?_seerrCancelAction(
          context,
          seerr,
          l10n,
          id: const DetailCancelActionId(DetailButton.seerrRequest),
          is4k: false,
        ),
      if (shows(DetailButton.seerrRequest4k))
        DetailButton.seerrRequest4k: ?_seerrCancelAction(
          context,
          seerr,
          l10n,
          id: const DetailCancelActionId(DetailButton.seerrRequest4k),
          is4k: true,
        ),
      // Only on the title itself. A season or episode page shows the series'
      // download, and offering there to swap another season's pack would
      // surprise.
      if (seerr != null &&
          item.type != 'Season' &&
          item.type != 'Episode' &&
          seerr.state.hd.replaceableDownload != null &&
          shows(DetailButton.seerrManage))
        DetailButton.seerrManage: DetailActionItem(
          id: const DetailCancelActionId(DetailButton.seerrManage),
          label: l10n.seerrGetDifferentRelease,
          icon: Icons.find_replace,
          onPressed: () =>
              showSeerrDifferentReleaseDialog(context: context, vm: seerr),
        ),
    };

    // Requesting is the only thing to do with a title you don't have, so it
    // takes the primary slot, keeping Play's focus node so everything that
    // reaches for that anchor still finds it. The request entry then leaves the
    // arranged row, since it is already leading it.
    final DetailActionItem? primaryAction;
    if (viewModel.isSeerrOnly) {
      // One slot covers both tracks, since the sheet it opens carries the
      // quality switch. It is built off the HD track, falling back to the 4K
      // one for a viewer who is only allowed that.
      DetailActionItem? requestSlot(bool is4k) => _seerrRequestAction(
        context,
        seerr,
        l10n,
        id: const DetailPrimaryActionId(),
        is4k: is4k,
        qualityToggle: true,
        isPrimary: true,
        focusNode: _tvPlayFocusNode,
        autofocus: autofocusPlay,
      );
      // A title with nothing left to ask for leads with its cancel instead, so
      // focus still has a primary button to land on. The row then drops that
      // copy rather than offering the same button twice.
      DetailActionItem? cancelSlot() {
        for (final slot in [
          DetailButton.seerrRequest,
          DetailButton.seerrRequest4k,
        ]) {
          final cancel = _seerrCancelAction(
            context,
            seerr,
            l10n,
            id: const DetailPrimaryActionId(),
            is4k: slot == DetailButton.seerrRequest4k,
            isPrimary: true,
            focusNode: _tvPlayFocusNode,
            autofocus: autofocusPlay,
          );
          if (cancel != null) {
            cancelByButton.remove(slot);
            return cancel;
          }
        }
        return null;
      }

      primaryAction = requestSlot(false) ?? requestSlot(true) ?? cancelSlot();
      byButton.removeWhere(
        (button, _) =>
            !button.availableInSeerrOnly || button == DetailButton.seerrRequest,
      );
    } else {
      primaryAction = playAction;
    }

    final extrasAction = widget.onExtrasPressed != null
        ? DetailActionItem(
            id: const DetailExtrasActionId(),
            label: l10n.detailSectionExtras,
            icon: Icons.video_library_outlined,
            onPressed: widget.onExtrasPressed!,
          )
        : null;
    final collectionsAction = widget.onCollectionsPressed != null
        ? DetailActionItem(
            id: const DetailCollectionsActionId(),
            label: widget.collectionsLabel ?? l10n.detailSectionCollections,
            icon: Icons.collections_bookmark_outlined,
            onPressed: widget.onCollectionsPressed!,
          )
        : null;

    final orderedSecondary = <DetailActionItem>[
      for (final button in _orderedButtons(prefs)) ...[
        ?byButton[button],
        ?cancelByButton[button],
      ],
    ];

    return DetailActionList(
      primary: primaryAction,
      extras: extrasAction,
      collections: collectionsAction,
      orderedSecondary: orderedSecondary,
    );
  }

  // Held back for a moment while the late lookups land, so the row shows with
  // its buttons at once instead of growing one after the rest. It still lays
  // out, so nothing below it moves when it fades in. Focus is kept out too, or
  // OK on a remote would press an invisible Play. The rebuild that shows the
  // row asks for Play's focus again.
  @override
  Widget build(BuildContext context) {
    final settled = viewModel.actionsSettled;
    return ExcludeFocus(
      excluding: !settled,
      child: IgnorePointer(
        ignoring: !settled,
        child: AnimatedOpacity(
          opacity: settled ? 1 : 0,
          duration: const Duration(milliseconds: 100),
          child: DetailActionRowScope(child: _buildActions(context)),
        ),
      ),
    );
  }

  Widget _buildPersonBar(
    BuildContext context,
    AggregatedItem item,
    AppLocalizations l10n, {
    required bool autofocusPlay,
  }) {
    final canFavorite = viewModel.supportsPersonFavorites;
    // On a phone every button is a round tile with its label underneath,
    // Seerr included, rather than one wide Favorite.
    final compact = detailIsCompact(context);
    // Marquee's person page lists the Seerr credits itself.
    final hasSeerrButton =
        compact &&
        !_style.isMarquee &&
        (item.tmdbId?.isNotEmpty ?? false) &&
        GetIt.instance<PluginSyncService>().seerrAvailable;
    final favoriteFocusNode = widget.tvPlayFocusNode ?? _primaryFocusNode(0);
    // Autofocus alone tries once, and misses while the row is still held
    // back. With no heart Display has this node, so it needs the same help.
    if (autofocusPlay) {
      _ensureTvPlayFocus(item.id, node: favoriteFocusNode);
    }
    final normalizedPrimaryButtons = [
      if (canFavorite)
        DetailActionButton(
          style: _style,
          label: item.isFavorite ? l10n.favorited : l10n.favorite,
          icon: Icons.favorite,
          isPrimary: !compact,
          focusNode: favoriteFocusNode,
          autofocus: autofocusPlay,
          onPressed: viewModel.toggleFavorite,
          isActive: item.isFavorite,
          activeColor: const Color(0xFFFF4757),
          onArrowUp:
              NavigationLayout.focusNavbarNotifier.value != null ||
                  widget.upTarget != null
              ? _focusUpTarget
              : null,
          onArrowDown: widget.downTarget != null ? _focusDownTarget : null,
          onArrowLeft: _focusSidebar,
          onArrowRight: () {
            _primaryFocusNode(1).requestFocus();
          },
        ),
      DetailActionButton(
        style: _style,
        label: l10n.display,
        icon: Icons.tune,
        // With no heart, Display takes over its focus.
        focusNode: canFavorite
            ? _primaryFocusNode(1)
            : widget.tvPlayFocusNode ?? _primaryFocusNode(0),
        autofocus: !canFavorite && autofocusPlay,
        onPressed: () {
          showFocusRestoringDialog(
            context: context,
            useRootNavigator: false,
            builder: (_) => PersonDisplaySettingsDialog(
              prefs: GetIt.instance<UserPreferences>(),
            ),
          );
        },
        onArrowUp:
            NavigationLayout.focusNavbarNotifier.value != null ||
                widget.upTarget != null
            ? _focusUpTarget
            : null,
        onArrowDown: widget.downTarget != null ? _focusDownTarget : null,
        onArrowLeft: canFavorite
            ? () {
                (widget.tvPlayFocusNode ?? _primaryFocusNode(0)).requestFocus();
              }
            : _focusSidebar,
        onArrowRight: hasSeerrButton
            ? () => _primaryFocusNode(2).requestFocus()
            : widget.onArrowRightAtEnd ?? () {},
      ),
      if (hasSeerrButton)
        DetailActionButton(
          style: _style,
          label: GetIt.instance<SeerrPreferences>().labelOrDefault(l10n.seerr),
          iconBuilder: (size, color) => SeerrIcon(size: size, color: color),
          focusNode: _primaryFocusNode(2),
          onPressed: () {
            DetailNavigator.openRequestsForPerson(context, item);
          },
          onArrowUp:
              NavigationLayout.focusNavbarNotifier.value != null ||
                  widget.upTarget != null
              ? _focusUpTarget
              : null,
          onArrowDown: widget.downTarget != null ? _focusDownTarget : null,
          onArrowLeft: () => _primaryFocusNode(1).requestFocus(),
          onArrowRight: widget.onArrowRightAtEnd ?? () {},
        ),
    ];

    // Marquee centers its phone row, as it does its hero.
    final alignStart = _style.isModern && !(_style.isMarquee && compact);
    return Align(
      alignment: alignStart ? Alignment.centerLeft : Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: alignStart
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          Wrap(
            spacing: _style.isModern ? 12.0 : 8.0,
            runSpacing: 12.0,
            crossAxisAlignment: _style.isModern
                ? WrapCrossAlignment.center
                : WrapCrossAlignment.start,
            alignment: alignStart ? WrapAlignment.start : WrapAlignment.center,
            children: normalizedPrimaryButtons,
          ),
          PersonLinksRow(
            item: item,
            accounts: viewModel.personAccounts,
            alignment: alignStart ? WrapAlignment.start : WrapAlignment.center,
            padding: const EdgeInsets.only(top: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildNouveauBar(
    BuildContext context,
    AggregatedItem item,
    DetailActionList actionList,
    AppLocalizations l10n,
    UserPreferences prefs,
  ) {
    final orderedSecondary = <DetailActionItem>[
      for (final action in actionList.orderedSecondary)
        ?action.resolveForOverflow(context),
    ];
    final secondaryNodes = [
      for (final action in orderedSecondary) _actionFocusNode(action.id),
    ];

    // A null primary only means there is nothing to play, and the secondary
    // actions still stand on their own. NouveauActionButtons shrinks itself
    // when every slot is empty.
    final primaryItem = actionList.primary?.resolveForOverflow(context);
    final primaryFocusNode = widget.tvPlayFocusNode ?? _primaryFocusNode(0);

    final runtime = item.runtime;
    final playbackPosition = item.playbackPosition ?? Duration.zero;

    double? playbackProgress;
    String? remainingLabel;

    if (runtime != null &&
        runtime.inMilliseconds > 0 &&
        playbackPosition.inMilliseconds > 0 &&
        playbackPosition < runtime) {
      playbackProgress =
          (playbackPosition.inMilliseconds / runtime.inMilliseconds).clamp(
            0.0,
            1.0,
          );

      final remaining = runtime - playbackPosition;
      final remainingMinutes = (remaining.inSeconds / 60).ceil();

      if (remainingMinutes >= 60) {
        final hours = remainingMinutes ~/ 60;
        final minutes = remainingMinutes % 60;
        final formatted = minutes > 0 ? '${hours}h ${minutes}m' : '${hours}h';
        remainingLabel = l10n.timeRemaining(formatted);
      } else if (remainingMinutes > 0) {
        remainingLabel = l10n.timeRemaining('${remainingMinutes}m');
      }
    }

    final nouveauPrimaryAction = primaryItem == null
        ? null
        : _toNouveauAction(
            primaryItem,
            focusNode: primaryFocusNode,
            progress: playbackProgress,
            trailingLabel: remainingLabel,
            onArrowUp:
                NavigationLayout.focusNavbarNotifier.value != null ||
                    widget.upTarget != null
                ? _focusUpTarget
                : null,
            onArrowDown: widget.downTarget != null ? _focusDownTarget : null,
            onArrowLeft: _focusSidebar,
            onArrowRight: secondaryNodes.isNotEmpty
                ? () => secondaryNodes.first.requestFocus()
                : widget.onArrowRightAtEnd,
          );

    final secondaryActions = orderedSecondary.asMap().entries.map((entry) {
      final index = entry.key;
      final action = entry.value;

      return _toNouveauAction(
        action,
        focusNode: secondaryNodes[index],
        onArrowUp:
            NavigationLayout.focusNavbarNotifier.value != null ||
                widget.upTarget != null
            ? _focusUpTarget
            : null,
        onArrowDown: widget.downTarget != null ? _focusDownTarget : null,
        // With no primary button there is nothing to the left of the first
        // secondary, so fall back to the sidebar the primary would have used.
        onArrowLeft: index == 0
            ? (primaryItem == null
                  ? _focusSidebar
                  : () => primaryFocusNode.requestFocus())
            : () => secondaryNodes[index - 1].requestFocus(),
        onArrowRight: index == secondaryNodes.length - 1
            ? widget.onArrowRightAtEnd
            : () => secondaryNodes[index + 1].requestFocus(),
      );
    }).toList();

    final rowContent = NouveauActionButtons(
      primaryAction: nouveauPrimaryAction,
      secondaryActions: secondaryActions,
      maxVisibleButtons: prefs.get(UserPreferences.detailButtonsMaxVisible),
    );

    final downloads = seerrItemDownloads(viewModel);

    final withDownloads = downloads == null
        ? rowContent
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [rowContent, SeerrItemDownloadBars(state: downloads)],
          );

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      child: withDownloads,
    );
  }

  Widget _buildActions(BuildContext context) {
    final featuredBook = viewModel.seriesFeaturedBook;
    final item = featuredBook ?? viewModel.item!;
    final l10n = AppLocalizations.of(context);
    // Only grab initial focus when this screen is actually in front. A settings
    // panel change (detail style or theme) rebuilds the details underneath the
    // open panel, and without this guard the play button would autofocus and
    // pull focus off the panel and onto the media page.
    final autofocusPlay =
        !PlatformDetection.useMobileUi && !SettingsPanel.isOpenNotifier.value;

    if (item.type == 'Person') {
      return _buildPersonBar(context, item, l10n, autofocusPlay: autofocusPlay);
    }

    final prefs = GetIt.instance<UserPreferences>();
    _ensureTvPlayFocus(item.id);

    final actionList = _buildActionList(
      context,
      item,
      featuredBook,
      l10n,
      prefs,
      autofocusPlay: autofocusPlay,
    );

    if (_style.isNouveau) {
      return _buildNouveauBar(context, item, actionList, l10n, prefs);
    }

    var allItems = actionList.allItems;
    if (AppColorScheme.accentTitles) {
      var neonSlot = 0;
      allItems = allItems.map((action) {
        if (action.isCustomWidget) return action;
        final accentColor = neonSlot.isEven
            ? AppColorScheme.accent
            : AppColorScheme.accentSecondary;
        neonSlot += 1;
        return action.copyWith(neonAccentColor: accentColor);
      }).toList();
    }

    final compact =
        (_style.isModern && detailIsCompact(context)) ||
        !useDesktopDetailLayout(context);
    final desktopScale = detailDesktopScale();
    // Marquee's phone row is centered with a fixed gap (MarqueeMetrics.stripGap).
    final buttonSpacing = _style.isMarquee && compact
        ? 8.0
        : compact
        ? 4.0
        : 8.0 * desktopScale;
    final buttonRunSpacing = compact ? 10.0 : 12.0 * desktopScale;
    final stacked = _stackedLayout(context);
    final rowFit = _rowFit(
      context,
      stacked,
      hasPrimary: actionList.primary != null,
    );
    final maxVisible = _calculateMaxVisibleButtons(context, rowFit);
    // Only a full line of circles spreads to end flush with Play. A shorter
    // one keeps the usual gap rather than drifting apart.
    double circleSpacing(int circles) =>
        stacked != null && circles >= stacked.circles
        ? stacked.spacing
        : buttonSpacing;

    List<DetailActionItem> primaryItems;
    List<DetailActionItem> extraItems;
    bool needsOverflow;

    final bool isTvSeries = item.type == 'Series';
    final bool isTvSeason = item.type == 'Season';
    final bool isModernMobile = _style.isModern && detailIsCompact(context);
    final storedLimit = prefs.get(UserPreferences.detailButtonsMaxVisible);
    final prefLimit = _style.capsAll && storedLimit == -1 ? 0 : storedLimit;
    final bool isTwoColumnLayout = DetailButtonCapacity.usesTwoColumnLayout(
      itemType: item.type,
      isModernMobile: isModernMobile,
      overflowAsMenu: _style.overflowAsMenu,
      buttonLimit: prefLimit,
      userArranged: prefs.get(detailButtonLayout.orderPreference).isNotEmpty,
    );

    // The buttons only fold into More once they stop fitting on one line.
    // Measuring the worst case, where whichever button is focused has grown
    // to its widest, means focus can never push the end of the row past the
    // column and behind the Next Up card. Hosts that do not report a width
    // fall back to the count for this device.
    final rowBudget = widget.rowMaxWidth;
    final playLabel = allItems
        .where((action) => !action.isCustomWidget && action.isPrimary)
        .map((action) => action.label)
        .firstOrNull;
    final fitsOneLine = prefLimit == -1
        ? true
        : (_style.isModern && rowBudget != null
              ? DetailButtonCapacity.modernRowWorstWidth(
                      allItems.length,
                      buttonSpacing,
                      _modernPlayFocusedWidth(playLabel),
                      scale: detailModernButtonScale(context),
                    ) <=
                    rowBudget
              : allItems.length <= maxVisible);

    if (isTwoColumnLayout && fitsOneLine) {
      primaryItems = allItems;
      extraItems = const [];
      needsOverflow = false;
    } else if (isTwoColumnLayout) {
      final List<DetailActionItem> prim = [];
      final List<DetailActionItem> ext = [];
      for (final action in allItems) {
        if (!action.isCustomWidget) {
          final isManagement = isTvSeries
              ? _isSeriesManagementAction(action)
              : (isTvSeason
                    ? _isSeasonManagementAction(action)
                    : _isManagementAction(action));
          if (isManagement) {
            ext.add(action);
          } else {
            prim.add(action);
          }
        } else {
          prim.add(action);
        }
      }
      primaryItems = prim;
      extraItems = ext;
      needsOverflow = extraItems.isNotEmpty;
    } else {
      // On mobile the full-width primary sits on its own row, so it does not
      // occupy a slot in the secondary row: exclude it from the count and split.
      final split = DetailButtonCapacity.countSplit(
        totalButtons: allItems.length,
        maxVisible: maxVisible,
        isModernMobile: isModernMobile,
        overflowAsMenu: _style.overflowAsMenu,
        countCapped: prefLimit == -1
            ? false
            : (prefLimit > 0
                  ? true
                  : (compact ||
                        PlatformDetection.isTV ||
                        widget.maxVisibleButtonsOverride != null ||
                        rowFit != null)),
      );
      final int visibleCount = split.visibleCount;
      needsOverflow = split.needsOverflow;
      if (needsOverflow) {
        primaryItems = allItems.take(visibleCount).toList();
        extraItems = allItems.skip(visibleCount).toList();
      } else {
        primaryItems = allItems;
        extraItems = const [];
      }
    }

    // Add to My Recordings lives in the More menu only, so the visible row
    // stays as it is even when a recording has few buttons.
    const claimId = DetailButtonActionId(DetailButton.addToMyRecordings);
    final claimItem = primaryItems
        .where((action) => action.id == claimId)
        .firstOrNull;
    if (claimItem != null) {
      primaryItems = [
        for (final action in primaryItems)
          if (action.id != claimId) action,
      ];
      extraItems = [...extraItems, claimItem];
      needsOverflow = true;
    }

    _rowPrimaryIds = [for (final action in primaryItems) action.id];
    _rowExtraIds = [for (final action in extraItems) action.id];
    _overflowItems = const [];

    // The page's own nodes stay with their slot, so an action that moves into
    // or out of one changes node. Focus follows the action, not the node.
    final focused = FocusManager.instance.primaryFocus;
    final focusedAction = _nodeByAction.entries
        .where((entry) => identical(entry.value, focused))
        .firstOrNull
        ?.key;
    final nodeByAction = <DetailActionId, FocusNode>{};
    Widget keyed(DetailActionItem action, Widget wired, FocusNode node) {
      nodeByAction[action.id] = node;
      return KeyedSubtree(key: ValueKey(action.id), child: wired);
    }

    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final Widget rowContent;
    if (!needsOverflow) {
      final normalizedButtons = allItems.asMap().entries.map((entry) {
        final index = entry.key;
        final action = entry.value;
        final fNode = index == allItems.length - 1
            ? (widget.actionRowRightFocusNode ?? _primaryNodePlain(index))
            : _primaryNodePlain(index);
        final wired = action.buildWidget(
          context,
          style: _style,
          focusNode: fNode,
          onArrowUp:
              NavigationLayout.focusNavbarNotifier.value != null ||
                  widget.upTarget != null
              ? _focusUpTarget
              : null,
          onArrowLeft: () {
            final step = isRtl ? 1 : -1;
            if (!_focusAdjacent(
              (i) => _primaryNodeAt(i, allItems.length),
              index + step,
              step,
              allItems.length,
            )) {
              _focusSidebar();
            }
          },
          onArrowDown: widget.downTarget != null ? _focusDownTarget : null,
          onArrowRight: () {
            if (index == 0 && _rightFromPlayLeavesRow) {
              widget.onArrowRightAtEnd!();
              return;
            }
            final step = isRtl ? -1 : 1;
            if (!_focusAdjacent(
              (i) => _primaryNodeAt(i, allItems.length),
              index + step,
              step,
              allItems.length,
            )) {
              (widget.onArrowRightAtEnd ?? () {})();
            }
          },
        );
        return keyed(action, wired, fNode);
      }).toList();
      final startsRow =
          _style.isModern && !_style.centerRow && !(_style.isMarquee && compact);
      final rowAlignment = startsRow
          ? AlignmentDirectional.centerStart
          : Alignment.center;
      // A classic tile grows a line when its label wraps, so the tiles line
      // up by their icons. Modern buttons share a height and stay centered.
      rowContent = prefLimit == -1
          ? HorizontalActionRow(
              spacing: buttonSpacing,
              buttonWidth: compact ? 80.0 : 108.0 * desktopScale,
              alignment: rowAlignment,
              crossAxisAlignment: _style.isModern
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: normalizedButtons,
            )
          : Align(
              alignment: rowAlignment,
              child: Wrap(
                spacing: circleSpacing(allItems.length - 1),
                runSpacing: buttonRunSpacing,
                crossAxisAlignment: _style.isModern
                    ? WrapCrossAlignment.center
                    : WrapCrossAlignment.start,
                alignment: startsRow
                    ? WrapAlignment.start
                    : WrapAlignment.center,
                children: normalizedButtons,
              ),
            );
    } else {
      final normalizedPrimaryButtons = primaryItems.asMap().entries.map((
        entry,
      ) {
        final index = entry.key;
        final action = entry.value;
        final fNode = _primaryNodePlain(index);
        final wired = action.buildWidget(
          context,
          style: _style,
          focusNode: fNode,
          onFocused: () => widget.onFocusExtra?.call(false),
          onArrowUp:
              NavigationLayout.focusNavbarNotifier.value != null ||
                  widget.upTarget != null
              ? _focusUpTarget
              : null,
          onArrowLeft: () {
            final step = isRtl ? 1 : -1;
            if (!_focusAdjacent(
              _primaryNodePlain,
              index + step,
              step,
              primaryItems.length,
            )) {
              _focusSidebar();
            }
          },
          onArrowRight: () {
            if (index == 0 && _rightFromPlayLeavesRow) {
              widget.onArrowRightAtEnd!();
              return;
            }
            // Skip any unmounted slot (e.g. hidden delete-download) and fall
            // through to the More button so it is always reachable.
            final step = isRtl ? -1 : 1;
            if (!_focusAdjacent(
              _primaryNodePlain,
              index + step,
              step,
              primaryItems.length,
            )) {
              (widget.actionRowRightFocusNode ?? _overflowMoreFocusNode)
                  .requestFocus();
            }
          },
          onArrowDown: _expanded
              ? () => _focusSecondRowButton(index, extraItems.length)
              : (widget.downTarget != null ? _focusDownTarget : null),
        );
        return keyed(action, wired, fNode);
      }).toList();

      final normalizedExtraButtons = extraItems.asMap().entries.map((entry) {
        final index = entry.key;
        final action = entry.value;
        final fNode = _extraFocusNode(index);
        final wired = action.buildWidget(
          context,
          style: _style,
          focusNode: fNode,
          onFocused: () {
            _ensureOverflowButtonVisible(context);
            widget.onFocusExtra?.call(true);
          },
          onArrowUp: () {
            if (index == extraItems.length - 1) {
              (widget.actionRowRightFocusNode ?? _overflowMoreFocusNode)
                  .requestFocus();
            } else {
              _focusFirstRowButton(index, primaryItems.length);
            }
          },
          onArrowDown: widget.downTarget != null ? _focusDownTarget : null,
          onArrowLeft: () {
            final step = isRtl ? 1 : -1;
            if (!_focusAdjacent(
              _extraFocusNode,
              index + step,
              step,
              extraItems.length,
            )) {
              _focusSidebar();
            }
          },
          onArrowRight: () {
            final step = isRtl ? -1 : 1;
            if (!_focusAdjacent(
              _extraFocusNode,
              index + step,
              step,
              extraItems.length,
            )) {
              (widget.onArrowRightAtEnd ?? () {})();
            }
          },
          suppressAutoScrollToTop: true,
        );
        return keyed(action, wired, fNode);
      }).toList();

      _overflowItems = extraItems;
      final moreButton = DetailActionButton(
        style: _style,
        label: _style.overflowAsMenu
            ? l10n.spotlightMoreActions
            : (_expanded ? l10n.less : l10n.more),
        icon: _style.overflowAsMenu
            ? Icons.more_horiz
            : (_expanded ? Icons.expand_less : Icons.expand_more),
        focusNode: widget.actionRowRightFocusNode ?? _overflowMoreFocusNode,
        onFocused: () => widget.onFocusExtra?.call(false),
        onArrowUp:
            NavigationLayout.focusNavbarNotifier.value != null ||
                widget.upTarget != null
            ? _focusUpTarget
            : null,
        onArrowDown: _expanded && extraItems.isNotEmpty
            ? () {
                _extraFocusNode(extraItems.length - 1).requestFocus();
              }
            : (widget.downTarget != null ? _focusDownTarget : null),
        onArrowLeft: () {
          // Scan back from the last primary slot, skipping any unmounted button
          // (e.g. hidden delete-download) so More can always return to the row.
          _focusAdjacent(
            _primaryNodePlain,
            isRtl ? 0 : primaryItems.length - 1,
            isRtl ? 1 : -1,
            primaryItems.length,
          );
        },
        onArrowRight: widget.onArrowRightAtEnd ?? () {},
        onPressed: _style.overflowAsMenu
            ? () => unawaited(_showOverflowMenu(context, extraItems))
            : () => setState(() => _expanded = !_expanded),
      );

      if (_style.isModern) {
        if (isTwoColumnLayout) {
          // Build a Row so the play pill (first button) can grow via Flexible
          // to fill available space — avoids text truncation for long labels.
          final pillButton = normalizedPrimaryButtons.isNotEmpty
              ? normalizedPrimaryButtons.first
              : null;
          final circleButtons = normalizedPrimaryButtons.skip(1).toList();

          Widget primaryRow = Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (pillButton != null)
                Flexible(fit: FlexFit.loose, child: pillButton),
              for (final btn in circleButtons) ...[
                SizedBox(width: buttonSpacing),
                btn,
              ],
              SizedBox(width: buttonSpacing),
              moreButton,
            ],
          );

          if (_expanded) {
            rowContent = Align(
              alignment: AlignmentDirectional.centerStart,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  primaryRow,
                  Padding(
                    padding: EdgeInsets.only(top: buttonRunSpacing),
                    child: Wrap(
                      spacing: buttonSpacing,
                      runSpacing: buttonRunSpacing,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.start,
                      children: normalizedExtraButtons,
                    ),
                  ),
                ],
              ),
            );
          } else {
            rowContent = Align(
              alignment: AlignmentDirectional.centerStart,
              child: primaryRow,
            );
          }
        } else {
          // Primary row keeps the More/Less button pinned at its end; the extra
          // buttons reveal in a second wrap below, so More/Less never moves.
          rowContent = Align(
            alignment: _style.centerRow || (_style.isMarquee && compact)
                ? Alignment.center
                : AlignmentDirectional.centerStart,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: circleSpacing(
                    primaryItems.length + (actionList.primary == null ? 1 : 0),
                  ),
                  runSpacing: buttonRunSpacing,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  // On mobile the collapsed row is full (overflow is active), so
                  // justify the tiles edge to edge with the full-width Play pill
                  // above instead of piling leftover space on the right.
                  alignment: compact
                      ? WrapAlignment.spaceBetween
                      : WrapAlignment.start,
                  children: [...normalizedPrimaryButtons, moreButton],
                ),
                if (_expanded) ...[
                  SizedBox(height: buttonRunSpacing),
                  // Force full width so spaceBetween has room to justify; unlike
                  // the collapsed row it has no full-width Play pill to stretch it.
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      spacing: circleSpacing(extraItems.length),
                      runSpacing: buttonRunSpacing,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      // Match the collapsed row: justify the revealed tiles edge
                      // to edge on mobile instead of piling space on the right.
                      alignment: compact
                          ? WrapAlignment.spaceBetween
                          : WrapAlignment.start,
                      children: normalizedExtraButtons,
                    ),
                  ),
                ],
              ],
            ),
          );
        }
      } else {
        rowContent = Align(
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Wrap(
                spacing: buttonSpacing,
                runSpacing: buttonRunSpacing,
                crossAxisAlignment: WrapCrossAlignment.start,
                alignment: WrapAlignment.center,
                children: [...normalizedPrimaryButtons, moreButton],
              ),
              if (_expanded) ...[
                SizedBox(height: buttonRunSpacing),
                Wrap(
                  spacing: buttonSpacing,
                  runSpacing: buttonRunSpacing,
                  crossAxisAlignment: WrapCrossAlignment.start,
                  alignment: WrapAlignment.center,
                  children: normalizedExtraButtons,
                ),
              ],
            ],
          ),
        );
      }
    }

    _nodeByAction = nodeByAction;
    final refocus = nodeByAction[focusedAction];
    if (refocus != null && !identical(refocus, focused)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && refocus.context?.mounted == true) refocus.requestFocus();
      });
    }

    // Under the row rather than in it, so a bar never takes a focus slot. The
    // row is left exactly as it was when nothing is downloading, since a Column
    // around it would re-align it.
    // Frost, Premiere and Stage show their own.
    final downloads = _style.isFrosted || _style.omitDownloads
        ? null
        : seerrItemDownloads(viewModel);
    final withDownloads = downloads == null
        ? rowContent
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              rowContent,
              // Space it off the buttons, or it reads as an underline.
              SizedBox(height: buttonRunSpacing),
              SeerrItemDownloadBars(state: downloads),
            ],
          );

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (focused == _rowHasFocus) return;
        _rowHasFocus = focused;
        if (!focused) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final scrollable = Scrollable.maybeOf(context);
          if (scrollable == null) return;
          final position = scrollable.position;
          if (position.pixels <= position.minScrollExtent) return;
          position.animateTo(
            position.minScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        });
      },
      child: withDownloads,
    );
  }

  String _formatResumePosition(Duration? position) {
    if (position == null) return '0:00';
    final h = position.inHours;
    final m = position.inMinutes.remainder(60);
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }
}

/// Request / Request More / Request 4K action for a Seerr media track, or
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
