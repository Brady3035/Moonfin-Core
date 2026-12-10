part of '../item_detail_screen.dart';

class _ArtistHeader extends StatelessWidget {
  final AggregatedItem item;
  final ImageApi imageApi;

  const _ArtistHeader({required this.item, required this.imageApi});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMobile = _isCompact(context);
    final safeTop = MediaQuery.of(context).padding.top;
    String? imageUrl;
    if (item.primaryImageTag != null) {
      imageUrl = imageApi.getPrimaryImageUrl(
        item.id,
        maxHeight: 400,
        tag: item.primaryImageTag,
      );
    }

    final avatarRadius = isMobile ? 60.0 : 80.0;
    final avatar = CircleAvatar(
      radius: avatarRadius,
      backgroundColor: Colors.white.withValues(alpha: 0.1),
      backgroundImage: imageUrl != null
          ? offlineAwareImageProvider(imageUrl)
          : null,
      child: imageUrl == null
          ? AdaptiveIcon(
              Icons.music_note,
              color: Colors.white54,
              size: isMobile ? 48 : 64,
            )
          : null,
    );

    final info = Column(
      crossAxisAlignment: isMobile
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        if (!isMobile) const SizedBox(height: 16),
        Text(
          item.name,
          style:
              (isMobile
                      ? theme.textTheme.headlineSmall
                      : theme.textTheme.headlineLarge)
                  ?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    shadows: _textShadows,
                  ),
          textAlign: isMobile ? TextAlign.center : TextAlign.start,
        ),
        if (item.genres.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            item.genres.join(' \u2022 '),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.7),
              shadows: _textShadows,
            ),
          ),
        ],
      ],
    );

    return Padding(
      padding: EdgeInsets.only(top: safeTop + (isMobile ? 60 : 80)),
      child: isMobile
          ? Column(children: [avatar, const SizedBox(height: 16), info])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                avatar,
                const SizedBox(width: 32),
                Expanded(child: info),
              ],
            ),
    );
  }
}

class _AlbumHeader extends StatelessWidget {
  final AggregatedItem item;
  final ImageApi imageApi;
  final bool isAudiobook;
  final VoidCallback? onRenameRequested;

  const _AlbumHeader({
    required this.item,
    required this.imageApi,
    this.isAudiobook = false,
    this.onRenameRequested,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMobile = _isCompact(context);
    final safeTop = MediaQuery.of(context).padding.top;
    final desktopScale = _desktopUiScale();
    final albumSize = isMobile ? 150.0 : 200.0 * desktopScale;

    final albumArt = ClipRRect(
      borderRadius: AppRadius.circular(8),
      child: item.primaryImageTag != null
          ? OfflineAwareImage(
              imageUrl: imageApi.getPrimaryImageUrl(
                item.id,
                maxHeight: 400,
                tag: item.primaryImageTag,
              ),
              width: albumSize,
              height: albumSize,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => _albumPlaceholder(albumSize),
            )
          : _albumPlaceholder(albumSize),
    );

    final info = Column(
      crossAxisAlignment: isMobile
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        if (!isMobile) const SizedBox(height: 16),
        GestureDetector(
          onTap: onRenameRequested,
          child: Text(
            item.name,
            style:
                (isMobile
                        ? theme.textTheme.headlineSmall
                        : theme.textTheme.headlineLarge)
                    ?.copyWith(
                      color: onRenameRequested != null
                          ? AppColorScheme.accent
                          : Colors.white,
                      fontWeight: FontWeight.bold,
                      shadows: _textShadows,
                    ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: isMobile ? TextAlign.center : TextAlign.start,
          ),
        ),
        if (item.albumArtist != null) ...[
          const SizedBox(height: 4),
          GestureDetector(
            onTap: () {
              final artistId = item.albumArtists.isNotEmpty
                  ? item.albumArtists.first['Id']?.toString()
                  : null;
              if (artistId != null) {
                context.push(
                  Destinations.item(artistId, serverId: item.serverId),
                );
              }
            },
            child: Text(
              item.albumArtist!,
              style: theme.textTheme.titleMedium?.copyWith(
                color: AppColorScheme.accent,
                shadows: _textShadows,
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        _AlbumMeta(item: item, isAudiobook: isAudiobook),
      ],
    );

    return Padding(
      padding: EdgeInsets.only(top: safeTop + (isMobile ? 60 : 80)),
      child: isMobile
          ? Column(children: [albumArt, const SizedBox(height: 16), info])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                albumArt,
                const SizedBox(width: 32),
                Expanded(child: info),
              ],
            ),
    );
  }

  Widget _albumPlaceholder(double size) {
    return Container(
      width: size,
      height: size,
      color: Colors.white.withValues(alpha: 0.1),
      child: const AdaptiveIcon(Icons.album, color: Colors.white24, size: 64),
    );
  }
}

class _AlbumMeta extends StatelessWidget {
  final AggregatedItem item;
  final bool isAudiobook;

  const _AlbumMeta({required this.item, this.isAudiobook = false});

  @override
  Widget build(BuildContext context) {
    final parts = <String>[];
    if (item.productionYear != null) parts.add(item.productionYear.toString());
    final songCount = item.childCount ?? item.recursiveItemCount;
    if (songCount != null) {
      parts.add(
        isAudiobook
            ? AppLocalizations.of(context).chapterCount(songCount)
            : AppLocalizations.of(context).trackCount(songCount),
      );
    }
    if (item.genres.isNotEmpty) {
      final genresList = item.type == 'Playlist'
          ? item.genres
          : item.genres.take(2);
      parts.add(genresList.join(', '));
    }
    if (parts.isEmpty) return const SizedBox.shrink();
    return Text(
      parts.join(' \u2022 '),
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: Colors.white.withValues(alpha: 0.7),
        shadows: _textShadows,
      ),
    );
  }
}

class _AlbumActions extends StatelessWidget {
  final AggregatedItem item;
  final List<AggregatedItem> tracks;
  final FocusNode? playFocusNode;
  final bool autofocusPlay;
  final VoidCallback? onPlayDown;
  final bool showAddToPlaylist;
  final VoidCallback? onDownloadAll;
  final VoidCallback? onDeleteDownloaded;
  final VoidCallback? onDeletePlaylist;

  const _AlbumActions({
    required this.item,
    required this.tracks,
    this.playFocusNode,
    this.autofocusPlay = false,
    this.onPlayDown,
    this.showAddToPlaylist = true,
    this.onDownloadAll,
    this.onDeleteDownloaded,
    this.onDeletePlaylist,
  });

  void _playAndOpen(
    BuildContext context,
    PlaybackManager manager,
    List<AggregatedItem> queue,
  ) {
    final isAudioQueue = queue.every(_isAudioItem);
    unawaited(() async {
      try {
        await launchPlayerWhilePreparing(
          context,
          manager: manager,
          destination: isAudioQueue
              ? Destinations.audioPlayer
              : Destinations.videoPlayer,
          startPlayback: (launchSession) async {
            await runPlaybackStart(
              launchSession,
              () => manager.playItems(queue),
            );
            return true;
          },
        );
      } catch (_) {
        return;
      }
    }());
  }

  bool _isAudioItem(AggregatedItem item) {
    final mediaType = item.rawData['MediaType'] as String?;
    return item.type == 'Audio' ||
        item.type == 'AudioBook' ||
        mediaType == 'Audio';
  }

  @override
  Widget build(BuildContext context) {
    final manager = GetIt.instance<PlaybackManager>();
    final offlineRepo = GetIt.instance<OfflineRepository>();
    final trackIds = tracks.map((track) => track.id).toSet();
    if (trackIds.isEmpty) {
      return _buildActions(context, manager, false);
    }

    return StreamBuilder<List<DownloadedItem>>(
      stream: offlineRepo.watchItems(),
      builder: (context, snapshot) {
        final hasDownloadedTracks =
            snapshot.data?.any(
              (row) =>
                  row.downloadStatus == 2 &&
                  row.localFilePath != null &&
                  trackIds.contains(row.itemId),
            ) ??
            false;
        return _buildActions(context, manager, hasDownloadedTracks);
      },
    );
  }

  Widget _buildActions(
    BuildContext context,
    PlaybackManager manager,
    bool hasDownloadedTracks,
  ) {
    final l10n = AppLocalizations.of(context);
    final hasPlay = tracks.isNotEmpty;
    final rawButtons = <_DetailActionButton>[
      if (hasPlay) ...[
        _DetailActionButton(
          label: l10n.play,
          icon: Icons.play_arrow,
          focusNode: playFocusNode,
          autofocus: autofocusPlay,
          onArrowDown: onPlayDown,
          onPressed: () {
            if (tracks.isEmpty) return;
            _playAndOpen(context, manager, tracks);
          },
        ),
        if (tracks.length > 1)
          _DetailActionButton(
            label: l10n.shuffle,
            icon: Icons.shuffle,
            onArrowDown: onPlayDown,
            onPressed: () {
              if (tracks.isEmpty) return;
              final shuffled = List<AggregatedItem>.from(tracks)..shuffle();
              _playAndOpen(context, manager, shuffled);
            },
          ),
      ],
      if (onDownloadAll != null && hasPlay)
        _DetailActionButton(
          label: l10n.download,
          icon: Icons.download_for_offline,
          onArrowDown: onPlayDown,
          onPressed: onDownloadAll!,
        ),
      if (onDeleteDownloaded != null && hasDownloadedTracks)
        _DetailActionButton(
          label: l10n.deleteDownloaded,
          icon: Icons.delete_sweep,
          onArrowDown: onPlayDown,
          onPressed: onDeleteDownloaded!,
        ),
      if (onDeletePlaylist != null)
        _DetailActionButton(
          label: l10n.delete,
          icon: Icons.delete_outline,
          onArrowDown: onPlayDown,
          onPressed: onDeletePlaylist!,
        ),
      if (showAddToPlaylist)
        _DetailActionButton(
          label: l10n.playlist,
          icon: Icons.playlist_add,
          onArrowDown: onPlayDown,
          onPressed: () => AddToPlaylistDialog.show(
            context,
            itemIds: [item.id],
            serverId: item.serverId,
          ),
        ),
    ];

    if (!hasPlay && rawButtons.isNotEmpty) {
      final first = rawButtons.first;
      rawButtons[0] = _DetailActionButton(
        label: first.label,
        icon: first.icon,
        iconBuilder: first.iconBuilder,
        onPressed: first.onPressed,
        onLongPress: first.onLongPress,
        onFocused: first.onFocused,
        onArrowUp: first.onArrowUp,
        onArrowDown: first.onArrowDown,
        onArrowLeft: first.onArrowLeft,
        onArrowRight: first.onArrowRight,
        isActive: first.isActive,
        activeColor: first.activeColor,
        neonAccentColor: first.neonAccentColor,
        focusNode: playFocusNode,
        autofocus: autofocusPlay,
        suppressAutoScrollToTop: first.suppressAutoScrollToTop,
      );
    }

    final processedButtons = <Widget>[];
    for (var i = 0; i < rawButtons.length; i++) {
      final btn = rawButtons[i];
      processedButtons.add(
        _DetailActionButton(
          label: btn.label,
          icon: btn.icon,
          onPressed: btn.onPressed,
          onLongPress: btn.onLongPress,
          onFocused: btn.onFocused,
          onArrowUp: () {},
          onArrowDown: btn.onArrowDown,
          onArrowLeft: i == 0 ? () {} : btn.onArrowLeft,
          onArrowRight: i == rawButtons.length - 1 ? () {} : btn.onArrowRight,
          isActive: btn.isActive,
          activeColor: btn.activeColor,
          neonAccentColor: btn.neonAccentColor,
          focusNode: btn.focusNode,
          autofocus: btn.autofocus,
          suppressAutoScrollToTop: btn.suppressAutoScrollToTop,
        ),
      );
    }

    return Center(
      child: Wrap(
        spacing: 8,
        runSpacing: 12,
        alignment: WrapAlignment.center,
        children: processedButtons,
      ),
    );
  }
}

class _AlbumsRow extends StatelessWidget {
  final List<AggregatedItem> albums;
  final ImageApi imageApi;
  final UserPreferences prefs;
  final ScrollController? scrollController;
  final FocusNode? firstItemFocusNode;
  final KeyEventResult Function(int index, KeyEvent event)? onItemKeyEvent;
  final void Function(AggregatedItem item)? onItemLongPress;

  const _AlbumsRow({
    required this.albums,
    required this.imageApi,
    required this.prefs,
    this.scrollController,
    this.firstItemFocusNode,
    this.onItemKeyEvent,
    this.onItemLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final watchedBehavior = prefs.get(UserPreferences.watchedIndicatorBehavior);
    final cardExpansion = prefs.get(UserPreferences.cardFocusExpansion);
    final isMobile = _isCompact(context);
    final desktopScale = _desktopUiScale(prefs: prefs);
    final cardWidth = isMobile ? 120.0 : 150.0 * desktopScale;

    return SizedBox(
      height: _kDetailRowTopInset + (isMobile ? 180 : 220 * desktopScale),
      child: ListView.separated(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.only(top: _kDetailRowTopInset),
        itemCount: albums.length,
        separatorBuilder: (_, _) =>
            SizedBox(width: isMobile ? 8 : 12 * desktopScale),
        itemBuilder: (context, index) {
          final album = albums[index];
          return MediaCard(
            title: album.name,
            subtitle: album.productionYear?.toString(),
            imageUrl: album.primaryImageTag != null
                ? imageApi.getPrimaryImageUrl(
                    album.id,
                    maxHeight: isMobile ? 240 : (300 * desktopScale).round(),
                    tag: album.primaryImageTag,
                  )
                : null,
            width: cardWidth,
            aspectRatio: 1.0,
            focusColor: Color(prefs.get(UserPreferences.focusColor).colorValue),
            cardFocusExpansion: cardExpansion,
            watchedBehavior: watchedBehavior,
            itemType: album.type,
            focusNode: index == 0 ? firstItemFocusNode : null,
            onKeyEvent: onItemKeyEvent == null
                ? null
                : (_, event) => onItemKeyEvent!(index, event),
            onLongPress: onItemLongPress != null
                ? () => onItemLongPress!(album)
                : null,
            onTap: () => context.push(
              Destinations.item(album.id, serverId: album.serverId),
            ),
          );
        },
      ),
    );
  }
}
