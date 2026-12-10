part of '../item_detail_screen.dart';

/// The detail page's actions without their buttons: playback, track and
/// server pickers, downloads, recordings and the rating and admin dialogs.
/// The button row draws from it and rebuilds when it notifies.
class DetailActionController extends _DetailActionCore
    with
        _DetailTrackAndServerActions,
        _DetailDialogs,
        _DetailPlaybackLauncher,
        _DetailDownloadActions {
  DetailActionController(super.host);

  /// Starts following downloads and asks for what the item's actions need.
  void start() {
    if (GetIt.instance.isRegistered<DownloadService>()) {
      _downloadService = GetIt.instance<DownloadService>();
      _downloadService!.addListener(_onDownloadChanged);
    }
    _checkOffline();
    _loadRecordingOwners();
    _maybeStartIntrosLookup();
    _maybeFindCopies();
    _maybeScheduleIndexPrefetch();
  }

  /// Follows the host's widget changing, [itemChanged] when it now shows
  /// another item.
  void widgetUpdated({required bool itemChanged}) {
    if (itemChanged) {
      _availableOffline = false;
      _itemDownloaded = false;
      _checkOffline();
      _loadRecordingOwners();
    }
    _maybeStartIntrosLookup();
    _maybeFindCopies();
    _maybeScheduleIndexPrefetch();
  }

  bool _attached = false;
  bool _autoPlayRequested = false;
  bool _autoPlayTriggered = false;
  String? _syncedItemId;
  String? _syncedSourceId;

  /// For a screen that owns this controller rather than a button row: starts
  /// it and follows its view model, so the item's lookups run again when it
  /// loads or changes and [autoPlay] plays it once it is there. Call
  /// [hostUpdated] when the screen's item, version or autoPlay changes.
  void attach({bool autoPlay = false}) {
    assert(!_attached);
    _attached = true;
    _autoPlayRequested = autoPlay;
    _syncedItemId = host.itemId;
    _syncedSourceId = host.selectedMediaSourceId;
    start();
    viewModel.addListener(_onAttachedViewModelChanged);
    maybeAutoPlay(requested: autoPlay);
  }

  /// What a button row does on its widget updating, for an attached
  /// controller: resets the picked tracks when the item or version changed,
  /// and asks again for whatever the item now needs.
  void hostUpdated({bool? autoPlay}) {
    final itemId = host.itemId;
    final sourceId = host.selectedMediaSourceId;
    final itemChanged = itemId != _syncedItemId;
    if (itemChanged || sourceId != _syncedSourceId) {
      _selectedAudioIndex = null;
      _selectedSubtitleIndex = null;
    }
    _syncedItemId = itemId;
    _syncedSourceId = sourceId;
    if (autoPlay != null) _autoPlayRequested = autoPlay;
    widgetUpdated(itemChanged: itemChanged);
    maybeAutoPlay(requested: _autoPlayRequested);
  }

  void _onAttachedViewModelChanged() {
    if (!_alive) return;
    // The item arriving for the first time is what a row's start is: look
    // everything up, but keep the tracks the view model picked.
    final itemId = host.itemId;
    final firstItem = _syncedItemId == null && itemId != null;
    if (firstItem) _syncedItemId = itemId;
    widgetUpdated(itemChanged: firstItem);
    maybeAutoPlay(requested: _autoPlayRequested);
  }

  /// Plays the item once it has loaded while [requested], replacing the
  /// route first so going back doesn't play it again. Asking again after
  /// [requested] was false plays it again.
  void maybeAutoPlay({required bool requested}) {
    if (!requested) {
      _autoPlayTriggered = false;
      return;
    }
    if (_autoPlayTriggered) return;

    final item = viewModel.item;
    if (item == null) return;

    _autoPlayTriggered = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_alive) return;
      final context = host.context;

      // Consume autoPlay from the current detail route so back navigation
      // doesn't re-trigger playback. The browsed season has to survive the
      // rewrite, or the screen reloads against the item's own season.
      context.replace(
        Destinations.item(
          item.id,
          serverId: item.serverId,
          seasonContext: viewModel.contextSeasonId,
        ),
      );

      final isPhoto = item.type == 'Photo';
      final ws = watchStateOf(item);
      _play(context, item, resume: !isPhoto && ws.hasProgress);
    });
  }

  @override
  void dispose() {
    if (_attached) viewModel.removeListener(_onAttachedViewModelChanged);
    _downloadService?.removeListener(_onDownloadChanged);
    _recordingOwners?.removeListener(_onOwnersChanged);
    _indexPrefetchTimer?.cancel();
    super.dispose();
  }
}

/// The state the action mixins share.
abstract class _DetailActionCore extends ChangeNotifier {
  _DetailActionCore(this.host);

  final DetailActionHost host;

  // A screen can drop a controller while its own host stays mounted (a new
  // view model, Marquee's next pick), so lookups still in flight may finish
  // after dispose. They only end in a notify, which is dropped then.
  bool _disposed = false;

  /// Whether work that comes back after an await should still go on.
  bool get _alive => !_disposed && host.mounted;

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  ItemDetailViewModel get viewModel => host.viewModel;

  int? get _selectedAudioIndex => viewModel.selectedAudioIndex;
  set _selectedAudioIndex(int? value) => viewModel.selectedAudioIndex = value;

  int? get _selectedSubtitleIndex => viewModel.selectedSubtitleIndex;
  set _selectedSubtitleIndex(int? value) =>
      viewModel.selectedSubtitleIndex = value;

  bool _playLaunchInFlight = false;

  /// Whether a play or shuffle is starting, so the controller must stay.
  bool get isLaunching => _playLaunchInFlight;
  Timer? _indexPrefetchTimer;
  String? _indexPrefetchKey;

  /// Any of the item's files is downloaded (any episode for a series or
  /// season). Gates the delete-download action.
  bool _availableOffline = false;

  /// The item itself is downloaded: what the download action shows.
  bool _itemDownloaded = false;
  DownloadService? _downloadService;

  void _onDownloadChanged() => _checkOffline();

  /// The download service notifies on every progress tick, so only rebuild
  /// when the resolved offline availability actually changes.
  Future<void> _checkOffline() async {
    final item = viewModel.item;
    if (item == null || !_isDownloadable(item.type)) return;
    final repo = GetIt.instance<OfflineRepository>();

    bool available;
    if (item.type == 'Season' || item.type == 'Series') {
      final episodes = item.type == 'Season'
          ? await repo.getSeasonEpisodes(item.id)
          : await repo.getSeriesEpisodes(item.id);
      available = episodes.any(
        (e) => e.downloadStatus == 2 && e.localFilePath != null,
      );
    } else {
      final row = await repo.getItem(item.id);
      available = row != null && row.downloadStatus == 2;
    }
    // What OfflineRepository.isAvailableOffline checks, which the row's
    // download button used before it shared this state.
    final bool itemDownloaded;
    if (item.type == 'Season' || item.type == 'Series') {
      final row = await repo.getItem(item.id);
      itemDownloaded = row != null && row.downloadStatus == 2;
    } else {
      itemDownloaded = available;
    }

    if (_alive &&
        (available != _availableOffline ||
            itemDownloaded != _itemDownloaded)) {
      _availableOffline = available;
      _itemDownloaded = itemDownloaded;
      notifyListeners();
    }
  }

  RecordingOwnersService? _recordingOwners;
  String? _ownersLookedUpFor;
  // The item whose owners lookup is in flight, and whether owners changed
  // meanwhile (its answer may then be dropped, so one more read follows).
  String? _ownersLookupPendingFor;
  bool _ownersChangedDuringLookup = false;

  /// Whether this recording can be added to the current user's own
  /// recordings: the plugin keeps owners, the owners are known, the user isn't
  /// one, and the item is a recording. A finished recording isn't typed
  /// Recording, so the plugin's word or known owners also count.
  bool _canClaimRecording(AggregatedItem item) {
    final owners = _recordingOwners;
    if (owners == null || !owners.supported) return false;
    if (!ownersCoverServer(item.serverId)) return false;
    if (owners.isMine(OwnedKind.item, item.id) != false) return false;
    return item.type == 'Recording' ||
        owners.isRecording(item.id) == true ||
        owners.ownersOf(OwnedKind.item, item.id).isNotEmpty;
  }

  /// Reads who owns the shown item, once per item. The service is looked up
  /// and listened to once, even before the plugin is known to keep owners, and
  /// that same reference is released in dispose.
  void _loadRecordingOwners() {
    final item = viewModel.item;
    if (item == null || item.isFolder || !ownersCoverServer(item.serverId)) {
      return;
    }
    if (_recordingOwners == null) {
      final getIt = GetIt.instance;
      if (!getIt.isRegistered<RecordingOwnersService>()) return;
      _recordingOwners = getIt<RecordingOwnersService>()
        ..addListener(_onOwnersChanged);
    }
    final owners = _recordingOwners!;
    if (!owners.supported) return;
    if (_ownersLookedUpFor == item.id) return;
    _ownersLookedUpFor = item.id;
    _ownersLookupPendingFor = item.id;
    _ownersChangedDuringLookup = false;
    unawaited(
      owners.lookup(itemIds: [item.id]).catchError((_) {}).then((_) {
        if (_ownersLookupPendingFor != item.id) return;
        _ownersLookupPendingFor = null;
        if (!_alive) return;
        if (_ownersChangedDuringLookup) {
          _ownersChangedDuringLookup = false;
          _rereadOwnersIfUnknown();
        }
        notifyListeners();
      }),
    );
  }

  // Reads the shown item's owners again when they aren't known, unless a read
  // for it is already in flight; that read then decides once it answers.
  void _rereadOwnersIfUnknown() {
    final owners = _recordingOwners;
    final item = viewModel.item;
    if (owners == null ||
        !owners.supported ||
        item == null ||
        GetIt.instance<UserRepository>().currentUser == null ||
        owners.isMine(OwnedKind.item, item.id) != null) {
      return;
    }
    if (_ownersLookupPendingFor == item.id) {
      _ownersChangedDuringLookup = true;
      return;
    }
    _ownersLookedUpFor = null;
    _loadRecordingOwners();
  }

  void _onOwnersChanged() {
    if (!_alive) return;
    // Owners dropped (a recording changed) or support arrived late: read them
    // again. A failed lookup doesn't notify, so this can't loop.
    _rereadOwnersIfUnknown();
    notifyListeners();
  }

  Future<void> _claimRecording(BuildContext context, AggregatedItem item) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      // The claim goes to the active server, which can change after the
      // button was offered.
      if (!ownersCoverServer(item.serverId)) throw StateError('Another server');
      await joinRecording(OwnedKind.item, item.id);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.addedToMyRecordings)),
      );
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.unableToCreateRecording)),
      );
    }
  }

  MediaServerClient _clientForItem(AggregatedItem item) {
    final clientFactory = GetIt.instance<MediaServerClientFactory>();
    final defaultClient = GetIt.instance<MediaServerClient>();
    if (item.serverId.isEmpty) {
      return defaultClient;
    }
    return clientFactory.getClientIfExists(item.serverId) ?? defaultClient;
  }

}

String _itemKey(AggregatedItem item) => '${item.serverId}/${item.id}';
