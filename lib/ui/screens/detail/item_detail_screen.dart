import 'dart:async';

import '../../theme/focus_foreground.dart';
import '../../widgets/baked_gradient.dart';
import '../../widgets/bounded_network_image.dart';
import '../../widgets/offline_aware_image.dart';
import '../../widgets/anime_marker_badge.dart';
import '../../widgets/poster_badges.dart';
import '../../../data/repositories/anime_marker_repository.dart';
import '../../widgets/identify_dialog.dart';
import '../../widgets/media_badge.dart';
import '../admin/admin_nav.dart' show adminServerSupported;
import 'detail_admin_actions.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:moonfin_design/moonfin_design.dart';
import 'package:playback_core/playback_core.dart';
import 'package:server_core/server_core.dart';

import '../../../data/models/aggregated_item.dart';
import '../../../data/repositories/item_mutation_repository.dart';
import '../../../data/repositories/mdblist_repository.dart';
import '../../../data/repositories/multi_server_repository.dart';
import '../../../data/repositories/tmdb_repository.dart';
import '../../../data/services/background_service.dart';
import '../../../data/services/auto_download_service.dart';
import '../../../data/services/download_service.dart';
import '../../../data/utils/video_range_label.dart';
import '../../../data/utils/merged_copies.dart';
import '../../widgets/merged_copy_picker.dart';
import '../../../data/models/download_quality.dart';
import '../../../data/database/offline_database.dart';
import '../../../data/models/lyrics.dart';
import '../../../data/repositories/offline_repository.dart';
import '../../../data/services/media_server_client_factory.dart';
import '../../../data/services/book_reader_service.dart';
import '../../../data/services/theme_music_service.dart';
import '../../../data/services/youtube_stream_resolver.dart';
import '../../../data/viewmodels/item_detail_view_model.dart';
import '../../../data/viewmodels/seerr_media_detail_view_model.dart';
import '../../../data/services/incomplete_recordings_service.dart';
import '../../../data/services/plugin_sync_service.dart';
import '../../navigation/route_lifecycle_observer.dart';
import '../../navigation/home_refresh_bus.dart';
import '../../navigation/app_router.dart';
import '../../navigation/playback_launcher.dart';
import 'detail_buttons.dart';
import '../../../data/models/upcoming_episode_info.dart';
import '../../../preference/detail_metadata_layout.dart';
import '../../../preference/detail_section_layout.dart';
import 'upcoming_episode_badge.dart';
import 'detail_episode_images.dart';
import 'kids/kids_detail_content.dart';
import 'minimalist/minimalist_detail_content.dart';
import 'nouveau/nouveau_detail_content.dart';
import 'nouveau/hero/nouveau_action_buttons.dart';
import 'modern/modern_detail_content.dart';
import 'spotlight/spotlight_detail_content.dart';
import 'frost/frost_detail_content.dart';
import 'marquee/marquee_detail_content.dart';
import 'marquee/marquee_ticket.dart';
import 'premiere/premiere_detail_content.dart';
import 'quick_look/quick_look_detail_content.dart';
import 'stage/stage_detail_content.dart';
import 'person_links_row.dart';
import 'playlist_sort_filter_bar.dart';
import '../../widgets/skeleton/skeleton_detail_screen.dart';
import '../../widgets/skeleton/skeleton_shimmer.dart';
import '../../../data/repositories/seerr_repository.dart';
import '../../../data/services/seerr/seerr_api_models.dart';
import '../../../l10n/app_localizations.dart';
import '../../util/error_message.dart';
import '../../widgets/quick_return_wrapper.dart';
import '../../widgets/detail_reviews.dart';
import '../../widgets/trailer_picker.dart';
import '../../widgets/progress_snack_bar.dart';
import '../../../util/remote_subtitle_labels.dart';
import '../../../util/subtitle_appearance_schedule.dart';
import '../../../preference/preference_constants.dart';
import '../../../preference/user_preferences.dart';
import '../../../preference/seerr_preferences.dart';
import '../../../ui/mixins/focus_state_mixin.dart';
import '../../../auth/repositories/user_repository.dart';
import '../../../util/focus/key_event_utils.dart';
import '../../../util/clock_format.dart';
import '../../../util/date_format_util.dart';
import '../../../util/overview_text.dart';
import '../../../util/personal_rating_intervals.dart';
import '../../../util/seerr_credits.dart';
import '../../navigation/destinations.dart';
import '../../widgets/adaptive/adaptive_dialog.dart';
import '../../widgets/adaptive/sf_symbol.dart';
import '../../widgets/book/book_navigation.dart';
import '../../widgets/settings/settings_panel.dart';
import '../../widgets/add_to_playlist_dialog.dart';
import '../../widgets/logo_view.dart';
import '../../widgets/media_card.dart';
import '../../widgets/marquee_text.dart';
import '../../widgets/seerr/seerr_cancel_request_dialog.dart';
import '../../widgets/seerr/seerr_different_release_dialog.dart';
import '../../widgets/seerr/seerr_collection_banner.dart';
import '../../widgets/seerr/seerr_image_urls.dart';
import '../../widgets/seerr/seerr_item_chips.dart';
import '../../widgets/seerr/seerr_item_status.dart';
import '../../widgets/seerr/seerr_manage_requests_sheet.dart';
import '../../widgets/seerr/seerr_report_issue_dialog.dart';
import '../../widgets/silo_report_issue_dialog.dart';
import '../../widgets/seerr/seerr_request_action.dart';
import '../../widgets/seerr/seerr_request_dialog.dart';
import '../../widgets/seerr/seerr_stats_card.dart';
import '../../widgets/seerr/seerr_streaming_row.dart';
import '../../widgets/seerr/seerr_status_dot.dart';
import '../../widgets/seerr/seerr_status_pill.dart';
import '../../widgets/status_pill.dart';
import '../../widgets/change_artwork_dialog.dart';
import '../../widgets/navigation_layout.dart';
import '../../widgets/bottom_nav/bottom_navbar.dart';
import '../../widgets/horizontal_scroll_section.dart';
import '../../widgets/rating_display.dart';
import '../../widgets/personal_rating_dialog.dart';
import '../../widgets/track_action_dialog.dart';
import '../../widgets/track_selector_dialog.dart';
import '../../widgets/remote_play_to_session_dialog.dart';
import '../../widgets/fullscreen_backdrop_switcher.dart';
import '../../widgets/seerr_icons.dart';
import '../../widgets/focus/can_claim_initial_focus.dart';
import '../../widgets/focus/context_action.dart';
import '../../widgets/focus/context_menu_sheet.dart';
import '../../widgets/live_tv/incomplete_recording.dart';
import '../../widgets/live_tv/shared_recording_warning.dart';
import '../../../data/services/recording_owners_service.dart';
import '../../widgets/focus/dpad_list_tile.dart';
import '../../widgets/focus/focusable_button.dart';
import '../../widgets/focus/menu_action_row.dart';
import '../../widgets/focus/request_initial_focus.dart';
import '../../widgets/overlay_sheet.dart';
import '../../../playback/external_player_policy.dart';
import '../../../playback/hdr_stream_capability.dart';
import '../../../playback/known_defects.dart';
import '../../../playback/media3_player_backend.dart';
import '../../../playback/server_shuffle_queue.dart';
import '../../../syncplay/syncplay_manager.dart';
import '../../../watch_party/silo_watch_party_manager.dart';
import '../livetv/recording_from_start.dart';
import '../watch_party/silo_watch_party_screen.dart';
import '../watch_party/watch_together_route.dart';
import '../../../util/audio_labels.dart';
import '../../../util/detail_trailer.dart';
import '../../../util/download_utils.dart';
import '../../../util/episode_playability.dart';
import '../../../util/item_watch_state.dart';
import '../../../util/season_queue_context.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../../util/focus/input_mode_tracker.dart';
import '../../../util/language_matching.dart';
import '../../../util/media_source_summary.dart';
import '../../../util/subtitle_track_logic.dart';
import '../../../util/audio_track_logic.dart';
import '../../../util/artwork_request_size.dart';
import '../../../util/platform_detection.dart';
import '../../../util/original_title.dart';
import '../../../util/signed_in_server_features.dart';
import '../../../util/wheel_scroll_controller.dart';
import 'detail_hold.dart';
import 'detail_layout_metrics.dart';
import 'play_item_on_screen.dart';

part 'actions/detail_action_controller.dart';
part 'actions/detail_action_host.dart';
part 'actions/detail_dialogs.dart';
part 'actions/detail_download_buttons.dart';
part 'actions/detail_playback_launcher.dart';
part 'actions/detail_track_and_server_actions.dart';
part 'book/book_author_detail_screen.dart';
part 'buttons/detail_button_capacity.dart';
part 'buttons/detail_button_faces.dart';
part 'buttons/detail_overflow_menu.dart';
part 'buttons/horizontal_action_row.dart';
part 'classic/classic_detail_content.dart';
part 'music/artist_album_headers.dart';
part 'music/detail_track_list.dart';
part 'person/person_display_settings_dialog.dart';
part 'person/person_filmography_rows.dart';
part 'person/person_header.dart';
part 'sections/detail_cast_row.dart';
part 'sections/detail_chapters_row.dart';
part 'sections/detail_episode_card.dart';
part 'sections/detail_episodes_row.dart';
part 'sections/detail_features_row.dart';
part 'sections/detail_metadata_section.dart';
part 'sections/detail_next_up_card.dart';
part 'sections/detail_seasons_row.dart';
part 'sections/detail_section_header.dart';
part 'sections/detail_seerr_actions.dart';
part 'sections/detail_similar_row.dart';
part 'shared/detail_focus_helpers.dart';
part 'shared/detail_media_helpers.dart';
part 'shared/detail_metadata_row.dart';
part 'shared/detail_overview.dart';
part 'shared/detail_poster_image.dart';

const _textShadows = [Shadow(blurRadius: 4, color: Colors.black54)];

bool _isCompact(BuildContext context) => detailIsCompact(context);

bool _useDesktopDetailLayout(BuildContext context) =>
    useDesktopDetailLayout(context);

double _desktopUiScale({UserPreferences? prefs}) =>
    detailDesktopScale(prefs: prefs);

/// How far below its top edge every row starts its cards, so each section's
/// title sits the same distance from the row under it.
const double _kDetailRowTopInset = 4.0;

/// The UI scale the modern buttons are drawn at. A compact layout keeps its
/// fixed sizes like the rest of the screen does.
double _modernButtonScale(BuildContext context) =>
    _isCompact(context) ? 1.0 : _desktopUiScale();

const _destructiveRed = Color(0xFFD32F2F);
const _destructiveRedDim = Color(0xFFB71C1C);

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

String _deleteFailureMessage(
  AppLocalizations l10n,
  DeleteItemFailure failure, {
  required bool isPlaylist,
}) {
  // Lacking the Jellyfin delete permission is the usual reason this fails, so
  // it gets its own string.
  if (failure.statusCode == 401 || failure.statusCode == 403) {
    return l10n.requestErrorPermission;
  }
  final detail = failure.detail;
  if (detail == null || detail.isEmpty) {
    return isPlaylist ? l10n.failedToDeletePlaylist : l10n.failedToDeleteItem;
  }
  return l10n.failedToDeleteItemWithError(detail);
}

/// Runs the delete once the caller has navigated away, so the result comes
/// back through the root navigator rather than the disposed detail screen.
void _deleteItemInBackground(
  ItemDetailViewModel viewModel, {
  required bool isPlaylist,
}) {
  unawaited(
    viewModel.deleteItem().then((failure) {
      // Ask for the refresh before looking for a context, otherwise a missing
      // navigator would also skip the refresh.
      if (failure == null) {
        homeRefreshBus.requestNowOrAfterNavigation();
      }

      final activeContext =
          appRouter.routerDelegate.navigatorKey.currentContext;
      if (activeContext == null || !activeContext.mounted) return;
      final l10n = AppLocalizations.of(activeContext);

      ScaffoldMessenger.of(activeContext).showSnackBar(
        failure == null
            ? SnackBar(content: Text(l10n.itemDeleted))
            : SnackBar(
                content: Text(
                  _deleteFailureMessage(l10n, failure, isPlaylist: isPlaylist),
                ),
                backgroundColor: _destructiveRed,
              ),
      );
    }),
  );
}

/// For a Live TV recording other users also own, asks the shared warning
/// instead of the generic delete confirmation. Null when it isn't a shared
/// recording, so the caller shows today's confirmation. Any item is asked
/// about, since a finished recording comes back as an Episode, Movie or Video;
/// the plugin only names owners for recordings.
Future<bool?> _confirmSharedRecordingDelete(
  BuildContext context,
  AggregatedItem item,
) async {
  if (item.isFolder || item.type == 'Playlist') return null;
  if (!ownersCoverServer(item.serverId)) return null;
  final others = await freshOtherOwners(OwnedKind.item, item.id);
  if (others.isEmpty || !context.mounted) return null;
  return confirmSharedDelete(context, others);
}

Future<bool> _showDeleteConfirmationDialog(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final confirmed = await showFocusRestoringDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog.adaptive(
      backgroundColor: const Color(0xFF171717),
      title: Text(title, style: const TextStyle(color: Colors.white)),
      content: Text(message, style: const TextStyle(color: Colors.white70)),
      actions: [
        adaptiveDialogAction(
          onPressed: () => Navigator.pop(ctx, false),
          focusRingColor: AppColorScheme.accent,
          child: Text(AppLocalizations.of(ctx).cancel),
        ),
        adaptiveDialogAction(
          onPressed: () => Navigator.pop(ctx, true),
          isDestructive: true,
          backgroundColor: _destructiveRedDim,
          focusedBackgroundColor: _destructiveRed,
          child: Text(
            AppLocalizations.of(ctx).delete,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );

  return confirmed == true;
}

class ItemDetailScreen extends StatefulWidget {
  final String itemId;
  final String? serverId;
  final bool autoPlay;
  final String? libraryId;

  /// Only used to resolve an IMDb-keyed Seerr id by searching for it.
  final String? seerrTitle;

  /// The season the viewer came from, when it is not this item's own season —
  /// see [ItemDetailViewModel.contextSeasonId].
  final String? contextSeasonId;

  /// Opens as Quick Look's drawer over the screen underneath, which keeps its
  /// own backdrop and theme music.
  final bool quickLook;

  /// The item as the card that opened this page held it, drawn while the full
  /// item loads. A link or a reload has none and loads by id alone.
  final AggregatedItem? cardItem;

  const ItemDetailScreen({
    super.key,
    required this.itemId,
    this.serverId,
    this.autoPlay = false,
    this.seerrTitle,
    this.contextSeasonId,
    this.quickLook = false,
    this.libraryId,
    this.cardItem,
  });

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen>
    with WidgetsBindingObserver, RouteAware {
  late final ItemDetailViewModel _viewModel;
  final _backgroundService = GetIt.instance<BackgroundService>();
  final _themeMusicService = GetIt.instance<ThemeMusicService>();
  final _prefs = GetIt.instance<UserPreferences>();
  // Backdrop swaps (ambient service, focused-track scrubbing) are frequent;
  // driving them through a notifier repaints only the backdrop, not the tree.
  final ValueNotifier<String?> _backdropUrl = ValueNotifier<String?>(null);
  StreamSubscription<String?>? _backgroundSub;
  bool _themeMusicStarted = false;
  bool _seerrRedirectDone = false;
  String? _selectedMediaSourceId;
  bool _showNavbar = true;
  bool _actionsExpanded = false;
  bool _fullPageOpened = false;
  Timer? _focusedBackdropDebounce;
  String? _lastFocusedBackdropItemId;
  String? _lastDetailBackdropKey;
  String? _lastDetailItemId;
  bool _showedCardCopy = false;
  final GlobalKey<NouveauDetailContentState> _nouveauContentKey =
      GlobalKey<NouveauDetailContentState>();
  final Map<String, String> _focusedPrimaryBackdropUrlCache =
      <String, String>{};
  FocusNode? _initialContentFocusNode;
  ModalRoute<dynamic>? _observedRoute;
  late DetailSectionVisibility _sectionVisibility;

  FocusNode _ensureInitialFocusNode() => _initialContentFocusNode ??= FocusNode(
    debugLabel: 'detailInitialContent',
  );

  /// Shows and movies get their own page in Kids Mode.
  bool get _isKidsPage =>
      _prefs.get(UserPreferences.kidsModeEnabled) &&
      const {'Series', 'Movie'}.contains(_viewModel.item?.type);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _themeMusicService.registerDetailScreen(this);
    final factory = GetIt.instance<MediaServerClientFactory>();
    final client = widget.serverId != null
        ? factory.getClientIfExists(widget.serverId!) ??
              GetIt.instance<MediaServerClient>()
        : GetIt.instance<MediaServerClient>();
    _viewModel = ItemDetailViewModel(
      itemId: widget.itemId,
      serverId: widget.serverId,
      contextSeasonId: widget.contextSeasonId,
      client: client,
      mutations: ItemMutationRepository(client),
      mdbListRepository: GetIt.instance<MdbListRepository>(),
      tmdbRepository: GetIt.instance<TmdbRepository>(),
      libraryId: widget.libraryId,
      cardItem: widget.cardItem,
    );
    _viewModel.seerrOnlyTitle = widget.seerrTitle;
    _viewModel.addListener(_onChanged);
    _sectionVisibility = DetailSectionVisibility.of(_prefs);
    _prefs.addListener(_onPrefsChanged);
    GetIt.instance<PluginSyncService>().addListener(_onPrefsChanged);
    if (GetIt.instance.isRegistered<IncompleteRecordingsService>()) {
      GetIt.instance<IncompleteRecordingsService>().addListener(_onPrefsChanged);
    }
    _viewModel.load();

    _backdropUrl.value = _backgroundService.currentUrl;
    _backgroundSub = _backgroundService.backgroundStream.listen((url) {
      // Ignore null: a child screen clearing the shared service on its way out
      // must not blank this screen's backdrop after it has been restored.
      if (mounted && url != null) {
        _backdropUrl.value = url;
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == null || route == _observedRoute) return;
    if (_observedRoute != null) {
      routeLifecycleObserver.unsubscribe(this);
    }
    _observedRoute = route;
    routeLifecycleObserver.subscribe(this, route);
  }

  @override
  void didPopNext() {
    super.didPopNext();

    unawaited(_viewModel.syncUserDataIfStale());

    // Every style needs this cleared, not just Nouveau. The card focused on the
    // way out never got its backdrop applied, and _onBackdropItemFocused turns
    // away a repeat of the same id.
    _lastFocusedBackdropItemId = null;

    final nouveauState = _nouveauContentKey.currentState;
    final nouveauHandled =
        nouveauState?.restoreBackdropAfterResume() ?? false;

    if (!nouveauHandled && !widget.quickLook) {
      final item = _viewModel.item;
      if (item != null) {
        _backgroundService.setBackground(item, context: BlurContext.details);
        final nextUrl = _backgroundService.currentUrl;

        // Keep the last good backdrop if the service has none to give (e.g. after
        // returning from a child with no backdrop that cleared the shared service).
        if (nextUrl != null && nextUrl != _backdropUrl.value) {
          _backdropUrl.value = nextUrl;
        }
      }
    }

    // A pushed child screen (e.g. a similar item) clears the shared play-button
    // notifier on its way out; reclaim it so focus restoration finds this screen.
    if (!PlatformDetection.useMobileUi && _initialContentFocusNode != null) {
      NavigationLayout.focusDetailsPlayButtonNotifier.value =
          _initialContentFocusNode;
    }

    _resumeThemeMusicIfEligible();
  }

  @override
  void didPushNext() {
    super.didPushNext();
    _focusedBackdropDebounce?.cancel();
    // This screen stays mounted under the pushed route, so dispose does not run.
    // Stop the theme so it does not keep playing over the screen on top; the
    // paired didPopNext resumes it on return.
    _themeMusicService.fadeOutAndStop();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        (state == AppLifecycleState.inactive &&
            !PlatformDetection.isDesktop &&
            !PlatformDetection.isWeb) ||
        state == AppLifecycleState.detached) {
      _themeMusicService.fadeOutAndStop();
      return;
    }

    if (state == AppLifecycleState.resumed) {
      _resumeThemeMusicIfEligible();
    }
  }

  @override
  void dispose() {
    if (_observedRoute != null) {
      routeLifecycleObserver.unsubscribe(this);
      _observedRoute = null;
    }
    WidgetsBinding.instance.removeObserver(this);
    _themeMusicService.unregisterDetailScreen(this);
    _backgroundSub?.cancel();
    _focusedBackdropDebounce?.cancel();
    if (!widget.quickLook &&
        _backgroundService.currentUrl == _backdropUrl.value) {
      _backgroundService.clearBackgrounds();
    }
    _backdropUrl.dispose();
    _viewModel.removeListener(_onChanged);
    _prefs.removeListener(_onPrefsChanged);
    try {
      GetIt.instance<PluginSyncService>().removeListener(_onPrefsChanged);
      if (GetIt.instance.isRegistered<IncompleteRecordingsService>()) {
        GetIt.instance<IncompleteRecordingsService>().removeListener(
          _onPrefsChanged,
        );
      }
    } catch (_) {}
    _viewModel.dispose();
    _initialContentFocusNode?.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    final resolvedLibraryId = _viewModel.seerrResolvedLibraryId;
    if (resolvedLibraryId != null && !_seerrRedirectDone) {
      _seerrRedirectDone = true;
      // A notify can arrive mid build, and pushing a route from there throws.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.pushReplacement(Destinations.item(resolvedLibraryId));
        }
      });
      return;
    }
    setState(() {});
    final item = _viewModel.item;
    if (item != null &&
        widget.quickLook &&
        !_fullPageOpened &&
        _viewModel.state == ItemDetailState.ready &&
        !detailPageDraws(item.type)) {
      // Quick Look draws what Stage and Premiere do. Anything else gets its
      // full page instead of a drawer.
      _fullPageOpened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openFullPage();
      });
      return;
    }
    _maybeLoadParentCollections();
    if (item != null) {
      final useTrackBackdrop = usesFirstTrackBackdrop(item, _viewModel.tracks);
      final backdropKey = detailBackdropKey(_backgroundService, item);
      bool needInitialBackdrop = _lastDetailBackdropKey != backdropKey;
      if (useTrackBackdrop && _lastFocusedBackdropItemId == null) {
        needInitialBackdrop = true;
      }

      if (needInitialBackdrop) {
        _lastDetailBackdropKey = backdropKey;
        _focusedPrimaryBackdropUrlCache.clear();

        final target = useTrackBackdrop ? _viewModel.tracks.first : item;
        if (!widget.quickLook) {
          _backgroundService.setBackground(
            target,
            context: BlurContext.details,
          );
          _backdropUrl.value = _backgroundService.currentUrl;
        }

        if (useTrackBackdrop) {
          _onBackdropItemFocused(_viewModel.tracks.first);
        }
      }
      if (_viewModel.isCardCopy) {
        _showedCardCopy = true;
      } else if (_showedCardCopy) {
        _showedCardCopy = false;
        // The card copy's content clears the play-button target on its way
        // out, after the full item's content has claimed it.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              _viewModel.state == ItemDetailState.ready &&
              !PlatformDetection.useMobileUi &&
              _initialContentFocusNode != null) {
            NavigationLayout.focusDetailsPlayButtonNotifier.value =
                _initialContentFocusNode;
          }
        });
      }
      if (!_viewModel.isCardCopy && _lastDetailItemId != item.id) {
        _lastDetailItemId = item.id;
        if (item.mediaSources.isNotEmpty) {
          _selectedMediaSourceId = item.mediaSources.first['Id']?.toString();
        } else {
          _selectedMediaSourceId = null;
        }
      }
      // The card's copy hasn't been through the parental gate yet.
      if (!_themeMusicStarted && !widget.quickLook && !_viewModel.isCardCopy) {
        _themeMusicStarted = true;
        _themeMusicService.playForItem(item);
      }
    }
  }

  /// Swaps Quick Look's drawer for the full page at the same address.
  void _openFullPage() {
    final uri = GoRouterState.of(context).uri;
    context.pushReplacement(
      uri
          .replace(queryParameters: {...uri.queryParameters, 'full': 'true'})
          .toString(),
    );
  }

  /// Quick Look's full page is Modern.
  DetailScreenStyle get _style {
    if (widget.quickLook) return DetailScreenStyle.quickLook;
    final style = _prefs.effectiveDetailScreenStyle;
    return style == DetailScreenStyle.quickLook
        ? DetailScreenStyle.modern
        : style;
  }

  void _onBackdropItemFocused(AggregatedItem focusedItem) {
    final itemId = focusedItem.id;
    if (_lastFocusedBackdropItemId == itemId) return;
    _lastFocusedBackdropItemId = itemId;
    _focusedBackdropDebounce?.cancel();

    _focusedBackdropDebounce = Timer(const Duration(milliseconds: 80), () {
      if (!mounted || _lastFocusedBackdropItemId != itemId) return;

      final hasBackdrop =
          focusedItem.backdropImageTags.isNotEmpty ||
          (focusedItem.parentBackdropItemId != null &&
              focusedItem.parentBackdropImageTags.isNotEmpty);

      if (!hasBackdrop) {
        final tag = focusedItem.primaryImageTag;
        if (tag != null) {
          final cacheKey = '${focusedItem.id}:$tag';
          final url = _focusedPrimaryBackdropUrlCache.putIfAbsent(
            cacheKey,
            () => _viewModel.imageApi.getPrimaryImageUrl(
              focusedItem.id,
              maxHeight: 1080,
              tag: tag,
            ),
          );
          if (url != _backdropUrl.value) {
            _backgroundService.setBackgroundUrl(
              url,
              context: BlurContext.details,
            );
            _backdropUrl.value = url;
          }
          return;
        }
      }

      _backgroundService.setBackground(focusedItem, context: BlurContext.details);
      final nextUrl = _backgroundService.currentUrl;
      if (nextUrl != _backdropUrl.value) {
        _backdropUrl.value = nextUrl;
      }
    });
  }

  void _onPrefsChanged() {
    if (!mounted) return;
    final sections = DetailSectionVisibility.of(_prefs);
    final sectionsChanged = sections != _sectionVisibility;
    _sectionVisibility = sections;
    setState(() {});
    _maybeLoadParentCollections();
    if (sectionsChanged) _recoverFocusAfterSectionChange();
  }

  void _maybeLoadParentCollections() {
    const section = DetailSection.collections;
    final style = _style;
    final drawsCollections = style == DetailScreenStyle.frost
        ? !detailPageDraws(_viewModel.item?.type)
        : section.isAvailableIn(style);
    if (!widget.quickLook &&
        drawsCollections &&
        _sectionVisibility.shows(section)) {
      unawaited(_viewModel.loadParentCollections());
    }
  }

  /// A change synced from another device can take away the section that has
  /// focus. Focus then falls back to the scope around it, where a remote has
  /// nothing to move from, so it goes back to the top of the page.
  void _recoverFocusAfterSectionChange() {
    if (PlatformDetection.useMobileUi) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ModalRoute.of(context)?.isCurrent == false) return;
      final focused = FocusManager.instance.primaryFocus;
      if (focused != null && focused is! FocusScopeNode) return;
      final node = _initialContentFocusNode;
      // A node keeps its last context after its widget goes, so check that
      // the context is still mounted, not just that it has one.
      if (node != null &&
          node.context?.mounted == true &&
          node.canRequestFocus) {
        node.requestFocus();
      }
    });
  }

  void _resumeThemeMusicIfEligible() {
    final item = _viewModel.item;
    if (item == null || widget.quickLook || _viewModel.isCardCopy) return;
    // There is no theme song on a server that has never heard of this title.
    if (_viewModel.isSeerrOnly) return;

    _themeMusicStarted = true;
    _themeMusicService.playForItem(item);
  }

  @override
  Widget build(BuildContext context) {
    final type = _viewModel.item?.type;
    final useTargetNode = type != null && type != 'Photo';
    final node = useTargetNode ? _ensureInitialFocusNode() : null;
    final lastCollapse = ExpandableBiography.lastCollapseTime;
    final now = DateTime.now();
    final wasCollapsedRecently =
        lastCollapse != null &&
        now.difference(lastCollapse) < const Duration(milliseconds: 350);

    // Albums/playlists hide the chrome on TV/desktop (their split hero owns the
    // top area); on mobile they need the back arrow like every other screen.
    final isAlbumOrPlaylist = type == 'MusicAlbum' || type == 'Playlist';
    final showNavigationChrome =
        _viewModel.state == ItemDetailState.ready &&
        _showNavbar &&
        (!isAlbumOrPlaylist || _isCompact(context));
    // A Kids Mode page has its own Home pill in place of the back arrow.
    final kidsPage = _viewModel.state == ItemDetailState.ready && _isKidsPage;
    // Follows the scroll flag rather than the chrome. Albums and playlists
    // switch the chrome off at every scroll position on TV and desktop, so
    // gating on it leaves those pages with no way back at all.
    final showBackButton =
        !kidsPage && (_viewModel.state != ItemDetailState.ready || _showNavbar);

    if (widget.quickLook) {
      return RequestInitialFocus(
        targetNode: node,
        child: QuickLookFrame(child: _buildBody(context)),
      );
    }

    Widget body = NavigationLayout(
      showBackButton: showBackButton,
      showNavigationChrome: showNavigationChrome,
      child: _buildBody(context),
    );

    if (!PlatformDetection.isTV) {
      final content = body;
      body = ValueListenableBuilder<NavbarPosition?>(
        valueListenable: NavigationLayout.positionNotifier,
        builder: (context, position, child) {
          void reveal() {
            if (!_showNavbar && mounted) setState(() => _showNavbar = true);
          }

          return Stack(
            children: [
              Positioned.fill(child: child!),
              if (!_showNavbar) ...[
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 90,
                  child: _NavbarRevealZone(onReveal: reveal),
                ),
                if (position == NavbarPosition.left)
                  Positioned(
                    top: 0,
                    left: 0,
                    bottom: 0,
                    width: 80,
                    child: _NavbarRevealZone(onReveal: reveal),
                  ),
              ],
            ],
          );
        },
        child: content,
      );
    }

    body = PopScope(canPop: !wasCollapsedRecently, child: body);
    return RequestInitialFocus(
      targetNode: node,
      child: Scaffold(backgroundColor: Colors.black, body: body),
    );
  }

  Widget _buildModernContent() {
    return ModernDetailContent(
      viewModel: _viewModel,
      prefs: _prefs,
      backdropUrl: _backdropUrl,
      selectedMediaSourceId: _selectedMediaSourceId,
      initialFocusNode: _ensureInitialFocusNode(),
      onSelectedMediaSourceChanged: (id) {
        setState(() => _selectedMediaSourceId = id);
        _viewModel.load(mediaSourceId: id);
      },
      onBackdropItemFocused: _onBackdropItemFocused,
      autoPlay: widget.autoPlay,
      onPlayFromChapter: (position) => unawaited(
        _playDetailItemFromChapter(
          context,
          _viewModel,
          _viewModel.item!,
          position,
          _selectedMediaSourceId,
        ),
      ),
      onToggleNavbar: (show) => setState(() => _showNavbar = show),
      actionsExpanded: _actionsExpanded,
      onActionsExpandedChanged: (val) =>
          setState(() => _actionsExpanded = val),
      onCollapseBiography: () => setState(() {}),
    );
  }

  Widget _buildSpotlightContent() {
    return SpotlightDetailContent(
      viewModel: _viewModel,
      prefs: _prefs,
      backdropUrl: _backdropUrl,
      selectedMediaSourceId: _selectedMediaSourceId,
      initialFocusNode: _ensureInitialFocusNode(),
      onSelectedMediaSourceChanged: (id) {
        setState(() => _selectedMediaSourceId = id);
        _viewModel.load(mediaSourceId: id);
      },
      onBackdropItemFocused: _onBackdropItemFocused,
      autoPlay: widget.autoPlay,
      onPlayFromChapter: (position) => unawaited(
        _playDetailItemFromChapter(
          context,
          _viewModel,
          _viewModel.item!,
          position,
          _selectedMediaSourceId,
        ),
      ),
      onToggleNavbar: (show) => setState(() => _showNavbar = show),
      actionsExpanded: _actionsExpanded,
      onActionsExpandedChanged: (val) =>
          setState(() => _actionsExpanded = val),
      onCollapseBiography: () => setState(() {}),
    );
  }

  Widget _buildBody(BuildContext context) {
    return switch (_viewModel.state) {
      ItemDetailState.loading => DetailScreenSkeleton(
        style: _style,
        prefs: _prefs,
      ),
      // Nothing about the title, deliberately. No artwork, no name, and no
      // retry, which would read as an invitation.
      ItemDetailState.blocked => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AdaptiveIcon(
              Icons.lock_outline,
              color: Colors.white54,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context).itemBlockedByParentalControls,
              style: const TextStyle(color: Colors.white54),
            ),
          ],
        ),
      ),
      ItemDetailState.error => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AdaptiveIcon(
              Icons.error_outline,
              color: Colors.white54,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              describeError(_viewModel.error!, AppLocalizations.of(context)),
              style: const TextStyle(color: Colors.white54),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _viewModel.load,
              child: Text(AppLocalizations.of(context).retry),
            ),
          ],
        ),
      ),
      ItemDetailState.ready => _guardCardCopy(switch (_style) {
        DetailScreenStyle.classic => _DetailContent(
          viewModel: _viewModel,
          prefs: _prefs,
          backdropUrl: _backdropUrl,
          selectedMediaSourceId: _selectedMediaSourceId,
          initialFocusNode: _ensureInitialFocusNode(),
          onSelectedMediaSourceChanged: (id) {
            setState(() => _selectedMediaSourceId = id);
            _viewModel.load(mediaSourceId: id);
          },
          onBackdropItemFocused: _onBackdropItemFocused,
          autoPlay: widget.autoPlay,
        ),

        DetailScreenStyle.modern => _buildModernContent(),

        DetailScreenStyle.spotlight =>
          detailFallsBackToModern(_viewModel.item?.type)
            ? _buildModernContent()
            : _buildSpotlightContent(),

        DetailScreenStyle.nouveau =>
          detailFallsBackToModern(_viewModel.item?.type)
            ? _buildModernContent()
            : NouveauDetailContent(
                key: _viewModel.isCardCopy ? null : _nouveauContentKey,
                viewModel: _viewModel,
                prefs: _prefs,
                backdropUrl: _backdropUrl,
                selectedMediaSourceId: _selectedMediaSourceId,
                initialFocusNode: _ensureInitialFocusNode(),
                onSelectedMediaSourceChanged: (id) {
                  setState(() => _selectedMediaSourceId = id);
                  _viewModel.load(mediaSourceId: id);
                },
                onBackdropItemFocused: _onBackdropItemFocused,
                autoPlay: widget.autoPlay,
                onPlayFromChapter: (position) => unawaited(
                  _playDetailItemFromChapter(
                    context,
                    _viewModel,
                    _viewModel.item!,
                    position,
                    _selectedMediaSourceId,
                  ),
                ),
                actionsExpanded: _actionsExpanded,
                onActionsExpandedChanged: (val) =>
                    setState(() => _actionsExpanded = val),
              ),

        DetailScreenStyle.minimalist =>
          _isKidsPage
              ? KidsDetailContent(
                  viewModel: _viewModel,
                  prefs: _prefs,
                  selectedMediaSourceId: _selectedMediaSourceId,
                  initialFocusNode: _ensureInitialFocusNode(),
                  onSelectedMediaSourceChanged: (id) {
                    setState(() => _selectedMediaSourceId = id);
                    _viewModel.load(mediaSourceId: id);
                  },
                  autoPlay: widget.autoPlay,
                )
              : MinimalistDetailContent(
                  viewModel: _viewModel,
                  prefs: _prefs,
                  backdropUrl: _backdropUrl,
                  selectedMediaSourceId: _selectedMediaSourceId,
                  initialFocusNode: _ensureInitialFocusNode(),
                  onSelectedMediaSourceChanged: (id) {
                    setState(() => _selectedMediaSourceId = id);
                    _viewModel.load(mediaSourceId: id);
                  },
                  autoPlay: widget.autoPlay,
                  actionsExpanded: _actionsExpanded,
                  onActionsExpandedChanged: (val) =>
                      setState(() => _actionsExpanded = val),
                ),

        DetailScreenStyle.stage =>
          detailPageDraws(_viewModel.item?.type)
            ? StageDetailContent(
                viewModel: _viewModel,
                prefs: _prefs,
                backdropUrl: _backdropUrl,
                selectedMediaSourceId: _selectedMediaSourceId,
                initialFocusNode: _ensureInitialFocusNode(),
                onSelectedMediaSourceChanged: (id) {
                  setState(() => _selectedMediaSourceId = id);
                  _viewModel.load(mediaSourceId: id);
                },
                autoPlay: widget.autoPlay,
                actionsExpanded: _actionsExpanded,
                onActionsExpandedChanged: (val) =>
                    setState(() => _actionsExpanded = val),
                onToggleNavbar: (show) => setState(() => _showNavbar = show),
                onCollapseBiography: () => setState(() {}),
              )
            : _buildModernContent(),

        DetailScreenStyle.premiere =>
          detailPageDraws(_viewModel.item?.type)
            ? PremiereDetailContent(
                viewModel: _viewModel,
                prefs: _prefs,
                backdropUrl: _backdropUrl,
                selectedMediaSourceId: _selectedMediaSourceId,
                initialFocusNode: _ensureInitialFocusNode(),
                onSelectedMediaSourceChanged: (id) {
                  setState(() => _selectedMediaSourceId = id);
                  _viewModel.load(mediaSourceId: id);
                },
                autoPlay: widget.autoPlay,
                actionsExpanded: _actionsExpanded,
                onActionsExpandedChanged: (val) =>
                    setState(() => _actionsExpanded = val),
                onToggleNavbar: (show) => setState(() => _showNavbar = show),
              )
            : _buildModernContent(),

        DetailScreenStyle.quickLook =>
          detailPageDraws(_viewModel.item?.type)
            ? QuickLookDetailContent(
                viewModel: _viewModel,
                prefs: _prefs,
                selectedMediaSourceId: _selectedMediaSourceId,
                initialFocusNode: _ensureInitialFocusNode(),
                onSelectedMediaSourceChanged: (id) {
                  setState(() => _selectedMediaSourceId = id);
                  _viewModel.load(mediaSourceId: id);
                },
                autoPlay: widget.autoPlay,
                actionsExpanded: _actionsExpanded,
                onActionsExpandedChanged: (val) =>
                    setState(() => _actionsExpanded = val),
                onOpenFullPage: _openFullPage,
              )
            : const SizedBox.shrink(),

        DetailScreenStyle.frost =>
          detailPageDraws(_viewModel.item?.type)
            ? FrostDetailContent(
                viewModel: _viewModel,
                prefs: _prefs,
                selectedMediaSourceId: _selectedMediaSourceId,
                initialFocusNode: _ensureInitialFocusNode(),
                onSelectedMediaSourceChanged: (id) {
                  setState(() => _selectedMediaSourceId = id);
                  _viewModel.load(mediaSourceId: id);
                },
                autoPlay: widget.autoPlay,
                actionsExpanded: _actionsExpanded,
                onActionsExpandedChanged: (val) =>
                    setState(() => _actionsExpanded = val),
              )
            : _buildModernContent(),

        DetailScreenStyle.marquee => MarqueeDetailContent(
          viewModel: _viewModel,
          prefs: _prefs,
          backdropUrl: _backdropUrl,
          selectedMediaSourceId: _selectedMediaSourceId,
          initialFocusNode: _ensureInitialFocusNode(),
          onSelectedMediaSourceChanged: (id) {
            setState(() => _selectedMediaSourceId = id);
            _viewModel.load(mediaSourceId: id);
          },
          autoPlay: widget.autoPlay,
          actionsExpanded: _actionsExpanded,
          onActionsExpandedChanged: (val) =>
              setState(() => _actionsExpanded = val),
          onPlayFromChapter: (position) => unawaited(
            _playDetailItemFromChapter(
              context,
              _viewModel,
              _viewModel.item!,
              position,
              _selectedMediaSourceId,
            ),
          ),
        ),
      }),
    };
  }

  // The card's copy is only drawn. Nothing on it can be pressed or focused,
  // and the full item builds the content afresh, so each style sets itself up
  // and takes the first focus from the whole item.
  Widget _guardCardCopy(Widget content) {
    final cardCopy = _viewModel.isCardCopy;
    return IgnorePointer(
      ignoring: cardCopy,
      child: ExcludeFocus(
        excluding: cardCopy,
        child: KeyedSubtree(
          key: ValueKey(cardCopy),
          child: DetailHoldScope(
            held: cardCopy || !_viewModel.actionsSettled,
            child: content,
          ),
        ),
      ),
    );
  }
}

/// The Classic layout on its own, so a test can drive its focus without
/// standing up everything the full screen reaches for.
@visibleForTesting
Widget classicDetailContentForTesting({
  required ItemDetailViewModel viewModel,
  required UserPreferences prefs,
  FocusNode? initialFocusNode,
}) => _DetailContent(
  viewModel: viewModel,
  prefs: prefs,
  backdropUrl: ValueNotifier<String?>(null),
  onSelectedMediaSourceChanged: (_) {},
  initialFocusNode: initialFocusNode,
);

/// Silo's requests have no people, so there the person's name is searched
/// instead.
void _openRequestsForPerson(BuildContext context, AggregatedItem item) {
  final client =
      GetIt.instance<MediaServerClientFactory>().getClientIfExists(
        item.serverId,
      ) ??
      GetIt.instance<MediaServerClient>();
  context.push(
    client.serverType == ServerType.silo
        ? Destinations.searchRequestsWith(item.name)
        : Destinations.seerrPerson(item.tmdbId!),
  );
}

class DetailActionButtons extends StatefulWidget {
  /// The actions this row draws, when its screen owns them. The screen then
  /// starts, updates and disposes it, and runs autoPlay. Null: the row makes
  /// its own from its other fields.
  final DetailActionController? controller;
  final ItemDetailViewModel viewModel;
  final String? itemId;
  final String? selectedMediaSourceId;
  final ValueChanged<String?> onSelectedMediaSourceChanged;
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

  /// For a style with room for no more than [maxVisibleButtonsOverride], so
  /// All folds the rest under More there too.
  final bool capsAll;

  /// Invoked when the right arrow is pressed on the rightmost visible button.
  /// Lets a host layout move focus out of the button cluster (e.g. into a tab
  /// rail) instead of trapping it.
  final VoidCallback? onArrowRightAtEnd;

  /// Renders the "modern" detail style: a high-contrast Play pill plus circular
  /// secondary icon buttons. Defaults to the classic square layout.
  final bool modernStyle;

  /// Renders the "nouveau" detail style: a dedicated cinematic action layout
  /// with Nouveau-specific overflow, progress, and directional focus behavior.
  final bool nouveauStyle;

  /// In modern style, render the primary Play as a full-width pill (portrait).
  /// When false Play sits inline with the other buttons (landscape).
  final bool fullWidthPrimary;

  /// Spotlight mode: the overflow button is an ellipsis that opens a popup
  /// menu of the remaining actions instead of expanding them inline, and the
  /// count split applies to every item type (the Series/Season two-column
  /// heuristic is bypassed). Overflow also triggers strictly, so never more
  /// than [maxVisibleButtonsOverride] minus the ellipsis slot stays inline,
  /// even when the menu would hold a single action.
  final bool overflowAsMenu;

  /// How wide the column hosting the row is. The two column layout measures
  /// its buttons against this to decide when they stop fitting on one line,
  /// which the per device count gets wrong in a column this narrow. With
  /// [fullWidthPrimary] or [overflowAsMenu] it also caps how many buttons
  /// show before the rest move behind the ellipsis.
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

  /// Leaves the audio, subtitle and version buttons out of the row, for a
  /// style that offers them on their own through
  /// [DetailActionButtonsState.trackChoices].
  final bool omitTrackButtons;

  /// Leaves out the download status when the page shows its own.
  final bool omitDownloads;

  /// A focused circle keeps its resting size and shows its label under it
  /// instead of growing to fit it, for a row too narrow for a circle to grow.
  final bool labelsUnderCircles;

  /// Centers the modern row under a centered title instead of starting it at
  /// the leading edge.
  final bool centerRow;

  /// Frost's toolbar: Play is a white pill and the rest are bare icons that
  /// take a lighter platter when focused, with the label floating above.
  final bool frosted;

  /// Marquee's strip: Play is a ticket with [marqueeStub] on its stub and the
  /// rest are square icon buttons. Needs [modernStyle].
  final bool marqueeStyle;
  final String? marqueeStub;

  const DetailActionButtons({
    super.key,
    this.controller,
    required this.viewModel,
    this.itemId,
    this.selectedMediaSourceId,
    required this.onSelectedMediaSourceChanged,
    this.tvPlayFocusNode,
    this.upTarget,
    this.downTarget,
    this.onRequestFocus,
    this.autoPlay = false,
    this.maxVisibleButtonsOverride,
    this.capsAll = false,
    this.onArrowRightAtEnd,
    this.modernStyle = false,
    this.nouveauStyle = false,
    this.fullWidthPrimary = false,
    this.overflowAsMenu = false,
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
    this.omitTrackButtons = false,
    this.omitDownloads = false,
    this.labelsUnderCircles = false,
    this.centerRow = false,
    this.frosted = false,
    this.marqueeStyle = false,
    this.marqueeStub,
  });

  @override
  State<DetailActionButtons> createState() => DetailActionButtonsState();
}

class _DolbyVisionPlayDecision {
  final bool forceTranscode;
  final DolbyVisionFallbackBehavior? rememberBehavior;

  const _DolbyVisionPlayDecision({
    required this.forceTranscode,
    this.rememberBehavior,
  });
}

class DetailActionButtonsState extends State<DetailActionButtons>
    implements DetailActionHost {
  /// Everything the buttons do; this state only draws them and moves focus.
  late DetailActionController _actions;

  /// Whether this row made [_actions] and so runs its lifecycle.
  bool get _ownsActions => widget.controller == null;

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
  final Map<Object, FocusNode> _actionFocusNodes = {};

  /// What sits in each slot of the first and second row in the last build.
  List<Object> _rowPrimaryIds = const [];
  List<Object> _rowExtraIds = const [];

  /// The node each action was given in the last build.
  Map<Object, FocusNode> _nodeByAction = const {};

  FocusNode _actionFocusNode(Object id) => _actionFocusNodes.putIfAbsent(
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

  _DetailActionButton _copyActionButton(
    _DetailActionButton button, {
    VoidCallback? onFocused,
    VoidCallback? onArrowUp,
    VoidCallback? onArrowDown,
    VoidCallback? onArrowLeft,
    VoidCallback? onArrowRight,
    FocusNode? focusNode,
    bool? autofocus,
    bool? suppressAutoScrollToTop,
  }) {
    return _DetailActionButton(
      label: button.label,
      icon: button.icon,
      iconBuilder: button.iconBuilder,
      onPressed: button.onPressed,
      onLongPress: button.onLongPress,
      onFocused: onFocused ?? button.onFocused,
      onArrowUp: onArrowUp ?? button.onArrowUp,
      onArrowDown: onArrowDown ?? button.onArrowDown,
      onArrowLeft: onArrowLeft ?? button.onArrowLeft,
      onArrowRight: onArrowRight ?? button.onArrowRight,
      isActive: button.isActive,
      activeColor: button.activeColor,
      focusNode: focusNode ?? button.focusNode,
      autofocus: autofocus ?? button.autofocus,
      neonAccentColor: button.neonAccentColor,
      suppressAutoScrollToTop:
          suppressAutoScrollToTop ?? button.suppressAutoScrollToTop,
      isPrimary: button.isPrimary,
    );
  }

  /// Applies the row's per-slot focus node and arrow wiring to any action
  /// widget, including the download/delete wrappers that are not themselves
  /// _DetailActionButtons (without this they never join the d-pad chain).
  Widget _wireButton(
    Widget button, {
    VoidCallback? onFocused,
    VoidCallback? onArrowUp,
    VoidCallback? onArrowDown,
    VoidCallback? onArrowLeft,
    VoidCallback? onArrowRight,
    FocusNode? focusNode,
    bool? autofocus,
    bool? suppressAutoScrollToTop,
  }) {
    if (button is _DetailActionButton) {
      return _copyActionButton(
        button,
        onFocused: onFocused,
        onArrowUp: onArrowUp,
        onArrowDown: onArrowDown,
        onArrowLeft: onArrowLeft,
        onArrowRight: onArrowRight,
        focusNode: focusNode,
        autofocus: autofocus,
        suppressAutoScrollToTop: suppressAutoScrollToTop,
      );
    }
    if (button is _DownloadButton) {
      return _DownloadButton(
        actions: button.actions,
        item: button.item,
        resolveAudioStreamIndex: button.resolveAudioStreamIndex,
        viewModel: button.viewModel,
        focusNode: focusNode,
        onFocused: onFocused,
        onArrowUp: onArrowUp,
        onArrowDown: onArrowDown,
        onArrowLeft: onArrowLeft,
        onArrowRight: onArrowRight,
        suppressAutoScrollToTop: suppressAutoScrollToTop ?? false,
      );
    }
    if (button is _DeleteDownloadButton) {
      return _DeleteDownloadButton(
        actions: button.actions,
        item: button.item,
        focusNode: focusNode,
        onFocused: onFocused,
        onArrowUp: onArrowUp,
        onArrowDown: onArrowDown,
        onArrowLeft: onArrowLeft,
        onArrowRight: onArrowRight,
        suppressAutoScrollToTop: suppressAutoScrollToTop ?? false,
      );
    }
    return button;
  }

  NouveauAction _toNouveauAction(
    _DetailActionButton button, {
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
      label: button.label,
      icon: button.icon,
      iconBuilder: button.iconBuilder,
      onPressed: button.onPressed,
      onLongPress: button.onLongPress,
      onFocused: onFocused ?? button.onFocused,
      onArrowUp: onArrowUp ?? button.onArrowUp,
      onArrowDown: onArrowDown ?? button.onArrowDown,
      onArrowLeft: onArrowLeft ?? button.onArrowLeft,
      onArrowRight: onArrowRight ?? button.onArrowRight,
      focusNode: focusNode ?? button.focusNode,
      autofocus: button.autofocus,
      isActive: button.isActive,
      activeColor: button.activeColor,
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
      widget.fullWidthPrimary && widget.onArrowRightAtEnd != null;

  /// The narrowest the focused Play pill is drawn at, below
  /// [DetailButtonCapacity.modernFocusedFloor] so a short label does not
  /// reserve the width of a long one.
  static const _modernPlayFocusedFloor = 140.0;

  /// The width the focused Play pill actually takes, which is its label plus
  /// the icon, the gap and the padding around them. Bounded by the same cap
  /// the pill is drawn within, so a label too long to fit is measured at the
  /// width it ends up ellipsised to rather than the width it wanted.
  double _modernPlayFocusedWidth(String? label) {
    final scale = _modernButtonScale(context);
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
    if (widget.marqueeStyle) return;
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
  List<Widget> _overflowButtons = const [];

  /// Opens the More menu, as its button does, for a style that offers it
  /// elsewhere too (Marquee's long press on a season poster). Does nothing
  /// when every action fits on the row.
  void openOverflowMenu() {
    if (!mounted || !widget.overflowAsMenu) return;
    unawaited(_showOverflowMenu(context, _overflowButtons));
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
    if (!widget.modernStyle ||
        !widget.overflowAsMenu ||
        width == null ||
        _isCompact(context)) {
      return null;
    }
    final scale = _desktopUiScale();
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
    if (!widget.modernStyle ||
        !widget.fullWidthPrimary ||
        width == null ||
        _isCompact(context)) {
      return null;
    }
    return DetailButtonCapacity.stackedRowLayout(
      width,
      scale: _desktopUiScale(),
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
      final maxItems = widget.modernStyle ? 11 : 7;
      final desktopScale = _desktopUiScale();
      final maxTVButtons = (maxItems / desktopScale).floor();
      return maxTVButtons > 2 ? maxTVButtons : 2;
    }
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compact =
        (widget.modernStyle && _isCompact(context)) ||
        !_useDesktopDetailLayout(context);
    final desktopScale = _desktopUiScale();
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
  void didUpdateWidget(covariant DetailActionButtons oldWidget) {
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
      _actions._selectedAudioIndex = null;
      _actions._selectedSubtitleIndex = null;
    }
    _actions
      ..widgetUpdated(itemChanged: oldWidget.itemId != widget.itemId)
      ..maybeAutoPlay(requested: widget.autoPlay);
  }

  bool _isManagementButton(_DetailActionButton button) {
    return button.icon == Icons.check_circle ||
        button.icon == Icons.check_circle_outline ||
        button.icon == Icons.favorite ||
        button.icon == Icons.playlist_add ||
        button.icon == Icons.delete_outline ||
        button.icon == Icons.movie_outlined;
  }

  bool _isSeasonManagementButton(_DetailActionButton button) {
    return button.icon == Icons.check_circle ||
        button.icon == Icons.check_circle_outline ||
        button.icon == Icons.favorite ||
        button.icon == Icons.playlist_add ||
        button.icon == Icons.settings;
  }

  bool _isSeriesManagementButton(_DetailActionButton button) {
    return button.icon == Icons.check_circle ||
        button.icon == Icons.check_circle_outline ||
        button.icon == Icons.favorite ||
        button.icon == Icons.playlist_add ||
        button.icon == Icons.settings ||
        button.icon == Icons.movie_outlined;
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
          child: _buildActions(context),
        ),
      ),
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
      final canFavorite = viewModel.supportsPersonFavorites;
      // On a phone every button is a round tile with its label underneath,
      // Seerr included, rather than one wide Favorite.
      final compact = _isCompact(context);
      // Marquee's person page lists the Seerr credits itself.
      final hasSeerrButton =
          compact &&
          !widget.marqueeStyle &&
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
          _DetailActionButton(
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
        _DetailActionButton(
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
                  (widget.tvPlayFocusNode ?? _primaryFocusNode(0))
                      .requestFocus();
                }
              : _focusSidebar,
          onArrowRight: hasSeerrButton
              ? () => _primaryFocusNode(2).requestFocus()
              : widget.onArrowRightAtEnd ?? () {},
        ),
        if (hasSeerrButton)
          _DetailActionButton(
            label: GetIt.instance<SeerrPreferences>().labelOrDefault(
              l10n.seerr,
            ),
            iconBuilder: (size, color) => SeerrIcon(size: size, color: color),
            focusNode: _primaryFocusNode(2),
            onPressed: () {
              _openRequestsForPerson(context, item);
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
      final alignStart =
          widget.modernStyle && !(widget.marqueeStyle && compact);
      return Align(
        alignment: alignStart ? Alignment.centerLeft : Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: alignStart
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            Wrap(
              spacing: widget.modernStyle ? 12.0 : 8.0,
              runSpacing: 12.0,
              crossAxisAlignment: widget.modernStyle
                  ? WrapCrossAlignment.center
                  : WrapCrossAlignment.start,
              alignment: alignStart
                  ? WrapAlignment.start
                  : WrapAlignment.center,
              children: normalizedPrimaryButtons,
            ),
            PersonLinksRow(
              item: item,
              accounts: viewModel.personAccounts,
              alignment: alignStart
                  ? WrapAlignment.start
                  : WrapAlignment.center,
              padding: const EdgeInsets.only(top: 16),
            ),
          ],
        ),
      );
    }

    final prefs = GetIt.instance<UserPreferences>();
    final shows = _actions._buttonVisibility();

    final isPhoto = item.type == 'Photo';
    final isBook = _isReadableBookItem(item);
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
    final audioStreams = _actions._streamsForTrackSelectors(
      item,
      selectedSource,
    ).where((s) => s['Type'] == 'Audio').toList();

    final canShowDownloadActions =
        _isDownloadable(item.type) && userCanDownload();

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

    _ensureTvPlayFocus(item.id);

    final playButton = _DetailActionButton(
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
          _actions._play(
            context,
            targetEp,
            resume: seasonRewatchEp != null || seasonNextUpEp != null,
          );
        } else {
          // A watched series or box set may have an episode being rewatched,
          // which only the queue fetched on play can tell.
          _actions._play(
            context,
            item,
            resume: isBoxSet
                ? !boxSetAllUnwatched
                : (!isPhoto && (hasProgress || (isSeries && isFullyWatched))),
          );
        }
      },
      onLongPress: isVideo
          ? () => _actions._showAdvancedPlaybackMenu(context, item)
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

    final byButton = <DetailButton, Widget>{
      if (_actions._supportsShuffle(item) && shows(DetailButton.shuffle))
        DetailButton.shuffle: _DetailActionButton(
          label: (item.type == 'MusicArtist' || item.type == 'AlbumArtist')
              ? l10n.shuffleAll
              : l10n.shuffle,
          icon: Icons.shuffle_rounded,
          onPressed: () => _actions._shuffle(context, item),
        ),
      if (item.type == 'Series' ||
          (isBoxSet
              ? !(boxSetAllWatched || boxSetAllUnwatched)
              : (hasProgress && !isPhoto)))
        DetailButton.restart: _DetailActionButton(
          label: isBook ? l10n.startOver : l10n.restart,
          icon: Icons.restart_alt,
          onPressed: () => _actions._play(context, item),
          onLongPress: isVideo
              ? () => _actions._showAdvancedPlaybackMenu(
                  context,
                  item,
                  forceStartOver: true,
                )
              : null,
        ),
      if (!widget.omitTrackButtons &&
          isPlayableVideo &&
          audioStreams.length > 1 &&
          shows(DetailButton.audio))
        DetailButton.audio: _DetailActionButton(
          label: l10n.audio,
          icon: Icons.audiotrack,
          onPressed: () => _actions._showAudioSelector(context, audioStreams),
        ),
      if (!widget.omitTrackButtons &&
          isPlayableVideo &&
          (subtitleStreams.isNotEmpty ||
              _actions._canDownloadRemoteSubtitles(item)) &&
          shows(DetailButton.subtitles))
        DetailButton.subtitles: _DetailActionButton(
          label: l10n.subtitles,
          icon: Icons.subtitles,
          onPressed: () => _actions._openSubtitleSelector(context, item),
        ),
      if (!widget.omitTrackButtons &&
          isPlayableMedia &&
          item.mediaSources.length > 1 &&
          shows(DetailButton.version))
        DetailButton.version: _DetailActionButton(
          label: l10n.version,
          icon: Icons.video_file,
          onPressed: () =>
              _actions._showVersionSelector(context, item.mediaSources),
          isActive: widget.selectedMediaSourceId != null,
          activeColor: AppColorScheme.accent,
        ),
      // Copies on one server alone, such as two libraries' editions, have
      // no other server to switch to.
      if (copies.map((copy) => copy.serverId).toSet().length > 1 &&
          !viewModel.isSeerrOnly &&
          shows(DetailButton.server))
        DetailButton.server: _DetailActionButton(
          label: mergedServerName(item.serverId),
          icon: Icons.dns_rounded,
          onPressed: () => _actions._switchServer(context, item, copies),
        ),
      if (!isBook && !PlatformDetection.isTV && shows(DetailButton.cast))
        DetailButton.cast: _DetailActionButton(
          label: l10n.cast,
          icon: Icons.cast,
          onPressed: () => _actions._castToDevice(context, item),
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
        DetailButton.trailer: _DetailActionButton(
          label: l10n.trailer,
          icon: Icons.movie_outlined,
          onPressed: () => viewModel.isSeerrOnly
              ? _actions._playSeerrTrailer(
                  context,
                  item.name,
                  seerr!.state.relatedVideos,
                  seerrTrailer!,
                )
              : _actions._playTrailer(context, item),
        ),
      if (!isBook &&
          !isPhoto &&
          (_actions._isInSyncPlayGroup() || _actions._canPickForWatchParty()) &&
          shows(DetailButton.watchWithGroup))
        DetailButton.watchWithGroup: _DetailActionButton(
          label: l10n.watchWithGroup,
          icon: Icons.groups_rounded,
          onPressed: () => _actions._isInSyncPlayGroup()
              ? _actions._watchWithGroup(context, item)
              : _actions._pickForWatchParty(context, item),
        ),
      if (shows(DetailButton.watched))
        DetailButton.watched: _DetailActionButton(
          label: isBook
              ? (item.isPlayed ? l10n.finished : l10n.unread)
              : (item.isPlayed ? l10n.watched : l10n.unwatched),
          icon: item.isPlayed ? Icons.check_circle : Icons.check_circle_outline,
          onPressed: viewModel.togglePlayed,
          isActive: item.isPlayed,
          activeColor: AppColorScheme.accent,
        ),
      if (shows(DetailButton.favorite))
        DetailButton.favorite: _DetailActionButton(
          label: item.isFavorite ? l10n.favorited : l10n.favorite,
          icon: Icons.favorite,
          onPressed: viewModel.toggleFavorite,
          isActive: item.isFavorite,
          activeColor: const Color(0xFFFF4757),
        ),
      if (_ratableItemTypes.contains(item.type) &&
          viewModel.supportsPersonalRating &&
          shows(DetailButton.personalRating))
        DetailButton.personalRating: _DetailActionButton(
          label: _actions._personalRatingActionLabel(l10n, item),
          icon: switch (_actions._personalRatingStyle()) {
            PersonalRatingStyle.thumbs =>
              _actions._displayRatingLikes(item) == true
                  ? Icons.thumb_up
                  : _actions._displayRatingLikes(item) == false
                  ? Icons.thumb_down
                  : Icons.thumb_up_outlined,
            PersonalRatingStyle.stars => Icons.star_outline,
            PersonalRatingStyle.numeric => Icons.numbers,
          },
          iconBuilder: (size, color) => _PersonalRatingActionIcon(
            style: _actions._personalRatingStyle(),
            intervals: _actions._personalRatingIntervals(),
            rating: item.personalRating,
            likes: _actions._displayRatingLikes(item),
            size: size,
            color: color,
          ),
          onPressed: viewModel.isRatingMutationInProgress
              ? () {}
              : () => _actions._showPersonalRatingDialog(context),
          isActive: _actions._displayRatingLikes(item) != null,
          activeColor: Colors.amber,
        ),
      if (!isBook &&
          shows(DetailButton.playlist) &&
          itemServerSupports(item.serverId, (f) => f.supportsPlaylists))
        DetailButton.playlist: _DetailActionButton(
          label: l10n.addToPlaylist,
          icon: Icons.playlist_add,
          onPressed: () => AddToPlaylistDialog.show(
            context,
            itemIds: [item.id],
            serverId: item.serverId,
          ),
        ),
      if (canShowDownloadActions && shows(DetailButton.download))
        DetailButton.download: _DownloadButton(
          actions: _actions,
          // Led by the picked version so the size estimate and the download
          // follow it.
          item: withPreferredMediaSource(item, widget.selectedMediaSourceId),
          resolveAudioStreamIndex: () => _actions._effectiveAudioStreamIndex(
            _actions._mediaStreamsForCurrentSelection(item),
          ),
          viewModel: viewModel,
        ),
      if (canShowDownloadActions &&
          shows(DetailButton.deleteFiles) &&
          _actions._availableOffline)
        DetailButton.deleteFiles: _DeleteDownloadButton(
          actions: _actions,
          item: item,
        ),
      if ((item.type == 'Episode' || item.type == 'Season') &&
          item.seriesId != null &&
          shows(DetailButton.goToSeries))
        DetailButton.goToSeries: _DetailActionButton(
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
        DetailButton.goToSeries: _DetailActionButton(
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
        DetailButton.seerrRequest: ?_seerrRequestButton(
          context,
          seerr,
          l10n,
          is4k: false,
        ),
      if (shows(DetailButton.seerrRequest4k))
        DetailButton.seerrRequest4k: ?_seerrRequestButton(
          context,
          seerr,
          l10n,
          is4k: true,
        ),
      if (seerr != null && shows(DetailButton.seerrWatchlist))
        DetailButton.seerrWatchlist: _DetailActionButton(
          label: onWatchlist ? l10n.removeFromWatchlist : l10n.addToWatchlist,
          icon: onWatchlist ? Icons.bookmark : Icons.bookmark_border,
          onPressed: () => seerr.toggleWatchlist(),
          isActive: onWatchlist,
          activeColor: AppColorScheme.accent,
        ),
      if (viewModel.siloIssueKind != null &&
          shows(DetailButton.seerrReportIssue))
        DetailButton.seerrReportIssue: _DetailActionButton(
          label: l10n.reportIssue,
          icon: Icons.report_problem_outlined,
          onPressed: () =>
              showSiloReportIssueDialog(context: context, vm: viewModel),
        )
      else if (seerr != null &&
          seerr.canReportIssue &&
          shows(DetailButton.seerrReportIssue))
        DetailButton.seerrReportIssue: _DetailActionButton(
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
        DetailButton.seerrManage: _DetailActionButton(
          label: l10n.manageRequests,
          icon: Icons.rule,
          onPressed: () =>
              showSeerrManageRequestsSheet(context: context, vm: seerr),
        ),
      if (incompleteRecordingFor(item.id) != null &&
          shows(DetailButton.keepAsComplete))
        DetailButton.keepAsComplete: _DetailActionButton(
          label: l10n.keepAsComplete,
          icon: DetailButton.keepAsComplete.icon,
          onPressed: () => keepRecordingAsComplete(context, item.id),
        ),
      if (_actions._canClaimRecording(item) &&
          shows(DetailButton.addToMyRecordings))
        DetailButton.addToMyRecordings: _DetailActionButton(
          label: l10n.addToMyRecordings,
          icon: DetailButton.addToMyRecordings.icon,
          onPressed: () => _actions._claimRecording(context, item),
        ),
      if (_actions._adminActionsFor(item).isNotEmpty &&
          shows(DetailButton.admin))
        DetailButton.admin: _DetailActionButton(
          label: l10n.admin,
          icon: Icons.settings,
          onPressed: () => _actions._showAdminDialog(context, item),
          isActive: true,
          activeColor: const Color(0xFFD32F2F),
        ),
    };

    // Taking a request back rides in the same arrangement slot as the track's
    // request button, so moving or hiding seerrRequest carries its cancel
    // along with it. Swapping a stuck download for another release rides with
    // Manage Requests the same way, since both are an admin's request tools,
    // and that keeps the synced button arrangement free of a new id.
    final cancelByButton = <DetailButton, Widget>{
      if (shows(DetailButton.seerrRequest))
        DetailButton.seerrRequest: ?_seerrCancelButton(
          context,
          seerr,
          l10n,
          is4k: false,
        ),
      if (shows(DetailButton.seerrRequest4k))
        DetailButton.seerrRequest4k: ?_seerrCancelButton(
          context,
          seerr,
          l10n,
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
        DetailButton.seerrManage: _DetailActionButton(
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
    final Widget? primaryAction;
    if (viewModel.isSeerrOnly) {
      // One slot covers both tracks, since the sheet it opens carries the
      // quality switch. It is built off the HD track, falling back to the 4K
      // one for a viewer who is only allowed that.
      Widget? requestSlot(bool is4k) => _seerrRequestButton(
        context,
        seerr,
        l10n,
        is4k: is4k,
        qualityToggle: true,
        isPrimary: true,
        focusNode: _tvPlayFocusNode,
        autofocus: autofocusPlay,
      );
      // A title with nothing left to ask for leads with its cancel instead, so
      // focus still has a primary button to land on. The row then drops that
      // copy rather than offering the same button twice.
      Widget? cancelSlot() {
        for (final slot in [
          DetailButton.seerrRequest,
          DetailButton.seerrRequest4k,
        ]) {
          final cancel = _seerrCancelButton(
            context,
            seerr,
            l10n,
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
      primaryAction = playButton;
    }

    final extrasButton = widget.onExtrasPressed != null
        ? _DetailActionButton(
            label: l10n.detailSectionExtras,
            icon: Icons.video_library_outlined,
            onPressed: widget.onExtrasPressed!,
          )
        : null;
    final collectionsButton = widget.onCollectionsPressed != null
        ? _DetailActionButton(
            label: widget.collectionsLabel ?? l10n.detailSectionCollections,
            icon: Icons.collections_bookmark_outlined,
            onPressed: widget.onCollectionsPressed!,
          )
        : null;

    var allButtons = <Widget>[
      ?primaryAction,
      ?extrasButton,
      ?collectionsButton,
      for (final button in _orderedButtons(prefs)) ...[
        ?byButton[button],
        ?cancelByButton[button],
      ],
    ];
    // What each button is, in the same order, so its focus node and element
    // follow it when the buttons before it come and go.
    final allIds = <Object>[
      if (primaryAction != null) 'primary',
      if (extrasButton != null) 'extras',
      if (collectionsButton != null) 'collections',
      for (final button in _orderedButtons(prefs)) ...[
        if (byButton[button] != null) button,
        if (cancelByButton[button] != null) ('cancel', button),
      ],
    ];

    if (AppColorScheme.accentTitles) {
      var neonSlot = 0;
      allButtons = allButtons.map((widget) {
        if (widget is! _DetailActionButton) {
          return widget;
        }
        final accentColor = neonSlot.isEven
            ? AppColorScheme.accent
            : AppColorScheme.accentSecondary;
        neonSlot += 1;
        return _DetailActionButton(
          label: widget.label,
          icon: widget.icon,
          iconBuilder: widget.iconBuilder,
          isPrimary: widget.isPrimary,
          onPressed: widget.onPressed,
          onLongPress: widget.onLongPress,
          onFocused: widget.onFocused,
          onArrowUp: widget.onArrowUp,
          onArrowDown: widget.onArrowDown,
          onArrowLeft: widget.onArrowLeft,
          onArrowRight: widget.onArrowRight,
          isActive: widget.isActive,
          activeColor: widget.activeColor,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          neonAccentColor: accentColor,
          suppressAutoScrollToTop: widget.suppressAutoScrollToTop,
        );
      }).toList();
    }

    if (widget.nouveauStyle) {
      final orderedSecondary = <(Object, _DetailActionButton)>[
        for (final detailButton in _orderedButtons(prefs)) ...[
          if (byButton[detailButton] case final btn?)
            if (_actionForOverflow(context, btn) case final action?)
              (detailButton, action),
          if (cancelByButton[detailButton] case final btn?)
            if (_actionForOverflow(context, btn) case final action?)
              (('cancel', detailButton), action),
        ],
      ];
      final secondaryNodes = [
        for (final (id, _) in orderedSecondary) _actionFocusNode(id),
      ];

      // A null primary only means there is nothing to play, and the secondary
      // actions still stand on their own. NouveauActionButtons shrinks itself
      // when every slot is empty.
      final primaryButton = primaryAction is _DetailActionButton
          ? primaryAction
          : null;

      final primaryFocusNode =
          widget.tvPlayFocusNode ?? _primaryFocusNode(0);

      final runtime = item.runtime;
      final playbackPosition =
          item.playbackPosition ?? Duration.zero;

      double? playbackProgress;
      String? remainingLabel;

      if (runtime != null &&
          runtime.inMilliseconds > 0 &&
          playbackPosition.inMilliseconds > 0 &&
          playbackPosition < runtime) {
        playbackProgress =
            (playbackPosition.inMilliseconds /
                runtime.inMilliseconds)
                .clamp(0.0, 1.0);

        final remaining = runtime - playbackPosition;

        final remainingMinutes =
        (remaining.inSeconds / 60).ceil();

        if (remainingMinutes >= 60) {
          final hours = remainingMinutes ~/ 60;
          final minutes = remainingMinutes % 60;

          final formatted = minutes > 0
              ? '${hours}h ${minutes}m'
              : '${hours}h';

          remainingLabel = l10n.timeRemaining(formatted);
        } else if (remainingMinutes > 0) {
          remainingLabel =
              l10n.timeRemaining('${remainingMinutes}m');
        }
      }

      final nouveauPrimaryAction = primaryButton == null
          ? null
          : _toNouveauAction(
              primaryButton,
              focusNode: primaryFocusNode,
              progress: playbackProgress,
              trailingLabel: remainingLabel,
              onArrowUp:
                  NavigationLayout.focusNavbarNotifier.value != null ||
                      widget.upTarget != null
                  ? _focusUpTarget
                  : null,
              onArrowDown: widget.downTarget != null
                  ? _focusDownTarget
                  : null,
              onArrowLeft: _focusSidebar,
              onArrowRight: secondaryNodes.isNotEmpty
                  ? () => secondaryNodes.first.requestFocus()
                  : widget.onArrowRightAtEnd,
            );

      final secondaryActions = orderedSecondary.asMap().entries.map((entry) {
        final index = entry.key;
        final (_, button) = entry.value;

        return _toNouveauAction(
          button,
          focusNode: secondaryNodes[index],
          onArrowUp:
              NavigationLayout.focusNavbarNotifier.value != null ||
                  widget.upTarget != null
              ? _focusUpTarget
              : null,
          onArrowDown: widget.downTarget != null
              ? _focusDownTarget
              : null,
          // With no primary button there is nothing to the left of the first
          // secondary, so fall back to the sidebar the primary would have used.
          onArrowLeft: index == 0
              ? (primaryButton == null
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
        children: [
          rowContent,
          SeerrItemDownloadBars(
            state: downloads,
          ),
        ],
      );

      return Focus(
        canRequestFocus: false,
        skipTraversal: true,
        child: withDownloads,
      );
    }

    final compact =
        (widget.modernStyle && _isCompact(context)) ||
        !_useDesktopDetailLayout(context);
    final desktopScale = _desktopUiScale();
    // Marquee's phone row is centered with a fixed gap (MarqueeMetrics.stripGap).
    final buttonSpacing = widget.marqueeStyle && compact
        ? 8.0
        : compact
        ? 4.0
        : 8.0 * desktopScale;
    final buttonRunSpacing = compact ? 10.0 : 12.0 * desktopScale;
    final stacked = _stackedLayout(context);
    final rowFit = _rowFit(context, stacked, hasPrimary: primaryAction != null);
    final maxVisible = _calculateMaxVisibleButtons(context, rowFit);
    // Only a full line of circles spreads to end flush with Play. A shorter
    // one keeps the usual gap rather than drifting apart.
    double circleSpacing(int circles) =>
        stacked != null && circles >= stacked.circles
        ? stacked.spacing
        : buttonSpacing;

    List<Widget> primaryButtons;
    List<Widget> extraButtons;
    bool needsOverflow;

    final bool isTvSeries = item.type == 'Series';
    final bool isTvSeason = item.type == 'Season';
    final bool isModernMobile = widget.modernStyle && _isCompact(context);
    final storedLimit = prefs.get(UserPreferences.detailButtonsMaxVisible);
    final prefLimit = widget.capsAll && storedLimit == -1 ? 0 : storedLimit;
    final bool isTwoColumnLayout = DetailButtonCapacity.usesTwoColumnLayout(
      itemType: item.type,
      isModernMobile: isModernMobile,
      overflowAsMenu: widget.overflowAsMenu,
      buttonLimit: prefLimit,
      userArranged: prefs.get(detailButtonLayout.orderPreference).isNotEmpty,
    );

    // The buttons only fold into More once they stop fitting on one line.
    // Measuring the worst case, where whichever button is focused has grown
    // to its widest, means focus can never push the end of the row past the
    // column and behind the Next Up card. Hosts that do not report a width
    // fall back to the count for this device.
    final rowBudget = widget.rowMaxWidth;
    final playLabel = allButtons
        .whereType<_DetailActionButton>()
        .where((button) => button.isPrimary)
        .map((button) => button.label)
        .firstOrNull;
    final fitsOneLine = prefLimit == -1
        ? true
        : (widget.modernStyle && rowBudget != null
            ? DetailButtonCapacity.modernRowWorstWidth(
                    allButtons.length,
                    buttonSpacing,
                    _modernPlayFocusedWidth(playLabel),
                    scale: _modernButtonScale(context),
                  ) <=
                  rowBudget
            : allButtons.length <= maxVisible);

    if (isTwoColumnLayout && fitsOneLine) {
      primaryButtons = allButtons;
      extraButtons = const [];
      needsOverflow = false;
    } else if (isTwoColumnLayout) {
      final List<Widget> prim = [];
      final List<Widget> ext = [];
      for (final btn in allButtons) {
        if (btn is _DetailActionButton) {
          final isManagement = isTvSeries
              ? _isSeriesManagementButton(btn)
              : (isTvSeason
                    ? _isSeasonManagementButton(btn)
                    : _isManagementButton(btn));
          if (isManagement) {
            ext.add(btn);
          } else {
            prim.add(btn);
          }
        } else {
          prim.add(btn);
        }
      }
      primaryButtons = prim;
      extraButtons = ext;
      needsOverflow = extraButtons.isNotEmpty;
    } else {
      // On mobile the full-width primary sits on its own row, so it does not
      // occupy a slot in the secondary row: exclude it from the count and split.
      final split = DetailButtonCapacity.countSplit(
        totalButtons: allButtons.length,
        maxVisible: maxVisible,
        isModernMobile: isModernMobile,
        overflowAsMenu: widget.overflowAsMenu,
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
        primaryButtons = allButtons.take(visibleCount).toList();
        extraButtons = allButtons.skip(visibleCount).toList();
      } else {
        primaryButtons = allButtons;
        extraButtons = const [];
      }
    }

    final idOf = Map<Widget, Object>.identity();
    for (var i = 0; i < allButtons.length; i++) {
      idOf[allButtons[i]] = allIds[i];
    }
    // Add to My Recordings lives in the More menu only, so the visible row
    // stays as it is even when a recording has few buttons.
    final claimIndex = allIds.indexOf(DetailButton.addToMyRecordings);
    if (claimIndex >= 0) {
      final claim = allButtons[claimIndex];
      if (primaryButtons.contains(claim)) {
        primaryButtons = [
          for (final button in primaryButtons)
            if (!identical(button, claim)) button,
        ];
        extraButtons = [...extraButtons, claim];
        needsOverflow = true;
      }
    }
    _rowPrimaryIds = [for (final button in primaryButtons) idOf[button]!];
    _rowExtraIds = [for (final button in extraButtons) idOf[button]!];
    _overflowButtons = const [];
    // The page's own nodes stay with their slot, so an action that moves into
    // or out of one changes node. Focus follows the action, not the node.
    final focused = FocusManager.instance.primaryFocus;
    final focusedAction = _nodeByAction.entries
        .where((entry) => identical(entry.value, focused))
        .firstOrNull
        ?.key;
    final nodeByAction = <Object, FocusNode>{};
    Widget keyed(Widget button, Widget wired, FocusNode node) {
      nodeByAction[idOf[button]!] = node;
      return KeyedSubtree(key: ValueKey(idOf[button]), child: wired);
    }

    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final Widget rowContent;
    if (!needsOverflow) {
      final normalizedButtons = allButtons.asMap().entries.map((entry) {
        final index = entry.key;
        final button = entry.value;
        final existingUp = button is _DetailActionButton
            ? button.onArrowUp
            : null;
        final fNode = index == allButtons.length - 1
            ? (widget.actionRowRightFocusNode ?? _primaryNodePlain(index))
            : _primaryNodePlain(index);
        final wired = _wireButton(
          button,
          focusNode: fNode,
          onArrowUp:
              existingUp ??
              (NavigationLayout.focusNavbarNotifier.value != null ||
                      widget.upTarget != null
                  ? _focusUpTarget
                  : null),
          onArrowLeft: () {
            final step = isRtl ? 1 : -1;
            if (!_focusAdjacent(
              (i) => _primaryNodeAt(i, allButtons.length),
              index + step,
              step,
              allButtons.length,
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
              (i) => _primaryNodeAt(i, allButtons.length),
              index + step,
              step,
              allButtons.length,
            )) {
              (widget.onArrowRightAtEnd ?? () {})();
            }
          },
        );
        return keyed(button, wired, fNode);
      }).toList();
      final startsRow =
          widget.modernStyle &&
          !widget.centerRow &&
          !(widget.marqueeStyle && compact);
      final rowAlignment = startsRow
          ? AlignmentDirectional.centerStart
          : Alignment.center;
      // A classic tile grows a line when its label wraps, so the tiles line
      // up by their icons. Modern buttons share a height and stay centered.
      rowContent = prefLimit == -1
          ? _HorizontalActionRow(
              spacing: buttonSpacing,
              buttonWidth: compact ? 80.0 : 108.0 * desktopScale,
              alignment: rowAlignment,
              crossAxisAlignment: widget.modernStyle
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: normalizedButtons,
            )
          : Align(
              alignment: rowAlignment,
              child: Wrap(
                spacing: circleSpacing(allButtons.length - 1),
                runSpacing: buttonRunSpacing,
                crossAxisAlignment: widget.modernStyle
                    ? WrapCrossAlignment.center
                    : WrapCrossAlignment.start,
                alignment: startsRow
                    ? WrapAlignment.start
                    : WrapAlignment.center,
                children: normalizedButtons,
              ),
            );
    } else {
      final normalizedPrimaryButtons = primaryButtons.asMap().entries.map((
        entry,
      ) {
        final index = entry.key;
        final button = entry.value;
        final existingUp = button is _DetailActionButton
            ? button.onArrowUp
            : null;
        final fNode = _primaryNodePlain(index);
        final wired = _wireButton(
          button,
          focusNode: fNode,
          onFocused: () => widget.onFocusExtra?.call(false),
          onArrowUp:
              existingUp ??
              (NavigationLayout.focusNavbarNotifier.value != null ||
                      widget.upTarget != null
                  ? _focusUpTarget
                  : null),
          onArrowLeft: () {
            final step = isRtl ? 1 : -1;
            if (!_focusAdjacent(
              _primaryNodePlain,
              index + step,
              step,
              primaryButtons.length,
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
              primaryButtons.length,
            )) {
              (widget.actionRowRightFocusNode ?? _overflowMoreFocusNode)
                  .requestFocus();
            }
          },
          onArrowDown: _expanded
              ? () => _focusSecondRowButton(index, extraButtons.length)
              : (widget.downTarget != null ? _focusDownTarget : null),
        );
        return keyed(button, wired, fNode);
      }).toList();

      final normalizedExtraButtons = extraButtons.asMap().entries.map((entry) {
        final index = entry.key;
        final button = entry.value;
        final fNode = _extraFocusNode(index);
        final wired = _wireButton(
          button,
          focusNode: fNode,
          onFocused: () {
            _ensureOverflowButtonVisible(context);
            widget.onFocusExtra?.call(true);
          },
          onArrowUp: () {
            if (index == extraButtons.length - 1) {
              (widget.actionRowRightFocusNode ?? _overflowMoreFocusNode)
                  .requestFocus();
            } else {
              _focusFirstRowButton(index, primaryButtons.length);
            }
          },
          onArrowDown: widget.downTarget != null ? _focusDownTarget : null,
          onArrowLeft: () {
            final step = isRtl ? 1 : -1;
            if (!_focusAdjacent(
              _extraFocusNode,
              index + step,
              step,
              extraButtons.length,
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
              extraButtons.length,
            )) {
              (widget.onArrowRightAtEnd ?? () {})();
            }
          },
          suppressAutoScrollToTop: true,
        );
        return keyed(button, wired, fNode);
      }).toList();

      _overflowButtons = extraButtons;
      final moreButton = _DetailActionButton(
        label: widget.overflowAsMenu
            ? l10n.spotlightMoreActions
            : (_expanded ? l10n.less : l10n.more),
        icon: widget.overflowAsMenu
            ? Icons.more_horiz
            : (_expanded ? Icons.expand_less : Icons.expand_more),
        focusNode: widget.actionRowRightFocusNode ?? _overflowMoreFocusNode,
        onFocused: () => widget.onFocusExtra?.call(false),
        onArrowUp:
            NavigationLayout.focusNavbarNotifier.value != null ||
                widget.upTarget != null
            ? _focusUpTarget
            : null,
        onArrowDown: _expanded && extraButtons.isNotEmpty
            ? () {
                _extraFocusNode(extraButtons.length - 1).requestFocus();
              }
            : (widget.downTarget != null ? _focusDownTarget : null),
        onArrowLeft: () {
          // Scan back from the last primary slot, skipping any unmounted button
          // (e.g. hidden delete-download) so More can always return to the row.
          _focusAdjacent(
            _primaryNodePlain,
            isRtl ? 0 : primaryButtons.length - 1,
            isRtl ? 1 : -1,
            primaryButtons.length,
          );
        },
        onArrowRight: widget.onArrowRightAtEnd ?? () {},
        onPressed: widget.overflowAsMenu
            ? () => unawaited(_showOverflowMenu(context, extraButtons))
            : () => setState(() => _expanded = !_expanded),
      );

      if (widget.modernStyle) {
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
            alignment: widget.centerRow || (widget.marqueeStyle && compact)
                ? Alignment.center
                : AlignmentDirectional.centerStart,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: circleSpacing(
                    primaryButtons.length + (primaryAction == null ? 1 : 0),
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
                      spacing: circleSpacing(extraButtons.length),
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
        final wrapAlignment = widget.modernStyle
            ? WrapAlignment.start
            : WrapAlignment.center;
        rowContent = Align(
          alignment: widget.modernStyle
              ? AlignmentDirectional.centerStart
              : Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: widget.modernStyle
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              Wrap(
                spacing: buttonSpacing,
                runSpacing: buttonRunSpacing,
                crossAxisAlignment: WrapCrossAlignment.start,
                alignment: wrapAlignment,
                children: [...normalizedPrimaryButtons, moreButton],
              ),
              if (_expanded) ...[
                SizedBox(height: buttonRunSpacing),
                Wrap(
                  spacing: buttonSpacing,
                  runSpacing: buttonRunSpacing,
                  crossAxisAlignment: WrapCrossAlignment.start,
                  alignment: wrapAlignment,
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
    final downloads = widget.frosted || widget.omitDownloads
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

class _AdvancedPlaybackOption {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  _AdvancedPlaybackOption({
    required this.label,
    required this.icon,
    required this.onTap,
  });
}
