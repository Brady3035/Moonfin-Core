part of '../item_detail_screen.dart';

mixin _DetailTrackAndServerActions on _DetailActionCore {
  void _syncAudioSelectionFromActivePlayback() {
    final activeAudioIndex = _activePlaybackAudioIndex();
    if (activeAudioIndex != null) {
      _selectedAudioIndex = activeAudioIndex;
    }
  }

  void _syncSubtitleSelectionFromActivePlayback() {
    final activeSubtitleIndex = _activePlaybackSubtitleIndex();
    if (activeSubtitleIndex != null) {
      _selectedSubtitleIndex = activeSubtitleIndex;
    }
  }

  List<Map<String, dynamic>> _streamsForTrackSelectors(
    AggregatedItem item,
    Map<String, dynamic>? selectedSource,
  ) {
    final manager = GetIt.instance<PlaybackManager>();
    final queued = manager.queueService.currentItem;
    final resolution = manager.currentResolution;
    if (queued?.id == item.id &&
        resolution != null &&
        resolution.mediaStreams.isNotEmpty &&
        !manager.streamsOutdatedFor(item.id)) {
      return resolution.mediaStreams;
    }
    return mediaStreamsForItem(item, selectedSource);
  }

  void _openSubtitleSelector(BuildContext context, AggregatedItem item) {
    final selectedSource = selectedMediaSourceForItem(
      item,
      host.selectedMediaSourceId,
    );
    final selectorStreams = _streamsForTrackSelectors(item, selectedSource);
    final subtitleStreams = selectorStreams
        .where((s) => s['Type'] == 'Subtitle')
        .toList();
    final audioStreams = selectorStreams
        .where((s) => s['Type'] == 'Audio')
        .toList();
    _showSubtitleSelector(context, item, subtitleStreams, audioStreams);
  }

  int? _activePlaybackAudioIndex() {
    final item = viewModel.item;
    if (item == null) return null;
    final manager = GetIt.instance<PlaybackManager>();
    final queued = manager.queueService.currentItem;
    if (queued?.id != item.id) return null;
    return manager.audioStreamIndex;
  }

  int? _activePlaybackSubtitleIndex() {
    final item = viewModel.item;
    if (item == null) return null;
    final manager = GetIt.instance<PlaybackManager>();
    final queued = manager.queueService.currentItem;
    if (queued?.id != item.id) return null;
    return manager.subtitleStreamIndex;
  }

  int? _effectiveAudioStreamIndex(List<Map<String, dynamic>> audioStreams) {
    if (_selectedAudioIndex != null) {
      return _selectedAudioIndex;
    }
    final active = _activePlaybackAudioIndex();
    if (active != null) {
      return active;
    }

    final prefs = GetIt.instance<UserPreferences>();
    final manager = GetIt.instance<PlaybackManager>();
    return computeEffectiveAudioIndex(
      audioStreams: audioStreams,
      preferredAudioLanguage:
          manager.lastExplicitAudioLanguage ??
          prefs.get(UserPreferences.defaultAudioLanguage),
      fallbackAudioLanguage: prefs.get(UserPreferences.fallbackAudioLanguage),
      preferDefaultAudioTrack: prefs.get(
        UserPreferences.preferDefaultAudioTrack,
      ),
      preferAudioDescription: prefs.get(UserPreferences.preferAudioDescription),
      originalLanguage: viewModel.item?.originalLanguage,
      explicitAudioIndex: null,
      lastExplicitAudioIndex: manager.lastExplicitAudioIndex,
      lastExplicitAudioTitle: manager.lastExplicitAudioTitle,
    );
  }

  int? _effectiveSubtitleStreamIndex(
    List<Map<String, dynamic>> subtitleStreams,
    List<Map<String, dynamic>> audioStreams, {
    AggregatedItem? item,
  }) {
    final prefs = GetIt.instance<UserPreferences>();
    final audioStreamIndex = _effectiveAudioStreamIndex(audioStreams);
    String? activeAudioLanguage;
    if (audioStreamIndex != null) {
      final activeAudioStream = audioStreams.firstWhere(
        (s) => s['Index'] == audioStreamIndex,
        orElse: () => <String, dynamic>{},
      );
      activeAudioLanguage = activeAudioStream['Language'] as String?;
    }

    // Only for the item on screen. Callers naming a different episode want it
    // resolved against that episode's own streams, where an index picked here
    // means nothing.
    if (item == null && _selectedSubtitleIndex != null) {
      return _selectedSubtitleIndex;
    }

    final targetItem = item ?? viewModel.item;
    var preferredLanguage = prefs.get(UserPreferences.defaultSubtitleLanguage);
    var subtitleMode = prefs.get(UserPreferences.subtitleMode);

    if (targetItem != null) {
      final seriesId = targetItem.seriesId;
      if (seriesId != null && seriesId.isNotEmpty) {
        final seriesSubPref = prefs.getSeriesSubtitlePreference(seriesId);
        if (seriesSubPref.isNone) {
          return -1;
        } else if (seriesSubPref.isNotEmpty) {
          final matchedIndex = matchSeriesTrackIndex(
            streams: subtitleStreams,
            pref: seriesSubPref,
          );
          if (matchedIndex != null) return matchedIndex;
        }
      }
    }

    return computeEffectiveSubtitleIndex(
      subtitleStreams: subtitleStreams,
      selectedSubtitleIndex: _selectedSubtitleIndex,
      activePlaybackSubtitleIndex: _activePlaybackSubtitleIndex(),
      subtitleMode: subtitleMode,
      preferredLanguage: preferredLanguage,
      fallbackLanguage: prefs.get(UserPreferences.fallbackSubtitleLanguage),
      preferSdh: prefs.get(UserPreferences.preferSdhSubtitles),
      preferTextSubtitles: prefs.get(UserPreferences.preferTextSubtitles),
      preferExternalSubtitles:
          prefs.get(UserPreferences.preferExternalSubtitles),
      pgsDirectPlay: prefs.get(UserPreferences.pgsDirectPlay),
      assDirectPlay: prefs.get(UserPreferences.assDirectPlay),
      preferredAudioLanguage: prefs.get(UserPreferences.defaultAudioLanguage),
      activeAudioLanguage: activeAudioLanguage,
    );
  }

  void _showAudioSelector(
    BuildContext context,
    List<Map<String, dynamic>> streams,
  ) async {
    _syncAudioSelectionFromActivePlayback();
    final effectiveAudioIndex = _effectiveAudioStreamIndex(streams);
    final currentIdx = effectiveAudioIndex != null
        ? streams.indexWhere((s) => s['Index'] == effectiveAudioIndex)
        : streams.indexWhere((s) => s['IsDefault'] == true);
    final result = await TrackSelectorDialog.show(
      context,
      title: AppLocalizations.of(context).audioTrack,
      options: streams.asMap().entries.map((entry) {
        final l10n = AppLocalizations.of(context);
        final trackNumber = entry.key + 1;
        final s = entry.value;
        final display =
            s['DisplayTitle'] as String? ??
            s['Language'] as String? ??
            l10n.unknown;
        final codec = s['Codec'] as String?;
        return TrackOption(
          label: '$trackNumber - $display',
          subtitle: codec?.toUpperCase(),
          scrollLabel: true,
          scrollSubtitle: true,
        );
      }).toList(),
      selectedIndex: currentIdx >= 0 ? currentIdx : null,
    );
    if (result != null && result < streams.length) {
      _selectedAudioIndex = streams[result]['Index'] as int?;
      notifyListeners();
    }
  }

  bool _canDownloadRemoteSubtitles(AggregatedItem item) {
    final user = GetIt.instance<UserRepository>().currentUser;
    final mediaType = item.rawData['MediaType'] as String?;
    final isAudio =
        item.type == 'Audio' ||
        item.type == 'MusicAlbum' ||
        item.type == 'AudioBook' ||
        mediaType == 'Audio';

    return (user?.canManageSubtitles ?? false) &&
        item.mediaSources.isNotEmpty &&
        item.type != 'Photo' &&
        !_isReadableBookItem(item) &&
        !isAudio;
  }

  /// Waits for a freshly downloaded subtitle to show up on the item.
  ///
  /// The wait asks the item endpoint for the media streams alone rather than
  /// reloading the view model: a view model load blanks the screen behind a
  /// loading overlay and fans out into ratings, similar items, features and
  /// Seerr, none of which say anything about whether the subtitle has landed.
  /// One reload happens at the end, when there is something new to show.
  Future<Map<String, dynamic>?> _awaitDownloadedSubtitle(
    AggregatedItem currentItem,
    MediaServerClient client,
    Set<int> existingIndexes,
  ) async {
    final found = await awaitNewSubtitleStream(
      client: client,
      item: currentItem,
      existingIndexes: existingIndexes,
      streamsOf: (refreshed) => mediaStreamsForItem(
        refreshed,
        selectedMediaSourceForItem(refreshed, host.selectedMediaSourceId),
      ),
      keepGoing: () => host.mounted,
    );

    if (found != null) {
      // The playing session resolved before the download, so its stream list
      // has to stop standing in for the item the reload is about to bring back.
      GetIt.instance<PlaybackManager>().markStreamsOutdated(currentItem.id);
      await viewModel.load();
    }
    return found;
  }

  Future<void> _downloadRemoteSubtitles(
    BuildContext context,
    AggregatedItem item,
    List<Map<String, dynamic>> subtitleStreams,
    List<Map<String, dynamic>> audioStreams,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final client = GetIt.instance<MediaServerClient>();
    final languages = remoteSubtitleLanguages(subtitleStreams, audioStreams);

    List<Map<String, dynamic>> results;
    try {
      results = await withProgressSnackBar(
        messenger,
        AppLocalizations.of(context).searchingSubtitles,
        () => searchRemoteSubtitlesIn(
          client.itemsApi,
          item.id,
          languages,
          mediaSourceId: selectedMediaSourceForItem(
            item,
            host.selectedMediaSourceId,
          )?['Id']?.toString(),
        ),
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      trySnackBar(
        messenger,
        SnackBar(
          content: Text(
            remoteSubtitleErrorMessage(
              error,
              AppLocalizations.of(context),
              action: AppLocalizations.of(context).search,
            ),
          ),
        ),
      );
      return;
    }

    if (!context.mounted) {
      return;
    }
    if (results.isEmpty) {
      trySnackBar(
        messenger,
        SnackBar(
          content: Text(
            AppLocalizations.of(
              context,
            ).noRemoteSubtitlesFound(languages.join(', ')),
          ),
        ),
      );
      return;
    }

    final l10n = AppLocalizations.of(context);
    final result = await TrackSelectorDialog.show(
      context,
      title: l10n.downloadSubtitles,
      options: results.map((subtitle) {
        final label =
            subtitle['Name'] as String? ??
            subtitle['Author'] as String? ??
            l10n.subtitles;
        final subtitleText = remoteSubtitleDetails(subtitle, l10n);
        return TrackOption(
          label: label,
          subtitle: subtitleText.isNotEmpty ? subtitleText : null,
          subtitleMaxLines: 2,
          badges: remoteSubtitleFlags(subtitle, l10n),
        );
      }).toList(),
    );

    if (!context.mounted || result == null || result >= results.length) {
      return;
    }

    final subtitleId = results[result]['Id']?.toString();
    if (subtitleId == null || subtitleId.isEmpty) {
      trySnackBar(
        messenger,
        SnackBar(
          content: Text(AppLocalizations.of(context).selectedSubtitleInvalid),
        ),
      );
      return;
    }

    final existingIndexes = subtitleStreams
        .map((stream) => stream['Index'] as int?)
        .whereType<int>()
        .toSet();

    try {
      final newStream = await withProgressSnackBar(
        messenger,
        AppLocalizations.of(context).downloadingSubtitle,
        () async {
          await client.itemsApi.downloadRemoteSubtitle(item.id, subtitleId);
          return _awaitDownloadedSubtitle(item, client, existingIndexes);
        },
      );
      if (!context.mounted) {
        return;
      }

      if (newStream != null) {
        _selectedSubtitleIndex = newStream['Index'] as int?;
        notifyListeners();
        trySnackBar(
          messenger,
          SnackBar(
            content: Text(
              AppLocalizations.of(context).subtitleDownloadedSelected(
                newStream['DisplayTitle'] as String? ??
                    newStream['Title'] as String? ??
                    newStream['Language'] as String? ??
                    AppLocalizations.of(context).unknown,
              ),
            ),
          ),
        );
        return;
      }

      trySnackBar(
        messenger,
        SnackBar(
          content: Text(AppLocalizations.of(context).subtitleDownloadedPending),
        ),
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      trySnackBar(
        messenger,
        SnackBar(
          content: Text(
            remoteSubtitleErrorMessage(
              error,
              AppLocalizations.of(context),
              action: AppLocalizations.of(context).download,
            ),
          ),
        ),
      );
    }
  }

  void _showSubtitleSelector(
    BuildContext context,
    AggregatedItem item,
    List<Map<String, dynamic>> streams,
    List<Map<String, dynamic>> audioStreams,
  ) async {
    final prefs = GetIt.instance<UserPreferences>();
    _syncSubtitleSelectionFromActivePlayback();
    final canDownloadRemote = _canDownloadRemoteSubtitles(item);
    final displayStreams = sortedSubtitleStreams(streams);
    final effectiveSubtitleIndex = _effectiveSubtitleStreamIndex(
      streams,
      audioStreams,
    );
    final currentIdx = computeSubtitleDialogSelectedIndex(
      displayStreams,
      effectiveSubtitleIndex,
    );
    final options = [
      TrackOption(label: AppLocalizations.of(context).none),
      ...displayStreams.asMap().entries.map((entry) {
        final l10n = AppLocalizations.of(context);
        final trackNumber = entry.key + 1;
        final s = entry.value;
        final display =
            s['DisplayTitle'] as String? ??
            s['Language'] as String? ??
            l10n.unknown;
        final subtitleType = ((s['Codec'] as String?) ?? l10n.unknown)
            .toUpperCase();
        final deliveryMethod = (s['DeliveryMethod'] as String?)
            ?.trim()
            .toLowerCase();
        final location = s['IsExternal'] == true
            ? l10n.external
            : (deliveryMethod == 'embed' ? l10n.embedded : l10n.internal);
        return TrackOption(
          label: '$trackNumber - $display',
          subtitle: '$subtitleType · $location',
          scrollLabel: true,
          scrollSubtitle: true,
        );
      }),
    ];
    final downloadOptionIndex = canDownloadRemote ? options.length : null;
    if (canDownloadRemote) {
      options.add(
        TrackOption(
          label: AppLocalizations.of(context).downloadSubtitlesLabel,
          subtitle: AppLocalizations.of(context).searchOpenSubtitlesPlugin,
        ),
      );
    }
    final result = await TrackSelectorDialog.show(
      context,
      title: AppLocalizations.of(context).subtitleTrack,
      options: options,
      selectedIndex: currentIdx >= 0 ? currentIdx : 0,
    );
    if (!context.mounted) return;
    if (result != null) {
      if (downloadOptionIndex != null && result == downloadOptionIndex) {
        await _downloadRemoteSubtitles(context, item, streams, audioStreams);
        return;
      }
      final streamIndex = mapSubtitleResultToStreamIndex(
        result,
        displayStreams,
      );
      if (streamIndex != null) {
        _selectedSubtitleIndex = streamIndex;
        notifyListeners();
        if (item.type == 'Episode' && item.seriesId != null) {
          final pref = createSeriesTrackPreferenceFromStream(
            streams: streams,
            selectedIndex: streamIndex,
          );
          await prefs.setSeriesSubtitlePreference(item.seriesId!, pref);
        }
      }
    }
  }

  void _showVersionSelector(
    BuildContext context,
    List<Map<String, dynamic>> sources,
  ) async {
    final currentIdx = host.selectedMediaSourceId != null
        ? sources.indexWhere((s) => s['Id'] == host.selectedMediaSourceId)
        : 0;
    final result = await TrackSelectorDialog.show(
      context,
      title: AppLocalizations.of(context).selectVersion,
      options: sources.asMap().entries.map((entry) {
        final s = entry.value;
        final name =
            s['Name'] as String? ??
            AppLocalizations.of(context).versionNumber(entry.key + 1);
        final subtitle = versionSummary(s).join(' | ');
        return TrackOption(
          label: name,
          subtitle: subtitle.isNotEmpty ? subtitle : null,
          labelMaxLines: null,
          // On a phone the line can run past one row, and the size at its
          // end is what tells versions apart.
          subtitleMaxLines: 2,
        );
      }).toList(),
      selectedIndex: currentIdx >= 0 ? currentIdx : 0,
    );
    if (result != null && result < sources.length) {
      final id = sources[result]['Id']?.toString();
      viewModel.pickedMediaSourceId = id;
      host.onSelectedMediaSourceChanged(id);
    }
  }

  /// The arrangement is the user's own, and it can't speak for what this
  /// device allows, which is what isOffered is for. Kids Mode hands the
  /// screen to someone else entirely, so it offers its own fixed set rather
  /// than whatever the parent switched off for themselves.
  bool Function(DetailButton) _buttonVisibility() {
    final prefs = GetIt.instance<UserPreferences>();
    final hidden = prefs.get(UserPreferences.kidsModeEnabled)
        ? const <String>{}
        : detailButtonLayout.hidden(prefs);
    return (button) =>
        button.isOffered && (!button.canHide || !hidden.contains(button.id));
  }

  /// The audio, subtitle and version pickers with what each is set to, for a
  /// style that draws them away from the button row. A picker with nothing to
  /// choose between is left out, the same as its button would be.
  List<DetailTrackChoice> trackChoices(AppLocalizations l10n) {
    final item = viewModel.item;
    if (item == null || viewModel.isSeerrOnly) return const [];
    const videoTypes = {'Movie', 'Episode', 'Video', 'MusicVideo'};
    if (!videoTypes.contains(item.type)) return const [];

    final source = selectedMediaSourceForItem(
      item,
      host.selectedMediaSourceId,
    );
    final streams = _streamsForTrackSelectors(item, source);
    final audio = streams.where((s) => s['Type'] == 'Audio').toList();
    final subtitles = streams.where((s) => s['Type'] == 'Subtitle').toList();
    final shows = _buttonVisibility();
    String nameOf(Map<String, dynamic> stream) =>
        stream['DisplayTitle'] as String? ??
        stream['Language'] as String? ??
        l10n.unknown;
    Map<String, dynamic>? byIndex(List<Map<String, dynamic>> list, int? i) {
      for (final s in list) {
        if (s['Index'] == i) return s;
      }
      return null;
    }

    final choices = <DetailTrackChoice>[];
    if (audio.length > 1 && shows(DetailButton.audio)) {
      final current =
          byIndex(audio, _effectiveAudioStreamIndex(audio)) ?? audio.first;
      choices.add(DetailTrackChoice(DetailButton.audio, nameOf(current)));
    }
    if ((subtitles.isNotEmpty || _canDownloadRemoteSubtitles(item)) &&
        shows(DetailButton.subtitles)) {
      final current = byIndex(
        subtitles,
        _effectiveSubtitleStreamIndex(subtitles, audio),
      );
      choices.add(
        DetailTrackChoice(
          DetailButton.subtitles,
          current == null ? l10n.none : nameOf(current),
        ),
      );
    }
    if (item.mediaSources.length > 1 && shows(DetailButton.version)) {
      final current = source ?? item.mediaSources.first;
      choices.add(
        DetailTrackChoice(
          DetailButton.version,
          current['Name'] as String? ?? l10n.versionNumber(1),
        ),
      );
    }
    return choices;
  }

  String? _copiesSought;

  /// Asks the other servers for this title, so its page can switch to another
  /// server's copy. A merged card only carries the copies its row fetched, so
  /// the servers it didn't bring are still asked.
  /// Waits for the full item when the card had no provider ids to match on.
  void _maybeFindCopies() {
    final item = viewModel.item;
    if (item == null ||
        !MultiServerRepository.mergesLibraries ||
        viewModel.isSeerrOnly ||
        _copiesSought == _itemKey(item) ||
        titleMatchKeys(item).isEmpty) {
      return;
    }
    _copiesSought = _itemKey(item);
    final knownServers = {
      for (final copy in openedCopiesOf(item.serverId, item.id)) copy.serverId,
    };
    final repository = GetIt.instance<MultiServerRepository>();
    repository.findCopiesOf(item, exceptServerIds: knownServers).then((found) {
      if (!host.mounted) return;
      final known = openedCopiesOf(item.serverId, item.id);
      final seen = <String>{};
      final copies = [
        for (final copy in [...known, ...found])
          if (seen.add(_itemKey(copy))) copy,
      ];
      if (copies.length == known.length ||
          copies.map((copy) => copy.serverId).toSet().length < 2) {
        return;
      }
      rememberOpenedCopies(copies);
      notifyListeners();
    });
  }

  /// Lists the servers holding [copies] of [item]'s title, and opens the
  /// picked one's copy in place of this page.
  Future<void> _switchServer(
    BuildContext context,
    AggregatedItem item,
    List<AggregatedItem> copies,
  ) async {
    final picked = await pickCopy(context, copies, current: item);
    if (picked == null || !context.mounted) return;
    if (picked.serverId == item.serverId && picked.id == item.id) return;
    // Quick Look's full page stays the full page. The season and library the
    // page was reached through belong to the old server, so they are dropped.
    var full = false;
    try {
      full = GoRouterState.of(context).uri.queryParameters['full'] == 'true';
    } catch (_) {}
    context.pushReplacement(
      Destinations.item(picked.id, serverId: picked.serverId, full: full),
    );
  }

  /// Opens the picker a [trackChoices] entry stands for.
  void openTrackPicker(DetailButton kind) {
    final item = viewModel.item;
    if (item == null) return;
    switch (kind) {
      case DetailButton.audio:
        final source = selectedMediaSourceForItem(
          item,
          host.selectedMediaSourceId,
        );
        _showAudioSelector(
          host.context,
          _streamsForTrackSelectors(
            item,
            source,
          ).where((s) => s['Type'] == 'Audio').toList(),
        );
      case DetailButton.subtitles:
        _openSubtitleSelector(host.context, item);
      case DetailButton.version:
        _showVersionSelector(host.context, item.mediaSources);
      default:
        break;
    }
  }
}
