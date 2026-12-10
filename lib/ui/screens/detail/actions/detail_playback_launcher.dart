part of 'detail_action_controller.dart';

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

mixin _DetailPlaybackLauncher
    on _DetailActionCore, _DetailTrackAndServerActions {
  // Static so a page drawing these buttons twice still asks only once.
  static ({String key, Future<List<Map<String, dynamic>>> intros})?
  _earlyIntros;

  static const _indexPrefetchDelay = Duration(milliseconds: 1500);

  bool isInSyncPlayGroup() {
    try {
      return GetIt.instance<SyncPlayManager>().state.enabled;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _shouldForceTranscodeForDolbyVision(
    BuildContext context,
    List<AggregatedItem> queue, {
    String? mediaSourceId,
  }) async {
    return shouldForceTranscodeForDolbyVisionQueue(
      context,
      queue,
      mediaSourceId: mediaSourceId ?? host.selectedMediaSourceId,
    );
  }

  /// On Silo and Moonbase the host picks what a watch party watches, and
  /// anyone else can open a party by picking. A Jellyfin user who starts
  /// SyncPlay groups picks through SyncPlay instead.
  bool canPickForWatchParty() {
    try {
      final party = GetIt.instance<SiloWatchPartyManager>();
      final moonbase =
          party.isMoonbase || (party.moonbaseAvailable && !startsSyncPlay());
      if (party.activeSiloClient == null && !moonbase) return false;
      return party.room?.isHost ?? true;
    } catch (_) {
      return false;
    }
  }

  Future<void> pickForWatchParty(
    BuildContext context,
    AggregatedItem item,
  ) async {
    final party = GetIt.instance<SiloWatchPartyManager>();
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final suggested = party.room?.isVoting == true && item.type == 'Movie';
    // A room plays files, so a series or season stands for its next episode.
    final episode = await _watchPartyEpisodeFor(item);
    if (!host.mounted) return;
    if (episode == null) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.noEpisodesLoaded)));
      return;
    }
    final picked = await party.pick(episode);
    if (!host.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          !picked
              ? party.error ?? ''
              : suggested
              ? l10n.watchPartySuggested
              : l10n.watchPartyStaged,
        ),
      ),
    );
    if (picked) {
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => const SiloWatchPartyScreen()),
        ),
      );
    }
  }

  /// Next Up for a series, else its first unwatched episode (specials left
  /// out); a season's first unwatched episode. Other items are themselves.
  Future<AggregatedItem?> _watchPartyEpisodeFor(AggregatedItem item) async {
    Future<List<AggregatedItem>?> load(
      String seriesId, {
      String? seasonId,
    }) async {
      try {
        final data = await _clientForItem(
          item,
        ).itemsApi.getEpisodes(seriesId, seasonId: seasonId);
        return _mapRawItemsForServer(data['Items'], item.serverId);
      } catch (_) {
        return null;
      }
    }

    final List<AggregatedItem>? episodes;
    switch (item.type) {
      case 'Series':
        if (viewModel.nextUp != null) return viewModel.nextUp;
        // Episodes with no season number aren't specials.
        episodes = (await load(
          item.id,
        ))?.where((e) => e.parentIndexNumber != 0).toList();
      case 'Season':
        // The page's own list may not have loaded yet.
        final seriesId = item.seriesId;
        episodes = viewModel.episodes.isNotEmpty || seriesId == null
            ? viewModel.episodes
            : await load(seriesId, seasonId: item.id);
      default:
        return item;
    }
    if (episodes == null) return null;
    final playable = episodes.where(isEligibleNextEpisodeCandidate);
    return playable.where((e) => !e.isPlayed).firstOrNull ??
        playable.firstOrNull;
  }

  void watchWithGroup(BuildContext context, AggregatedItem item) {
    play(context, item);
    final syncPlay = GetIt.instance<SyncPlayManager>();
    final l10n = AppLocalizations.of(context);
    final groupName =
        syncPlay.state.groupName ?? l10n.syncPlayGroupFallbackName;
    if (host.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.syncPlaySyncingPlaybackToGroup(groupName))),
      );
    }
  }

  void showAdvancedPlaybackMenu(
    BuildContext context,
    AggregatedItem item, {
    bool forceStartOver = false,
  }) async {
    // A long press can land after the page it came from has closed.
    if (!context.mounted) return;
    // Transcode overrides and the external player handoff shouldn't be a
    // long press away in Kids Mode. Gated here to cover every entry point.
    if (GetIt.instance<UserPreferences>().get(
      UserPreferences.kidsModeEnabled,
    )) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final resume =
        !forceStartOver && (item.playbackPosition?.inMilliseconds ?? 0) > 0;

    final canChangeArtwork =
        GetIt.instance<UserRepository>().currentUser?.isAdministrator ?? false;

    final options = [
      if (canChangeArtwork)
        _AdvancedPlaybackOption(
          label: l10n.changeArtwork,
          icon: Icons.image_outlined,
          onTap: () async {
            final changed = await ChangeArtworkDialog.show(context, item: item);
            if (changed == true) {
              viewModel.load();
            }
          },
        ),
      if (PlatformDetection.isAndroid &&
          GetIt.instance<UserPreferences>()
              .get(UserPreferences.externalPlayerComponentName)
              .trim()
              .isNotEmpty)
        _AdvancedPlaybackOption(
          label: 'Open in External Player',
          icon: Icons.open_in_new,
          onTap: () {
            play(context, item, resume: resume, openInExternalPlayer: true);
          },
        ),
      if (canPlayFromServer(item))
        _AdvancedPlaybackOption(
          label: l10n.playFromServer,
          icon: Icons.cloud_outlined,
          onTap: () {
            GetIt.instance<PlaybackManager>().streamFromServerOnce(item.id);
            play(context, item, resume: resume);
          },
        ),
      _AdvancedPlaybackOption(
        label: 'Transcode Stream: High Quality (1080p)',
        icon: Icons.high_quality,
        onTap: () {
          play(
            context,
            item,
            resume: resume,
            forceMaxBitrateMbps: 4,
            forceTranscode: true,
          );
        },
      ),
      _AdvancedPlaybackOption(
        label: 'Transcode Stream: Medium Quality (720p)',
        icon: Icons.video_settings,
        onTap: () {
          play(
            context,
            item,
            resume: resume,
            forceMaxBitrateMbps: 2,
            forceTranscode: true,
          );
        },
      ),
      _AdvancedPlaybackOption(
        label: 'Transcode Stream: Low Quality (480p)',
        icon: Icons.sd,
        onTap: () {
          play(
            context,
            item,
            resume: resume,
            forceMaxBitrateMbps: 1,
            forceTranscode: true,
          );
        },
      ),
    ];

    var picked = false;
    await showFocusRestoringDialog<void>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Advanced Playback'),
        // Lines the row icons up under the title.
        contentPadding: const EdgeInsets.fromLTRB(4, 12, 4, 16),
        children: options.asMap().entries.map((entry) {
          final i = entry.key;
          final option = entry.value;
          return MenuActionRow(
            icon: option.icon,
            label: option.label,
            autofocus: i == 0,
            onPressed: () {
              if (picked) return;
              picked = true;
              Navigator.of(dialogContext).pop();
              option.onTap();
            },
          );
        }).toList(),
      ),
    );
  }

  Future<void> play(
    BuildContext context,
    AggregatedItem item, {
    bool resume = false,
    int? forceMaxBitrateMbps,
    bool forceTranscode = false,
    bool openInExternalPlayer = false,
  }) async {
    if (_playLaunchInFlight) return;
    _playLaunchInFlight = true;
    try {
      final manager = GetIt.instance<PlaybackManager>();
      manager.setBitrateOverride(forceMaxBitrateMbps);
      if (openInExternalPlayer) {
        manager.forceExternalPlayerOnce();
      }
      await _playInternal(
        context,
        item,
        resume: resume,
        forceTranscode: forceTranscode,
        useExternalPlayer:
            openInExternalPlayer ||
            (PlatformDetection.isTV &&
                ExternalPlayerPolicy.coversQueue([item])),
      );
    } finally {
      _playLaunchInFlight = false;
    }
  }

  Future<void> playItem(
      BuildContext context,
      AggregatedItem item, {
        bool resume = false,
      }) {
    return play(
      context,
      item,
      resume: resume,
    );
  }

  void shuffleItem(BuildContext context, AggregatedItem item) =>
      shuffle(context, item);

  void shuffle(BuildContext context, AggregatedItem item) async {
    if (_playLaunchInFlight) return;
    _playLaunchInFlight = true;
    try {
      await _shuffleInternal(context, item);
    } finally {
      _playLaunchInFlight = false;
    }
  }

  bool supportsShuffle(AggregatedItem item) {
    switch (item.type) {
      case 'Series':
        // The seasons can land after the buttons show, so the item's own
        // season count stands in until then.
        return viewModel.nextUp != null ||
            (viewModel.seasonsLoaded
                ? viewModel.seasons.isNotEmpty
                : (item.childCount ?? 0) > 0);
      case 'Season':
        return viewModel.episodes.length > 1;
      case 'BoxSet':
        return viewModel.collectionItems.length > 1 ||
            (item.rawData['ChildCount'] as num? ?? 0) > 1;
      case 'Folder':
      case 'CollectionFolder':
      case 'UserView':
        final childCount = item.rawData['ChildCount'];
        if (childCount is num) {
          return childCount > 1;
        }
        return true;
      case 'MusicArtist':
      case 'AlbumArtist':
        if (viewModel.tracks.isNotEmpty) return viewModel.tracks.length > 1;
        if (viewModel.albums.isNotEmpty) return true;
        final childCount =
            item.rawData['ChildCount'] ?? item.rawData['SongCount'];
        if (childCount is num) return childCount > 1;
        return true;
      case 'MusicAlbum':
      case 'Playlist':
        if (item.type == 'Playlist' && host.playlistTracksOverride != null) {
          return host.playlistTracksOverride!.length > 1;
        }
        final playlistTracks =
            host.playlistTracksOverride ?? viewModel.tracks;
        if (playlistTracks.isNotEmpty) return playlistTracks.length > 1;
        final childCount =
            item.rawData['ChildCount'] ??
            item.rawData['SongCount'] ??
            item.rawData['RecursiveItemCount'];
        if (childCount is num) return childCount > 1;
        return true;
      default:
        return false;
    }
  }

  Future<AggregatedItem> _ensureHydrated(AggregatedItem target) async {
    if (target.mediaSources.isNotEmpty) {
      return target;
    }
    try {
      final client = _clientForItem(target);
      final fullData = await client.itemsApi.getItem(target.id);
      return AggregatedItem(
        id: target.id,
        serverId: target.serverId,
        rawData: Map<String, dynamic>.from(fullData),
      );
    } catch (_) {
      return target;
    }
  }

  /// Whether [item] could get prerolls. The server decides which libraries
  /// actually get them, so this only rules out what can't ever carry one.
  bool _mayHavePrerolls(AggregatedItem item) {
    if ((item.rawData['MediaType'] as String?) != 'Video' ||
        item.type == 'TvChannel' ||
        (item.rawData['Status'] as String?) == 'InProgress') {
      return false;
    }
    final prefs = GetIt.instance<UserPreferences>();
    if (!prefs.get(UserPreferences.cinemaModeEnabled)) return false;
    return item.type != 'Episode' ||
        prefs.get(UserPreferences.cinemaModeEpisodesEnabled);
  }

  /// Asks for the page item's prerolls as soon as it loads, so a Play press
  /// finds the answer waiting. The next play of that item takes it.
  void _maybeStartIntrosLookup() {
    final item = viewModel.item;
    if (item == null ||
        _earlyIntros?.key == _itemKey(item) ||
        !_mayHavePrerolls(item)) {
      return;
    }
    final intros = _clientForItem(item).itemsApi.getIntros(item.id);
    // A failure still reaches the play that awaits it, which then starts
    // without prerolls.
    intros.ignore();
    _earlyIntros = (key: _itemKey(item), intros: intros);
  }

  Future<List<AggregatedItem>> _prerollsForStart(
    AggregatedItem item,
    Duration startPosition, {
    required bool useExternalPlayer,
  }) async {
    if (useExternalPlayer ||
        startPosition > Duration.zero ||
        !_mayHavePrerolls(item)) {
      return const [];
    }

    try {
      final early = _earlyIntros;
      final Future<List<Map<String, dynamic>>> lookup;
      if (early != null && early.key == _itemKey(item)) {
        _earlyIntros = null;
        lookup = early.intros;
      } else {
        lookup = _clientForItem(item).itemsApi.getIntros(item.id);
      }
      final intros = await lookup;
      if (intros.isEmpty) {
        return const [];
      }

      final prerolls = <AggregatedItem>[];
      for (final raw in intros) {
        final id = raw['Id']?.toString();
        if (id == null || id.isEmpty) {
          continue;
        }
        final prerollRaw = Map<String, dynamic>.from(raw)
          ..['__moonfinIsPreroll'] = true;
        prerolls.add(
          AggregatedItem(id: id, serverId: item.serverId, rawData: prerollRaw),
        );
      }
      return prerolls;
    } catch (_) {
      return const [];
    }
  }

  /// The other files of a movie or episode split across several, like DVD1
  /// and DVD2, so they play on after it.
  Future<List<AggregatedItem>> _additionalPartsFor(
    AggregatedItem item,
    String? mediaSourceId,
  ) async {
    if (item.partCount < 2) return const [];
    // A picked alternate version has its own parts under its own id.
    final partsId = (mediaSourceId?.isNotEmpty ?? false)
        ? mediaSourceId!
        : item.id;
    try {
      final client = _clientForItem(item);
      final parts = await client.itemsApi.getAdditionalParts(partsId);
      return _mapRawItemsForServer(parts, item.serverId);
    } catch (_) {
      return const [];
    }
  }

  /// Starts [queue] with any [prerolls] playing ahead of [target] and its
  /// additional parts after it.
  ///
  /// The prerolls go in front of the target rather than in front of the queue,
  /// which can open on an earlier episode, so [startIndex] ends up pointing at
  /// the first preroll. The stream picks belong to the target, so when a
  /// preroll plays first they're held back instead of landing on the preroll.
  Future<void> _playQueueWithPrerolls(
    PlaybackManager manager, {
    PlaybackLaunchSession? launchSession,
    required List<AggregatedItem> queue,
    required List<AggregatedItem> prerolls,
    required AggregatedItem target,
    required Duration startPosition,
    required bool directAllowed,
    int startIndex = 0,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
    String? mediaSourceId,
    bool audioSelectionExplicit = false,
    bool subtitleSelectionExplicit = false,
  }) async {
    final parts = await _additionalPartsFor(target, mediaSourceId);
    final withParts = queueWithAdditionalParts(
      queue,
      startIndex: startIndex,
      target: target,
      parts: parts,
    );
    if (!identical(withParts, queue)) {
      (startIndex, startPosition) = startInParts(
        startIndex: startIndex,
        startPosition: startPosition,
        firstFile: detailRuntimeForItem(
          target,
          selectedMediaSourceForItem(target, mediaSourceId),
        ),
        parts: parts,
      );
    }
    queue = withParts;
    final applyNow = prerolls.isEmpty;
    Future<void> playItems() => manager.playItems(
      applyNow
          ? queue
          : <AggregatedItem>[
              ...queue.take(startIndex),
              ...prerolls,
              ...queue.skip(startIndex),
            ],
      startIndex: startIndex,
      startPosition: startPosition,
      audioStreamIndex: applyNow ? audioStreamIndex : null,
      subtitleStreamIndex: applyNow ? subtitleStreamIndex : null,
      audioSelectionExplicit: applyNow && audioSelectionExplicit,
      subtitleSelectionExplicit: applyNow && subtitleSelectionExplicit,
      mediaSourceId: applyNow ? mediaSourceId : null,
      pinMediaSource: isPickedVersion(viewModel, mediaSourceId),
      enableDirectPlay: directAllowed,
      enableDirectStream: directAllowed,
    );
    final playItemsFuture = launchSession == null
        ? playItems()
        : launchSession.runIfActive(playItems);
    // playItems wipes any pending overrides as its first act, so the held back
    // picks have to land after the call and before the await.
    if (!applyNow &&
        (audioStreamIndex != null ||
            subtitleStreamIndex != null ||
            (mediaSourceId?.isNotEmpty ?? false))) {
      manager.setPendingItemOverrides(
        itemId: target.id,
        audioStreamIndex: audioStreamIndex,
        subtitleStreamIndex: subtitleStreamIndex,
        mediaSourceId: mediaSourceId,
        pinMediaSource: isPickedVersion(viewModel, mediaSourceId),
        audioSelectionExplicit: audioSelectionExplicit,
        subtitleSelectionExplicit: subtitleSelectionExplicit,
      );
    }
    await playItemsFuture;
  }

  Future<List<AggregatedItem>> _shuffleQueueForItem(AggregatedItem item) async {
    const shuffleQueueFields = 'Overview,RunTimeTicks,UserData';
    switch (item.type) {
      case 'Series':
        if (viewModel.episodes.length > 1) {
          return viewModel.episodes;
        }
        return _loadSeriesEpisodesForShuffle(item, fields: shuffleQueueFields);
      case 'Season':
        return viewModel.episodes;
      case 'BoxSet':
        if (viewModel.collectionItems.length > 1) {
          return viewModel.collectionItems;
        }
        return _loadFolderPlayableItemsForShuffle(
          item,
          fields: shuffleQueueFields,
        );
      case 'Folder':
      case 'CollectionFolder':
      case 'UserView':
        return _loadFolderPlayableItemsForShuffle(
          item,
          fields: shuffleQueueFields,
        );
      case 'MusicArtist':
      case 'AlbumArtist':
        if (viewModel.tracks.isNotEmpty) {
          return viewModel.tracks;
        }
        final client = _clientForItem(item);
        final data = await client.itemsApi.getItems(
          artistIds: [item.id],
          includeItemTypes: const ['Audio'],
          sortBy: 'Album,ParentIndexNumber,IndexNumber,SortName',
          recursive: true,
          fields: 'PrimaryImageAspectRatio,BasicSyncInfo',
        );
        return _mapRawItemsForServer(data['Items'], item.serverId);
      case 'MusicAlbum':
        if (viewModel.tracks.isNotEmpty) {
          return viewModel.tracks;
        }
        final client = _clientForItem(item);
        final data = await client.itemsApi.getItems(
          parentId: item.id,
          includeItemTypes: const ['Audio'],
          sortBy: 'ParentIndexNumber,IndexNumber,SortName',
          fields: 'PrimaryImageAspectRatio,BasicSyncInfo',
        );
        return _mapRawItemsForServer(data['Items'], item.serverId);
      case 'Playlist':
        if (host.playlistTracksOverride != null) {
          return host.playlistTracksOverride!;
        }
        if (viewModel.tracks.isNotEmpty) {
          return viewModel.tracks;
        }
        final client = _clientForItem(item);
        final data = await client.itemsApi.getPlaylistItems(item.id);
        return _mapRawItemsForServer(data['Items'], item.serverId);
      default:
        return const [];
    }
  }

  Future<List<AggregatedItem>> _loadSeriesEpisodesForShuffle(
    AggregatedItem item, {
    required String fields,
  }) async {
    final client = _clientForItem(item);
    try {
      final data = await client.itemsApi.getEpisodes(item.id, fields: fields);
      return _mapRawItemsForServer(data['Items'], item.serverId);
    } catch (_) {
      return const [];
    }
  }

  Future<List<AggregatedItem>> _loadFolderPlayableItemsForShuffle(
    AggregatedItem item, {
    required String fields,
  }) async {
    final client = _clientForItem(item);
    try {
      final isBoxSet = item.type == 'BoxSet';
      final data = await client.itemsApi.getItems(
        parentId: item.id,
        recursive: true,
        includeItemTypes: const ['Episode', 'Movie', 'Video', 'Audio'],
        sortBy: isBoxSet ? 'PremiereDate,ProductionYear,SortName' : 'SortName',
        sortOrder: isBoxSet ? 'Ascending' : null,
        fields: fields,
      );
      return _mapRawItemsForServer(data['Items'], item.serverId);
    } catch (_) {
      return const [];
    }
  }

  List<AggregatedItem> _mapRawItemsForServer(
    dynamic rawItems,
    String serverId,
  ) {
    final items =
        (rawItems as List?)
            ?.whereType<Map>()
            .map((raw) => raw.cast<String, dynamic>())
            .toList() ??
        const <Map<String, dynamic>>[];
    return items
        .where((raw) {
          final id = raw['Id']?.toString();
          return id != null && id.isNotEmpty;
        })
        .map(
          (raw) => AggregatedItem(
            id: raw['Id']?.toString() ?? '',
            serverId: serverId,
            rawData: raw,
          ),
        )
        .toList();
  }

  /// The playable season list that actually holds [target], as the season pages
  /// display it.
  ///
  /// A special is filed under Specials but shown inside a regular season once
  /// the library inlines it, and nothing on the item says which season claimed
  /// it. So for a special, ask about the seasons of its neighbours in aired
  /// order — the one that lists it is the one to queue. Regular episodes take
  /// the first candidate, their own season, on the first request.
  Future<List<AggregatedItem>> _seasonQueueContaining(
    MediaServerClient client, {
    required String seriesId,
    required String serverId,
    required AggregatedItem target,
    required List<AggregatedItem> airedEpisodes,
    required String fields,
  }) async {
    final candidates = <String>[];
    void addCandidate(String? seasonId) {
      if (seasonId == null || seasonId.isEmpty) return;
      if (candidates.contains(seasonId)) return;
      candidates.add(seasonId);
    }

    if (isSpecialEpisode(target)) {
      final at = airedEpisodes.indexWhere((e) => e.id == target.id);
      if (at >= 0) {
        // Airs-before is the common case, so the season that follows leads.
        for (var i = at + 1; i < airedEpisodes.length; i++) {
          if (isSpecialEpisode(airedEpisodes[i])) continue;
          addCandidate(airedEpisodes[i].seasonId);
          break;
        }
        for (var i = at - 1; i >= 0; i--) {
          if (isSpecialEpisode(airedEpisodes[i])) continue;
          addCandidate(airedEpisodes[i].seasonId);
          break;
        }
      }
    }
    addCandidate(target.seasonId);

    for (final seasonId in candidates) {
      try {
        final seasonData = await client.itemsApi.getEpisodes(
          seriesId,
          seasonId: seasonId,
          fields: fields,
        );
        final seasonEpisodes = _mapRawItemsForServer(
          seasonData['Items'],
          serverId,
        );
        if (!seasonEpisodes.any((e) => e.id == target.id)) continue;
        final playable = seasonEpisodes
            .where(isEligibleNextEpisodeCandidate)
            .toList();
        if (playable.isNotEmpty) return playable;
      } catch (_) {}
    }
    return const <AggregatedItem>[];
  }

  Future<List<AggregatedItem>> _truncateQueueIfImmediateNextUnplayable(
    List<AggregatedItem> queue, {
    required int startIndex,
  }) async {
    if (startIndex < 0 || startIndex >= queue.length - 1) {
      return queue;
    }

    // Queues arrive without MediaSources and a missing key reads as playable,
    // so hydrate the next item first or a broken episode passes the check and
    // fails once the current one ends.
    final nextIndex = startIndex + 1;
    final immediateNext = await _ensureHydrated(queue[nextIndex]);
    queue[nextIndex] = immediateNext;
    if (isEligibleNextEpisodeCandidate(immediateNext)) {
      return queue;
    }

    return queue.sublist(0, nextIndex);
  }

  /// Hydrates the episode about to play while the one after it is checked,
  /// since neither waits on the other. The page's own item already carries
  /// MediaSources, so it's reused instead of fetched again.
  Future<(AggregatedItem, List<AggregatedItem>)> _hydrateEpisodeQueue(
    List<AggregatedItem> queue,
    int index, {
    AggregatedItem? pageItem,
  }) async {
    final queued = queue[index];
    final hydrated =
        pageItem != null &&
            queued.id == pageItem.id &&
            pageItem.mediaSources.isNotEmpty
        ? Future.value(pageItem)
        : _ensureHydrated(queued);
    final truncated = _truncateQueueIfImmediateNextUnplayable(
      queue,
      startIndex: index,
    );
    final selected = await hydrated;
    queue[index] = selected;
    final result = await truncated;
    // A shortened queue is a copy that may predate the swap above.
    result[index] = selected;
    return (selected, result);
  }

  /// Starts what only needs the page's own item before the player screen is
  /// pushed, so it overlaps building that screen: the preroll lookup, and
  /// Media3's download of the file's startup bytes. Items without their own
  /// media, like a series or a playlist, play something else and are skipped.
  Future<List<AggregatedItem>>? _startEarlyPlaybackWork(
    AggregatedItem item, {
    required Duration startPosition,
    required bool useExternalPlayer,
    required bool forceTranscode,
  }) {
    if (item.rawData['MediaType'] != 'Video' || item.mediaSources.isEmpty) {
      return null;
    }
    if (!useExternalPlayer && !forceTranscode) _prefetchStartupBytes(item);
    return _prerollsForStart(
      item,
      startPosition,
      useExternalPlayer: useExternalPlayer,
    );
  }

  /// Once the page has been open a moment, fetches just its file's header and
  /// index, a few megabytes at most, so a later Play finds them on disk. A page
  /// left right away fetches nothing.
  void _maybeScheduleIndexPrefetch() {
    final item = viewModel.item;
    if (item == null ||
        _indexPrefetchKey == _itemKey(item) ||
        item.rawData['MediaType'] != 'Video' ||
        item.mediaSources.isEmpty ||
        (PlatformDetection.isTV && ExternalPlayerPolicy.coversQueue([item]))) {
      return;
    }
    _indexPrefetchKey = _itemKey(item);
    _indexPrefetchTimer?.cancel();
    _indexPrefetchTimer = Timer(_indexPrefetchDelay, () {
      if (!host.mounted ||
          ModalRoute.of(host.context)?.isCurrent == false) {
        return;
      }
      _prefetchStartupBytes(item, indexOnly: true);
    });
  }

  void _prefetchStartupBytes(AggregatedItem item, {bool indexOnly = false}) {
    if (!PlatformDetection.isAndroid) return;
    final prefs = GetIt.instance<UserPreferences>();
    if (prefs.get(UserPreferences.playbackEnginePreference) !=
        PlaybackEnginePreference.media3) {
      return;
    }
    final source = selectedMediaSourceForItem(
      item,
      host.selectedMediaSourceId,
    );
    final sourceId = source?['Id']?.toString();
    if (source == null ||
        sourceId == null ||
        source['Protocol'] != 'File' ||
        source['IsRemote'] == true) {
      return;
    }
    final client = _clientForItem(item);
    final token = client.accessToken;
    final type = client.serverType;
    if (token == null ||
        (type != ServerType.jellyfin && type != ServerType.emby)) {
      return;
    }
    final url = client.playbackApi.getStreamUrl(
      item.id,
      mediaSourceId: sourceId,
    );
    final separator = url.contains('?') ? '&' : '?';
    Media3PlayerBackend.prefetchStartup(
      url:
          '$url$separator${type.tokenQueryParam}='
          '${Uri.encodeQueryComponent(token)}',
      bitrate: (source['Bitrate'] as num?)?.toInt(),
      indexOnly: indexOnly,
    );
  }

  Future<bool> _pushPlayerRouteWhileStartingPlayback(
    BuildContext context, {
    required String destination,
    required PlaybackStarter startPlayback,
    bool reloadOnReturn = true,
  }) async {
    if (!context.mounted) return false;
    final manager = GetIt.instance<PlaybackManager>();
    final started = await launchPlayerWhilePreparing(
      context,
      manager: manager,
      destination: destination,
      startPlayback: startPlayback,
    );
    if (!started || !context.mounted) return false;

    _syncAudioSelectionFromActivePlayback();
    _syncSubtitleSelectionFromActivePlayback();

    final lastPlayed = manager.lastPlayedItem;
    if (lastPlayed is AggregatedItem) {
      final lastPlayedType = lastPlayed.type?.toLowerCase();
      final currentType = viewModel.item?.type?.toLowerCase();

      if (currentType == 'episode' &&
          lastPlayedType == 'episode' &&
          lastPlayed.id != host.itemId) {
        if (context.mounted) {
          // An inlined special owns the Specials season while being listed in
          // the one on screen, so membership of the loaded list — not the
          // season id — decides whether playback left the season.
          final browsedSeasonId = viewModel.effectiveSeasonId;
          final stayedInSeason =
              viewModel.episodes.any((e) => e.id == lastPlayed.id) ||
              lastPlayed.seasonId == browsedSeasonId;
          // A special's own season is Specials, which is never the season the
          // viewer was moved into — rebuilding the stack under it would land
          // them exactly where this whole change keeps them out of.
          if (!stayedInSeason &&
              !isSpecialEpisode(lastPlayed) &&
              lastPlayed.seasonId != null &&
              lastPlayed.seasonId!.isNotEmpty) {
            final router = GoRouter.of(context);
            router.pushReplacement(
              Destinations.item(
                lastPlayed.seasonId!,
                serverId: lastPlayed.serverId,
              ),
            );
            WidgetsBinding.instance.addPostFrameCallback((_) {
              router.push(
                Destinations.item(lastPlayed.id, serverId: lastPlayed.serverId),
              );
            });
          } else {
            context.pushReplacement(
              Destinations.item(
                lastPlayed.id,
                serverId: lastPlayed.serverId,
                seasonContext: seasonContextParam(
                  contextSeasonId: browsedSeasonId,
                  episodeSeasonId: lastPlayed.seasonId,
                ),
              ),
            );
          }
        }
        return true;
      } else if (currentType == 'season' &&
          lastPlayedType == 'episode' &&
          lastPlayed.seasonId != null &&
          lastPlayed.seasonId!.isNotEmpty &&
          lastPlayed.seasonId != host.itemId &&
          // A special inlined into this season is displayed here, so finishing
          // on one must not bounce the viewer over to the Specials season.
          !viewModel.episodes.any((e) => e.id == lastPlayed.id)) {
        if (context.mounted) {
          context.pushReplacement(
            Destinations.item(
              lastPlayed.seasonId!,
              serverId: lastPlayed.serverId,
            ),
          );
        }
        return true;
      }
    }

    if (reloadOnReturn) {
      viewModel.load();
    }
    return true;
  }

  /// Puts [queue] in playlist order. Items the playlist doesn't list go last,
  /// in the order they arrived.
  static void _sortQueueByFlattenedIds(
    List<AggregatedItem> queue,
    List<String>? flattenedIds,
  ) {
    if (flattenedIds == null || flattenedIds.isEmpty || queue.length < 2) return;
    final idOrder = {
      for (var i = 0; i < flattenedIds.length; i++) flattenedIds[i]: i,
    };
    final originalIndices = {
      for (var i = 0; i < queue.length; i++) queue[i].id: i,
    };
    queue.sort((a, b) {
      final aRank = idOrder[a.id];
      final bRank = idOrder[b.id];
      if (aRank != null && bRank != null) {
        return aRank.compareTo(bRank);
      }
      if (aRank != null) return -1;
      if (bRank != null) return 1;
      final aOrig = originalIndices[a.id] ?? 0;
      final bOrig = originalIndices[b.id] ?? 0;
      return aOrig.compareTo(bOrig);
    });
  }

  /// Resolves where a mixed video queue should start playing. Resumes an item
  /// left partway through, otherwise the first unwatched one, and the top when
  /// everything is watched or nothing has been started. With [resumeRewatch], a
  /// watched queue with an item being rewatched resumes that item.
  static (int, Duration) _resolveQueueResumeStart(
    List<AggregatedItem> items, {
    bool resumeRewatch = false,
  }) {
    final allWatched = items.every((e) => e.isPlayed);
    final allUnwatched = items.every(
      (e) =>
          !e.isPlayed &&
          (e.playbackPosition == null || e.playbackPosition == Duration.zero),
    );
    final rewatch = allWatched && resumeRewatch ? latestRewatch(items) : null;
    if (rewatch != null) {
      return (items.indexOf(rewatch), rewatch.playbackPosition!);
    }
    if (allWatched || allUnwatched) return (0, Duration.zero);

    final resumeIndex = items.indexWhere(
      (e) =>
          !e.isPlayed &&
          e.playbackPosition != null &&
          e.playbackPosition! > Duration.zero,
    );
    if (resumeIndex >= 0) {
      return (
        resumeIndex,
        items[resumeIndex].playbackPosition ?? Duration.zero,
      );
    }

    final nextUnwatchedIndex = items.indexWhere((e) => !e.isPlayed);
    return (nextUnwatchedIndex >= 0 ? nextUnwatchedIndex : 0, Duration.zero);
  }

  Future<void> _playInternal(
    BuildContext context,
    AggregatedItem item, {
    bool resume = false,
    bool forceTranscode = false,
    bool useExternalPlayer = false,
  }) async {
    final manager = GetIt.instance<PlaybackManager>();
    final mediaStreams = mediaStreamsForCurrentSelection(item);
    final audioStreams = mediaStreams
        .where((s) => s['Type'] == 'Audio')
        .toList();
    final subtitleStreams = mediaStreams
        .where((s) => s['Type'] == 'Subtitle')
        .toList();
    final audioStreamIndex = effectiveAudioStreamIndex(audioStreams);
    final subtitleStreamIndex = _effectiveSubtitleStreamIndex(
      subtitleStreams,
      audioStreams,
      item: item,
    );

    if (item.type == 'Photo') {
      await context.push(Destinations.photo(item.id));
      return;
    }

    if (Destinations.isLiveTvChannelType(item.type)) {
      final timerId = (item.rawData['CurrentProgram'] as Map?)?['TimerId'];
      if (timerId != null &&
          await offerRecordingFromStart(context, timerId: timerId.toString()) !=
              false) {
        return;
      }
      if (!context.mounted) return;
      await context.push(Destinations.liveTvChannel(item.id));
      return;
    }

    if (isReadableBookItem(item)) {
      if (PlatformDetection.isAppleTV) {
        await showBookReadingUnavailableDialog(context);
        return;
      }
      final extension = BookReaderService.detectExtension(item);
      if (extension != null &&
          !BookReaderService.isSupportedExtension(extension)) {
        if (host.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context).unsupportedBookFormat(extension),
              ),
            ),
          );
        }
        return;
      }

      await context.push(Destinations.book(item.id, serverId: item.serverId));
      viewModel.load();
      return;
    }

    final mediaType = item.rawData['MediaType'] as String?;
    // Route by what the queue will contain, not just the tapped item: artists
    // are containers whose Type is not 'Audio' and whose MediaType is null,
    // but their play queue is all tracks. Without them here the queue opened
    // in the video player, which formats disc/track as "S1:E2".
    // A playlist's own MediaType can be missing or say Audio for a mixed
    // list, so this page's playlist goes by the tracks it will queue.
    final playlistTracks =
        item.type == 'Playlist' && item.id == viewModel.item?.id
        ? (host.playlistTracksOverride ?? viewModel.tracks)
        : const <AggregatedItem>[];
    final isAudio = playlistTracks.isNotEmpty
        ? playlistTracks.every((track) {
            final trackMediaType = track.rawData['MediaType'] as String?;
            return track.type == 'Audio' ||
                track.type == 'AudioBook' ||
                trackMediaType == 'Audio';
          })
        : item.type == 'Audio' ||
              item.type == 'MusicAlbum' ||
              item.type == 'AudioBook' ||
              item.type == 'MusicArtist' ||
              item.type == 'AlbumArtist' ||
              mediaType == 'Audio';

    final earlyStart = resume
        ? (item.playbackPosition ?? Duration.zero)
        : Duration.zero;
    final earlyPrerolls = isAudio
        ? null
        : _startEarlyPlaybackWork(
            item,
            startPosition: earlyStart,
            useExternalPlayer: useExternalPlayer,
            forceTranscode: forceTranscode,
          );
    Future<List<AggregatedItem>> prerollsFor(
      AggregatedItem target,
      Duration startPosition,
    ) =>
        earlyPrerolls != null &&
            target.id == item.id &&
            startPosition == earlyStart
        ? earlyPrerolls
        : _prerollsForStart(
            target,
            startPosition,
            useExternalPlayer: useExternalPlayer,
          );

    PlaybackLaunchSession? launchSession;
    Future<bool> preparePlayback() => runWithDolbyVisionStartupFallbackPrompt(
      context,
      manager,
      () async {
        switch (item.type) {
          case 'Series':
            const episodeQueueFields = 'Overview,RunTimeTicks,UserData';

            final client = _clientForItem(item);
            final ws = watchStateOf(item);
            final isFullyWatched = ws.isFullyWatched;
            final isFullyUnwatched = ws.isFullyUnwatched;

            // An unwatched Next Up is the episode to play. The whole series
            // list is only needed to find a special's season, so skip it.
            final shownNextUp = viewModel.nextUp;
            final knownNextUp =
                !isFullyWatched &&
                    !isFullyUnwatched &&
                    shownNextUp != null &&
                    !shownNextUp.isPlayed &&
                    !isSpecialEpisode(shownNextUp)
                ? shownNextUp
                : null;
            final allEpisodes = knownNextUp != null
                ? <AggregatedItem>[]
                : _mapRawItemsForServer(
                    (await client.itemsApi.getEpisodes(
                      item.id,
                      fields: episodeQueueFields,
                    ))['Items'],
                    item.serverId,
                  ).where(isEligibleNextEpisodeCandidate).toList();

            if (knownNextUp == null && allEpisodes.isEmpty) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      AppLocalizations.of(context).noEpisodesLoaded,
                    ),
                  ),
                );
              }
              throw PlaybackStartupRecoveryAbortedException();
            }

            // Resuming a watched run carries on with an episode being
            // rewatched instead of starting over.
            final rewatch = isFullyWatched && resume
                ? latestRewatch(allEpisodes)
                : null;
            AggregatedItem targetEpisode;
            if (knownNextUp != null) {
              targetEpisode = knownNextUp;
            } else if (rewatch != null) {
              targetEpisode = rewatch;
            } else if (isFullyWatched || isFullyUnwatched) {
              targetEpisode = allEpisodes.firstWhere(
                (e) => e.parentIndexNumber == 1 && e.indexNumber == 1,
                orElse: () => allEpisodes.first,
              );
            } else {
              // Next Up arrives on its own future, so fall back to whatever is part
              // way through. First unwatched can sit behind the user, since a
              // skipped episode or a special counts as unwatched. A Next Up
              // marked played is stale until its refetch lands, so go on from
              // the first unwatched episode after it.
              final shownNextUp = viewModel.nextUp;
              var nextUp = shownNextUp;
              if (shownNextUp != null && shownNextUp.isPlayed) {
                final at = allEpisodes.indexWhere(
                  (e) => e.id == shownNextUp.id,
                );
                nextUp = at < 0
                    ? null
                    : allEpisodes
                          .skip(at + 1)
                          .where((e) => !e.isPlayed)
                          .firstOrNull;
              }
              targetEpisode =
                  nextUp ??
                  allEpisodes.firstWhere(
                    (e) => !e.isPlayed && (e.playedPercentage ?? 0) > 0,
                    orElse: () => allEpisodes.firstWhere(
                      (e) => !e.isPlayed,
                      orElse: () => allEpisodes.first,
                    ),
                  );
            }

            final playableSeasonEpisodes = await _seasonQueueContaining(
              client,
              seriesId: item.id,
              serverId: item.serverId,
              target: targetEpisode,
              airedEpisodes: allEpisodes,
              fields: episodeQueueFields,
            );
            final queueEpisodes = playableSeasonEpisodes.isNotEmpty
                ? playableSeasonEpisodes
                : <AggregatedItem>[targetEpisode];

            final startIndex = queueEpisodes.indexWhere(
              (e) => e.id == targetEpisode.id,
            );
            final idx = startIndex >= 0 ? startIndex : 0;
            final (selectedEpisode, seriesQueue) =
                await _hydrateEpisodeQueue(queueEpisodes, idx);
            final startPosition =
                resume && (rewatch != null || !isFullyWatched)
                ? (selectedEpisode.playbackPosition ?? Duration.zero)
                : Duration.zero;

            ensureLaunchStillWanted(launchSession);
            final prerolls = await _prerollsForStart(
              selectedEpisode,
              startPosition,
              useExternalPlayer: useExternalPlayer,
            );
            ensureLaunchStillWanted(launchSession);
            final dvForceTranscode =
                context.mounted &&
                await _shouldForceTranscodeForDolbyVision(context, [
                  selectedEpisode,
                ]);
            final directAllowed = !dvForceTranscode && !forceTranscode;

            final epMediaStreams = mediaStreamsForCurrentSelection(
              selectedEpisode,
            );
            final epAudioStreams = epMediaStreams
                .where((s) => s['Type'] == 'Audio')
                .toList();
            final epSubtitleStreams = epMediaStreams
                .where((s) => s['Type'] == 'Subtitle')
                .toList();
            final epAudioStreamIndex = effectiveAudioStreamIndex(
              epAudioStreams,
            );
            final epSubtitleStreamIndex = _effectiveSubtitleStreamIndex(
              epSubtitleStreams,
              epAudioStreams,
              item: selectedEpisode,
            );

            await _playQueueWithPrerolls(
              manager,
              launchSession: launchSession,
              queue: seriesQueue,
              prerolls: prerolls,
              target: selectedEpisode,
              startIndex: idx,
              startPosition: startPosition,
              audioStreamIndex: epAudioStreamIndex,
              subtitleStreamIndex: epSubtitleStreamIndex,
              directAllowed: directAllowed,
            );

          case 'Season':
            final episodes = viewModel.episodes
                .where(isEligibleNextEpisodeCandidate)
                .toList();
            if (episodes.isEmpty) {
              throw PlaybackStartupRecoveryAbortedException();
            }
            final startIndex = resume
                ? episodes.indexWhere(
                    (e) => (e.playedPercentage ?? 0) > 0 && !e.isPlayed,
                  )
                : episodes.indexWhere((e) => !e.isPlayed);
            final idx = startIndex >= 0 ? startIndex : 0;
            final (selectedEpisode, seasonQueue) =
                await _hydrateEpisodeQueue(episodes, idx);
            ensureLaunchStillWanted(launchSession);
            final startPosition = resume
                ? (selectedEpisode.playbackPosition ?? Duration.zero)
                : Duration.zero;
            ensureLaunchStillWanted(launchSession);
            final prerolls = await _prerollsForStart(
              selectedEpisode,
              startPosition,
              useExternalPlayer: useExternalPlayer,
            );
            ensureLaunchStillWanted(launchSession);
            final dvForceTranscode =
                context.mounted &&
                await _shouldForceTranscodeForDolbyVision(context, [
                  selectedEpisode,
                ]);
            final directAllowed = !dvForceTranscode && !forceTranscode;

            final epMediaStreams = mediaStreamsForCurrentSelection(
              selectedEpisode,
            );
            final epAudioStreams = epMediaStreams
                .where((s) => s['Type'] == 'Audio')
                .toList();
            final epSubtitleStreams = epMediaStreams
                .where((s) => s['Type'] == 'Subtitle')
                .toList();
            final epAudioStreamIndex = effectiveAudioStreamIndex(
              epAudioStreams,
            );
            final epSubtitleStreamIndex = _effectiveSubtitleStreamIndex(
              epSubtitleStreams,
              epAudioStreams,
              item: selectedEpisode,
            );

            await _playQueueWithPrerolls(
              manager,
              launchSession: launchSession,
              queue: seasonQueue,
              prerolls: prerolls,
              target: selectedEpisode,
              startIndex: idx,
              startPosition: startPosition,
              audioStreamIndex: epAudioStreamIndex,
              subtitleStreamIndex: epSubtitleStreamIndex,
              directAllowed: directAllowed,
            );

          case 'Episode':
            var episodes = viewModel.episodes;
            if (episodes.isEmpty || !episodes.any((e) => e.id == item.id)) {
              final seriesId = item.seriesId;
              // Matches the list on screen, which for an inlined special is the
              // season being browsed rather than Specials.
              final seasonId = viewModel.effectiveSeasonId ?? item.seasonId;
              if (seriesId != null && seriesId.isNotEmpty) {
                try {
                  const episodeQueueFields = 'Overview,RunTimeTicks,UserData';
                  final client = _clientForItem(item);
                  final data = await client.itemsApi.getEpisodes(
                    seriesId,
                    seasonId: seasonId,
                    fields: episodeQueueFields,
                  );
                  episodes = _mapRawItemsForServer(
                    data['Items'],
                    item.serverId,
                  );
                } catch (_) {}
              }
            }
            ensureLaunchStillWanted(launchSession);

            if (episodes.length > 1) {
              final playableEpisodes = episodes
                  .where(
                    (e) => e.id == item.id || isEligibleNextEpisodeCandidate(e),
                  )
                  .toList();
              final startIndex = playableEpisodes.indexWhere(
                (e) => e.id == item.id,
              );
              final idx = startIndex >= 0 ? startIndex : 0;
              final (selectedEpisode, episodeQueue) =
                  await _hydrateEpisodeQueue(
                    playableEpisodes,
                    idx,
                    pageItem: item,
                  );
              ensureLaunchStillWanted(launchSession);

              // Fallback to the master item's position context if it's the target episode
              final startPosition = resume
                  ? ((selectedEpisode.id == item.id
                            ? item.playbackPosition
                            : selectedEpisode.playbackPosition) ??
                        Duration.zero)
                  : Duration.zero;

              final prerolls = await prerollsFor(
                selectedEpisode,
                startPosition,
              );
              ensureLaunchStillWanted(launchSession);

              final dvForceTranscode =
                  context.mounted &&
                  await _shouldForceTranscodeForDolbyVision(context, [
                    selectedEpisode,
                  ], mediaSourceId: host.selectedMediaSourceId);
              final directAllowed = !dvForceTranscode && !forceTranscode;
              await _playQueueWithPrerolls(
                manager,
                launchSession: launchSession,
                queue: episodeQueue,
                prerolls: prerolls,
                target: selectedEpisode,
                startIndex: idx,
                startPosition: startPosition,
                audioStreamIndex: audioStreamIndex,
                subtitleStreamIndex: subtitleStreamIndex,
                mediaSourceId: host.selectedMediaSourceId,
                audioSelectionExplicit: viewModel.selectedAudioIndex != null,
                subtitleSelectionExplicit:
                    viewModel.selectedSubtitleIndex != null,
                directAllowed: directAllowed,
              );
              break;
            }
            continue defaultCase;

          case 'Movie':
          case 'Video':
            if (viewModel.item?.type == 'BoxSet') {
              final playableQueue = await _loadFolderPlayableItemsForShuffle(
                viewModel.item!,
                fields: 'Overview,RunTimeTicks,UserData',
              );
              if (playableQueue.isNotEmpty) {
                _sortQueueByFlattenedIds(playableQueue, viewModel.flattenedIds);
                final startIndex = playableQueue.indexWhere(
                  (e) => e.id == item.id,
                );
                if (startIndex >= 0) {
                  ensureLaunchStillWanted(launchSession);
                  var targetItem = playableQueue[startIndex];
                  targetItem = await _ensureHydrated(targetItem);
                  playableQueue[startIndex] = targetItem;
                  ensureLaunchStillWanted(launchSession);

                  final startPosition = resume
                      ? (targetItem.playbackPosition ??
                            item.playbackPosition ??
                            Duration.zero)
                      : Duration.zero;
                  final prerolls = await _prerollsForStart(
                    targetItem,
                    startPosition,
                    useExternalPlayer: useExternalPlayer,
                  );
                  ensureLaunchStillWanted(launchSession);

                  final selectedMediaSourceId = host.selectedMediaSourceId;
                  final dvForceTranscode =
                      !isAudio &&
                      context.mounted &&
                      await _shouldForceTranscodeForDolbyVision(context, [
                        targetItem,
                      ], mediaSourceId: selectedMediaSourceId);
                  final directAllowed = !dvForceTranscode && !forceTranscode;

                  final epMediaStreams =
                      mediaStreamsForCurrentSelection(targetItem);
                  final epAudioStreams = epMediaStreams
                      .where((s) => s['Type'] == 'Audio')
                      .toList();
                  final epSubtitleStreams = epMediaStreams
                      .where((s) => s['Type'] == 'Subtitle')
                      .toList();
                  final epAudioStreamIndex = effectiveAudioStreamIndex(
                    epAudioStreams,
                  );
                  final epSubtitleStreamIndex = _effectiveSubtitleStreamIndex(
                    epSubtitleStreams,
                    epAudioStreams,
                    item: targetItem,
                  );

                  await _playQueueWithPrerolls(
                    manager,
                    launchSession: launchSession,
                    queue: playableQueue,
                    prerolls: prerolls,
                    target: targetItem,
                    startIndex: startIndex,
                    startPosition: startPosition,
                    audioStreamIndex: epAudioStreamIndex,
                    subtitleStreamIndex: epSubtitleStreamIndex,
                    mediaSourceId: selectedMediaSourceId,
                    audioSelectionExplicit:
                        viewModel.selectedAudioIndex != null,
                    subtitleSelectionExplicit:
                        viewModel.selectedSubtitleIndex != null,
                    directAllowed: directAllowed,
                  );
                  break;
                }
              }
            }
            continue defaultCase;

          case 'BoxSet':
            final playableQueue = await _loadFolderPlayableItemsForShuffle(
              item,
              fields: 'Overview,RunTimeTicks,UserData',
            );
            if (playableQueue.isEmpty) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      AppLocalizations.of(context).noEpisodesLoaded,
                    ),
                  ),
                );
              }
              throw PlaybackStartupRecoveryAbortedException();
            }

            _sortQueueByFlattenedIds(playableQueue, viewModel.flattenedIds);

            final (startIndex, startPosition) = _resolveQueueResumeStart(
              playableQueue,
              resumeRewatch: resume,
            );

            ensureLaunchStillWanted(launchSession);
            var targetItem = playableQueue[startIndex];
            targetItem = await _ensureHydrated(targetItem);
            playableQueue[startIndex] = targetItem;
            ensureLaunchStillWanted(launchSession);

            final dvForceTranscode =
                context.mounted &&
                await _shouldForceTranscodeForDolbyVision(context, [
                  targetItem,
                ]);
            final directAllowed = !dvForceTranscode && !forceTranscode;

            final epMediaStreams = mediaStreamsForCurrentSelection(targetItem);
            final epAudioStreams = epMediaStreams
                .where((s) => s['Type'] == 'Audio')
                .toList();
            final epSubtitleStreams = epMediaStreams
                .where((s) => s['Type'] == 'Subtitle')
                .toList();
            final epAudioStreamIndex = effectiveAudioStreamIndex(
              epAudioStreams,
            );
            final epSubtitleStreamIndex = _effectiveSubtitleStreamIndex(
              epSubtitleStreams,
              epAudioStreams,
              item: targetItem,
            );

            await runPlaybackStart(
              launchSession,
              () => manager.playItems(
                playableQueue,
                startIndex: startIndex,
                startPosition: startPosition,
                audioStreamIndex: epAudioStreamIndex,
                subtitleStreamIndex: epSubtitleStreamIndex,
                audioSelectionExplicit: false,
                subtitleSelectionExplicit: false,
                enableDirectPlay: directAllowed,
                enableDirectStream: directAllowed,
              ),
            );
            break;

          case 'MusicArtist':
            final client = _clientForItem(item);
            final data = await client.itemsApi.getItems(
              artistIds: [item.id],
              includeItemTypes: const ['Audio'],
              sortBy: 'Album,ParentIndexNumber,IndexNumber,SortName',
              recursive: true,
              fields: 'PrimaryImageAspectRatio,BasicSyncInfo',
            );
            final tracks = _mapRawItemsForServer(data['Items'], item.serverId);
            if (tracks.isEmpty) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(AppLocalizations.of(context).noItemsFound),
                  ),
                );
              }
              throw PlaybackStartupRecoveryAbortedException();
            }
            await runPlaybackStart(
              launchSession,
              () => manager.playItems(tracks),
            );
            break;

          case 'MusicAlbum':
            var tracks = viewModel.tracks;
            if (tracks.isEmpty) {
              final client = _clientForItem(item);
              final data = await client.itemsApi.getItems(
                parentId: item.id,
                includeItemTypes: const ['Audio'],
                sortBy: 'ParentIndexNumber,IndexNumber,SortName',
                fields:
                    'PrimaryImageAspectRatio,BasicSyncInfo,UserData,RunTimeTicks',
              );
              tracks = _mapRawItemsForServer(data['Items'], item.serverId);
            }
            if (tracks.isEmpty) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(AppLocalizations.of(context).noItemsFound),
                  ),
                );
              }
              throw PlaybackStartupRecoveryAbortedException();
            }
            int albumStartIndex = 0;
            if (resume) {
              final resumeIdx = tracks.indexWhere(
                (e) =>
                    !e.isPlayed &&
                    ((e.playbackPosition?.inMilliseconds ?? 0) > 0 ||
                        (e.playedPercentage ?? 0) > 0),
              );
              if (resumeIdx >= 0) {
                albumStartIndex = resumeIdx;
              }
            }
            // Music remembers which track was playing but starts it from the
            // beginning, matching standard music player behavior.
            await runPlaybackStart(
              launchSession,
              () => manager.playItems(tracks, startIndex: albumStartIndex),
            );
            break;

          case 'Playlist':
            var tracks = host.playlistTracksOverride ?? viewModel.tracks;
            if (tracks.isEmpty && host.playlistTracksOverride == null) {
              final client = _clientForItem(item);
              final data = await client.itemsApi.getPlaylistItems(item.id);
              tracks = _mapRawItemsForServer(data['Items'], item.serverId);
            }
            if (tracks.isEmpty) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(AppLocalizations.of(context).noItemsFound),
                  ),
                );
              }
              throw PlaybackStartupRecoveryAbortedException();
            }
            ensureLaunchStillWanted(launchSession);

            // Start at the first unwatched item, or resume the one left partway
            // through, instead of always restarting from the top.
            final (startIndex, startPosition) = _resolveQueueResumeStart(
              tracks,
            );

            // Playlists can contain video, so honor the Dolby Vision
            // force-transcode check before allowing direct play/stream.
            final dvForceTranscode =
                context.mounted &&
                await _shouldForceTranscodeForDolbyVision(context, tracks);
            final directAllowed = !dvForceTranscode && !forceTranscode;
            await runPlaybackStart(
              launchSession,
              () => manager.playItems(
                tracks,
                startIndex: startIndex,
                startPosition: startPosition,
                enableDirectPlay: directAllowed,
                enableDirectStream: directAllowed,
              ),
            );
            break;

          case 'AudioBook':
            final client = _clientForItem(item);
            const audioChildFields =
                'BasicSyncInfo,PrimaryImageAspectRatio,RunTimeTicks,MediaSources,MediaSourceCount,MediaType,IndexNumber,ParentIndexNumber,Artists,AlbumArtist,Genres,Chapters,UserData';
            bool isAudioChild(dynamic e) {
              final childType = e is Map ? e['Type']?.toString() : null;
              return childType == 'Audio' || childType == 'AudioBook';
            }

            // A container audiobook lists its chapters as child items, so only
            // a folder is worth asking about. A ParentId query against a leaf
            // times the server out, and where it answers it ignores the filter
            // and hands back the top level libraries, which the check drops.
            if (item.isFolder) {
              final data = await client.itemsApi.getItems(
                parentId: item.id,
                includeItemTypes: const ['Audio', 'AudioBook'],
                sortBy: 'ParentIndexNumber,IndexNumber,SortName',
                fields: audioChildFields,
              );
              final rawChildren = (data['Items'] as List?) ?? const [];
              final childItems = rawChildren.where(isAudioChild).toList();
              if (childItems.isNotEmpty) {
                final children = _mapRawItemsForServer(childItems, item.serverId);
                int startIndex = 0;
                Duration startPos = Duration.zero;
                if (resume) {
                  final resumeIdx = children.indexWhere(
                    (e) =>
                        !e.isPlayed &&
                        ((e.playbackPosition?.inMilliseconds ?? 0) > 0 ||
                            (e.playedPercentage ?? 0) > 0),
                  );
                  if (resumeIdx >= 0) {
                    startIndex = resumeIdx;
                    startPos =
                        children[resumeIdx].playbackPosition ?? Duration.zero;
                  } else {
                    final nextUnplayed = children.indexWhere((e) => !e.isPlayed);
                    if (nextUnplayed >= 0) {
                      startIndex = nextUnplayed;
                    }
                  }
                }
                await runPlaybackStart(
                  launchSession,
                  () => manager.playItems(
                    children,
                    startIndex: startIndex,
                    startPosition: startPos,
                  ),
                );
                break;
              }
            }

            // Leaf audiobook: enqueue the sibling chapters from the parent
            // folder so the book plays through, starting at this file.
            final parentId = item.rawData['ParentId']?.toString();
            if (parentId != null && parentId.isNotEmpty) {
              final siblingsRaw = await audiobookSiblingsRaw(
                client.itemsApi,
                parentId,
                fields: audioChildFields,
              );
              final siblings = _mapRawItemsForServer(
                siblingsRaw.where(isAudioChild).toList(),
                item.serverId,
              );
              final startIndex = siblings.indexWhere((t) => t.id == item.id);
              if (siblings.isNotEmpty && startIndex >= 0) {
                final targetSibling = siblings[startIndex];
                final startPos = resume
                    ? (targetSibling.playbackPosition ??
                          item.playbackPosition ??
                          Duration.zero)
                    : Duration.zero;
                await runPlaybackStart(
                  launchSession,
                  () => manager.playItems(
                    siblings,
                    startIndex: startIndex,
                    startPosition: startPos,
                  ),
                );
                break;
              }
            }

            continue defaultCase;

          defaultCase:
          default:
            final startPosition = resume
                ? (item.playbackPosition ?? Duration.zero)
                : Duration.zero;
            final prerolls = await prerollsFor(item, startPosition);
            ensureLaunchStillWanted(launchSession);
            final selectedMediaSourceId = host.selectedMediaSourceId;
            final dvForceTranscode =
                !isAudio &&
                context.mounted &&
                await _shouldForceTranscodeForDolbyVision(context, [
                  item,
                ], mediaSourceId: selectedMediaSourceId);
            final directAllowed = !dvForceTranscode && !forceTranscode;
            await _playQueueWithPrerolls(
              manager,
              launchSession: launchSession,
              queue: <AggregatedItem>[item],
              prerolls: prerolls,
              target: item,
              startPosition: startPosition,
              audioStreamIndex: audioStreamIndex,
              subtitleStreamIndex: subtitleStreamIndex,
              mediaSourceId: selectedMediaSourceId,
              audioSelectionExplicit: viewModel.selectedAudioIndex != null,
              subtitleSelectionExplicit:
                  viewModel.selectedSubtitleIndex != null,
              directAllowed: directAllowed,
            );
        }
      },
    );

    await _pushPlayerRouteWhileStartingPlayback(
      context,
      destination: isAudio
          ? Destinations.audioPlayer
          : Destinations.videoPlayer,
      startPlayback: (session) {
        launchSession = session;
        return preparePlayback();
      },
    );
  }

  /// The first items of the server's own shuffle of [item], or null when
  /// its server doesn't shuffle it (or starting one failed).
  Future<List<AggregatedItem>?> _serverShuffleQueue(AggregatedItem item) async {
    try {
      return await ServerShuffleQueue.instance.start(
        _clientForItem(item),
        item,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _shuffleInternal(
    BuildContext context,
    AggregatedItem item,
  ) async {
    final manager = GetIt.instance<PlaybackManager>();
    Future<({List<AggregatedItem> queue, bool isAudio, bool forceTranscode})?>
    prepareQueue(PlaybackLaunchSession? session) async {
      // With a player route already up, the session is the lifecycle: the
      // rotation the player forces on a phone unmounts this context while
      // the start is still wanted. Without one the context is all there is.
      bool launchGone() =>
          session == null ? !context.mounted : !session.isActive;
      // A server that shuffles itself (Silo) hands out the order. Otherwise
      // every item is loaded and shuffled here.
      final serverShuffled = await _serverShuffleQueue(item);
      if (launchGone()) return null;
      final List<AggregatedItem> shuffled;
      if (serverShuffled != null && serverShuffled.isNotEmpty) {
        shuffled = List<AggregatedItem>.from(serverShuffled);
      } else {
        final queue = await _shuffleQueueForItem(item);
        final playableQueue = queue
            .where((e) => isEligibleNextEpisodeCandidate(e) || e.id == item.id)
            .toList();
        if (playableQueue.isEmpty || launchGone()) return null;
        shuffled = List<AggregatedItem>.from(playableQueue)..shuffle();
      }
      shuffled[0] = await _ensureHydrated(shuffled.first);
      if (launchGone()) return null;
      final isAudio = shuffled.every((queuedItem) {
        final mediaType = queuedItem.rawData['MediaType'] as String?;
        return queuedItem.type == 'Audio' || mediaType == 'Audio';
      });
      final forceTranscode =
          !isAudio &&
          context.mounted &&
          await _shouldForceTranscodeForDolbyVision(context, [shuffled.first]);
      if (launchGone()) return null;
      return (
        queue: shuffled,
        isAudio: isAudio,
        forceTranscode: forceTranscode,
      );
    }

    Future<bool> startPlayback(
      PlaybackLaunchSession? launchSession,
      ({List<AggregatedItem> queue, bool isAudio, bool forceTranscode})
      prepared,
    ) => runWithDolbyVisionStartupFallbackPrompt(
      context,
      manager,
      () => runPlaybackStart(
        launchSession,
        () => manager.playItems(
          prepared.queue,
          enableDirectPlay: !prepared.forceTranscode,
          enableDirectStream: !prepared.forceTranscode,
        ),
      ),
    );

    final canOpenVideoBeforeQueueWork = switch (item.type) {
      'Series' || 'Season' || 'BoxSet' => true,
      _ => false,
    };
    if (canOpenVideoBeforeQueueWork) {
      await _pushPlayerRouteWhileStartingPlayback(
        context,
        destination: Destinations.videoPlayer,
        startPlayback: (launchSession) async {
          final prepared = await prepareQueue(launchSession);
          if (prepared == null) return false;
          return startPlayback(launchSession, prepared);
        },
      );
      return;
    }

    final prepared = await prepareQueue(null);
    if (prepared == null || !context.mounted) return;

    await _pushPlayerRouteWhileStartingPlayback(
      context,
      destination: prepared.isAudio
          ? Destinations.audioPlayer
          : Destinations.videoPlayer,
      startPlayback: (launchSession) => startPlayback(launchSession, prepared),
    );
  }

  Future<void> castToDevice(BuildContext context, AggregatedItem item) async {
    // A series, season or box set carries no media sources of its own, and
    // asking the server for PlaybackInfo on one fails with a 500. Cast
    // whatever the play button would play instead.
    if (item.mediaSources.isEmpty) {
      final nextUp = viewModel.nextUp;
      if (nextUp == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).failedToLoad)),
        );
        return;
      }
      final resumeTicks = nextUp.playbackPosition == null
          ? null
          : nextUp.playbackPosition!.inMicroseconds * 10;
      await showRemotePlayToSessionDialog(
        context,
        item: nextUp,
        startPositionTicks: resumeTicks,
      );
      return;
    }

    final mediaStreams = mediaStreamsForCurrentSelection(item);
    final audioStreams = mediaStreams
        .where((s) => s['Type'] == 'Audio')
        .toList();
    final subtitleStreams = mediaStreams
        .where((s) => s['Type'] == 'Subtitle')
        .toList();
    final audioStreamIndex = effectiveAudioStreamIndex(audioStreams);
    final subtitleStreamIndex = _effectiveSubtitleStreamIndex(
      subtitleStreams,
      audioStreams,
      item: item,
    );
    final positionTicks = item.playbackPosition == null
        ? null
        : item.playbackPosition!.inMicroseconds * 10;
    await showRemotePlayToSessionDialog(
      context,
      item: item,
      startPositionTicks: positionTicks,
      mediaSourceId: host.selectedMediaSourceId,
      pinMediaSource: isPickedVersion(
        viewModel,
        host.selectedMediaSourceId,
      ),
      audioStreamIndex: audioStreamIndex,
      subtitleStreamIndex: subtitleStreamIndex,
    );
  }

  List<Map<String, dynamic>> mediaStreamsForCurrentSelection(
    AggregatedItem item,
  ) {
    final selectedSource = selectedMediaSourceForItem(
      item,
      host.selectedMediaSourceId,
    );
    return mediaStreamsForItem(item, selectedSource);
  }

  List<AggregatedItem> _localTrailersFromFeatures(
    List<AggregatedItem> features,
  ) => features
      .where((feature) => isTrailerFeature(feature) && feature.id.isNotEmpty)
      .toList(growable: false);

  List<AggregatedItem> _preferredLocalTrailerFirst(
    List<AggregatedItem> candidates,
  ) {
    final preferred = _preferredLocalTrailer(candidates);
    if (preferred == null) return candidates;
    return [preferred, ...candidates.where((c) => !identical(c, preferred))];
  }

  AggregatedItem? _preferredLocalTrailer(List<AggregatedItem> candidates) {
    if (candidates.isEmpty) {
      return null;
    }

    final preferred = GetIt.instance<UserPreferences>()
        .get(UserPreferences.defaultAudioLanguage)
        .trim();
    if (preferred.isEmpty) {
      return candidates.first;
    }

    final preferredNormalized = normalizeLanguage(preferred);
    if (preferredNormalized.isEmpty) {
      return candidates.first;
    }
    final preferredIso3 = toIso3Language(preferredNormalized);

    for (final candidate in candidates) {
      if (_trailerHasPreferredAudio(
        candidate,
        preferredNormalized,
        preferredIso3,
      )) {
        return candidate;
      }
    }

    return candidates.first;
  }

  bool _trailerHasPreferredAudio(
    AggregatedItem trailer,
    String preferredNormalized,
    String preferredIso3,
  ) {
    final audioStreams = _audioStreamsForTrailer(trailer);
    return audioStreams.any(
      (stream) => languageMatchesPreferred(
        (stream['Language'] as String?)?.trim(),
        preferredNormalized,
        preferredIso3,
      ),
    );
  }

  List<Map<String, dynamic>> _audioStreamsForTrailer(AggregatedItem trailer) {
    final List<Map<String, dynamic>> audio = <Map<String, dynamic>>[];

    for (final stream in trailer.mediaStreams) {
      if (stream['Type'] == 'Audio') {
        audio.add(stream);
      }
    }

    for (final source in trailer.mediaSources) {
      final streams =
          (source['MediaStreams'] as List?)?.whereType<Map>() ?? const <Map>[];
      for (final stream in streams) {
        final casted = stream.cast<String, dynamic>();
        if (casted['Type'] == 'Audio') {
          audio.add(casted);
        }
      }
    }

    return audio;
  }

  Future<List<AggregatedItem>> _loadLocalTrailersOnDemand(
    AggregatedItem item,
  ) async {
    final client = GetIt.instance<MediaServerClient>();
    final candidates = <AggregatedItem>[];
    try {
      final trailers = await client.itemsApi.getLocalTrailers(item.id);
      for (final raw in trailers) {
        final id = raw['Id']?.toString();
        if (id == null || id.isEmpty) {
          continue;
        }
        candidates.add(
          AggregatedItem(id: id, serverId: item.serverId, rawData: raw),
        );
      }
    } catch (_) {}
    return candidates;
  }

  String? _localTrailerImageUrl(AggregatedItem trailer, AggregatedItem item) {
    final imageApi = viewModel.imageApi;
    if (trailer.primaryImageTag case final tag?) {
      return imageApi.getPrimaryImageUrl(trailer.id, maxWidth: 320, tag: tag);
    }
    if (item.backdropImageTags.isEmpty) return null;
    return imageApi.getBackdropImageUrl(
      item.id,
      maxWidth: 320,
      tag: item.backdropImageTags.first,
    );
  }

  Future<void> playTrailer(BuildContext context, AggregatedItem item) async {
    var locals = _localTrailersFromFeatures(viewModel.features);
    if (locals.isEmpty) locals = await _loadLocalTrailersOnDemand(item);
    final choices = trailerChoicesFor(
      locals: _preferredLocalTrailerFirst(locals),
      remoteTrailers: item.remoteTrailers,
      localImageUrl: (trailer) => _localTrailerImageUrl(trailer, item),
    );
    if (choices.isEmpty && viewModel.searchesYouTubeForTrailer) {
      final url = await YouTubeStreamResolver.searchTrailer(
        item.name,
        year: item.productionYear,
      );
      if (url != null) choices.add(TrailerChoice.remote(url, null));
    }
    if (!context.mounted) return;

    if (choices.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).noPlayableTrailerFound),
        ),
      );
      return;
    }
    final choice = choices.length == 1
        ? choices.single
        : await TrailerPicker.show(
            context,
            itemName: item.name,
            choices: choices,
          );
    if (choice == null || !context.mounted) return;
    await _playTrailerChoice(context, choice);
  }

  Future<void> playSeerrTrailer(
    BuildContext context,
    String itemName,
    List<SeerrVideo> videos,
    SeerrVideo best,
  ) async {
    final choices = seerrTrailerChoices(videos);
    if (choices.length < 2) return openSeerrTrailer(context, best);
    final choice = await TrailerPicker.show(
      context,
      itemName: itemName,
      choices: choices,
    );
    if (choice == null || !context.mounted) return;
    await _playTrailerChoice(context, choice);
  }

  Future<void> _playTrailerChoice(
    BuildContext context,
    TrailerChoice choice,
  ) async {
    final manager = GetIt.instance<PlaybackManager>();
    final localTrailer = choice.local;
    if (localTrailer != null) {
      await _pushPlayerRouteWhileStartingPlayback(
        context,
        destination: Destinations.videoPlayer,
        startPlayback: (launchSession) async {
          final forceTranscode = await shouldForceTranscodeForDolbyVisionQueue(
            context,
            [localTrailer],
          );
          if (!context.mounted) return false;
          return runWithDolbyVisionStartupFallbackPrompt(
            context,
            manager,
            () => runPlaybackStart(
              launchSession,
              () => manager.playItems(
                [localTrailer],
                enableDirectPlay: !forceTranscode,
                enableDirectStream: !forceTranscode,
              ),
            ),
          );
        },
      );
      return;
    }

    final trailerUrl = choice.url;
    if (trailerUrl == null) return;
    if (opensTrailersExternally() &&
        await launchTrailerExternally(trailerUrl)) {
      return;
    }
    if (!context.mounted) return;
    await context.push(Destinations.trailer(url: trailerUrl));
  }
}

/// Plays [item] from a chapter start. Shared by every detail style.
Future<void> playDetailItemFromChapter(
  BuildContext context,
  ItemDetailViewModel viewModel,
  AggregatedItem item,
  Duration startPosition,
  String? mediaSourceId,
) async {
  final manager = GetIt.instance<PlaybackManager>();
  await launchPlayerWhilePreparing(
    context,
    manager: manager,
    destination: Destinations.videoPlayer,
    startPlayback: (launchSession) async {
      final forceTranscode = await shouldForceTranscodeForDolbyVisionQueue(
        context,
        [item],
        mediaSourceId: mediaSourceId,
      );
      if (!context.mounted) return false;
      return runWithDolbyVisionStartupFallbackPrompt(
        context,
        manager,
        () => runPlaybackStart(
          launchSession,
          () => manager.playItems(
            [item],
            startPosition: startPosition,
            mediaSourceId: mediaSourceId,
            pinMediaSource: isPickedVersion(viewModel, mediaSourceId),
            enableDirectPlay: !forceTranscode,
            enableDirectStream: !forceTranscode,
          ),
        ),
      );
    },
  );
}
