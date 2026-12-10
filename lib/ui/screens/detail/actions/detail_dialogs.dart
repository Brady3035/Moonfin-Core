part of '../item_detail_screen.dart';

mixin _DetailDialogs on _DetailActionCore {
  PersonalRatingStyle _personalRatingStyle() {
    final style = GetIt.instance<UserPreferences>().get(
      UserPreferences.personalRatingStyle,
    );
    return viewModel.supportsNumericUserRatings
        ? style
        : PersonalRatingStyle.thumbs;
  }

  int _personalRatingIntervals() =>
      _personalRatingStyle() != PersonalRatingStyle.thumbs &&
          viewModel.supportsFractionalRatings
      ? GetIt.instance<UserPreferences>().get(
          UserPreferences.personalRatingIntervals,
        )
      : defaultPersonalRatingIntervals;

  bool? _displayRatingLikes(AggregatedItem item) =>
      item.personalRatingLikes ??
      (item.personalRating == null
          ? null
          : item.personalRating! >= AggregatedItem.likedRatingThreshold);

  String _personalRatingActionLabel(
    AppLocalizations l10n,
    AggregatedItem item,
  ) {
    final rating = item.personalRating;
    switch (_personalRatingStyle()) {
      case PersonalRatingStyle.thumbs:
        // A thumb rating only stores Likes on the server, so the numeric
        // rating alone can't say whether this item was rated.
        final likes = _displayRatingLikes(item);
        if (likes == null) return l10n.rate;
        return likes ? l10n.like : l10n.dislike;
      case PersonalRatingStyle.stars:
        if (rating == null) return l10n.rate;
        return formatPersonalStarActionLabel(
          rating,
          _personalRatingIntervals(),
          l10n.personalRatingOutOfFive('0'),
        );
      case PersonalRatingStyle.numeric:
        return rating == null ? l10n.rate : l10n.personalRatingRated;
    }
  }

  Future<void> _showPersonalRatingDialog(BuildContext context) {
    final item = viewModel.item;
    if (item == null) return Future.value();
    return PersonalRatingDialog.show(
      context,
      style: _personalRatingStyle(),
      intervals: _personalRatingIntervals(),
      rating: item.personalRating,
      likes: _displayRatingLikes(item),
      onSetThumbRating: viewModel.setThumbRating,
      onSetNumericRating: viewModel.setNumericRating,
      onClearRating: viewModel.clearRating,
    );
  }

  Set<DetailAdminAction> _adminActionsFor(AggregatedItem item) =>
      detailAdminActions(
        isAdministrator:
            GetIt.instance<UserRepository>().currentUser?.isAdministrator ??
            false,
        isTV: PlatformDetection.isTV,
        itemType: item.type,
        canDelete: item.canDelete,
        adminPanel: adminServerSupported(),
      );

  void _afterIdentify(String? identified, AggregatedItem item) {
    if (identified == null || !host.mounted) return;
    if (identified == item.id) {
      viewModel.load();
    } else {
      // The match gave the item a new id, and the old one is gone.
      host.context.pushReplacement(
        Destinations.item(identified, serverId: item.serverId),
      );
    }
  }

  void _showAdminDialog(BuildContext context, AggregatedItem item) {
    final l10n = AppLocalizations.of(context);
    final actions = _adminActionsFor(item);
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E24),
          title: Text(
            l10n.adminControls,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (actions.contains(DetailAdminAction.identify))
                Focus(
                  onKeyEvent: (_, event) {
                    if (isActivateKey(event)) {
                      Navigator.of(dialogCtx).pop();
                      IdentifyDialog.show(
                        context,
                        itemId: item.id,
                        itemType: item.type,
                        itemName: item.name,
                        itemYear: item.productionYear,
                      ).then((identified) => _afterIdentify(identified, item));
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: Builder(
                    builder: (buttonCtx) {
                      final hasFocus = Focus.of(buttonCtx).hasFocus;
                      return InkWell(
                        onTap: () async {
                          Navigator.of(dialogCtx).pop();
                          final identified = await IdentifyDialog.show(
                            context,
                            itemId: item.id,
                            itemType: item.type,
                            itemName: item.name,
                            itemYear: item.productionYear,
                          );
                          _afterIdentify(identified, item);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 16,
                          ),
                          decoration: BoxDecoration(
                            color: hasFocus
                                ? Colors.white12
                                : Colors.transparent,
                            borderRadius: AppRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.search, color: Colors.white70),
                              const SizedBox(width: 12),
                              Text(
                                l10n.adminMetadataIdentify,
                                style: const TextStyle(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              if (actions.contains(DetailAdminAction.editMetadata))
                Focus(
                  onKeyEvent: (_, event) {
                    if (isActivateKey(event)) {
                      Navigator.of(dialogCtx).pop();
                      context.push(Destinations.adminMetadata(item.id));
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: Builder(
                    builder: (buttonCtx) {
                      final hasFocus = Focus.of(buttonCtx).hasFocus;
                      return InkWell(
                        onTap: () {
                          Navigator.of(dialogCtx).pop();
                          context.push(Destinations.adminMetadata(item.id));
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 16,
                          ),
                          decoration: BoxDecoration(
                            color: hasFocus
                                ? Colors.white12
                                : Colors.transparent,
                            borderRadius: AppRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.edit_note,
                                color: Colors.white70,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                l10n.editMetadata,
                                style: const TextStyle(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              if (actions.contains(DetailAdminAction.changeArtwork))
                Focus(
                  onKeyEvent: (_, event) {
                    if (isActivateKey(event)) {
                      Navigator.of(dialogCtx).pop();
                      ChangeArtworkDialog.show(context, item: item).then((
                        changed,
                      ) {
                        if (changed == true) {
                          viewModel.load();
                        }
                      });
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: Builder(
                    builder: (buttonCtx) {
                      final hasFocus = Focus.of(buttonCtx).hasFocus;
                      return InkWell(
                        onTap: () async {
                          Navigator.of(dialogCtx).pop();
                          final changed = await ChangeArtworkDialog.show(
                            context,
                            item: item,
                          );
                          if (changed == true) {
                            viewModel.load();
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 16,
                          ),
                          decoration: BoxDecoration(
                            color: hasFocus ? Colors.white12 : Colors.transparent,
                            borderRadius: AppRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.image, color: Colors.white70),
                              const SizedBox(width: 12),
                              Text(
                                l10n.changeArtwork,
                                style: const TextStyle(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              if (actions.contains(DetailAdminAction.delete))
                Focus(
                  onKeyEvent: (_, event) {
                    if (isActivateKey(event)) {
                      Navigator.of(dialogCtx).pop();
                      _confirmDeleteItem(context, item);
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: Builder(
                    builder: (buttonCtx) {
                      final hasFocus = Focus.of(buttonCtx).hasFocus;
                      return InkWell(
                        onTap: () {
                          Navigator.of(dialogCtx).pop();
                          _confirmDeleteItem(context, item);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 16,
                          ),
                          decoration: BoxDecoration(
                            color: hasFocus
                                ? Colors.white12
                                : Colors.transparent,
                            borderRadius: AppRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.delete_forever,
                                color: Colors.redAccent,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                l10n.delete,
                                style: const TextStyle(color: Colors.redAccent),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmDeleteItem(
    BuildContext context,
    AggregatedItem item,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed =
        await _confirmSharedRecordingDelete(context, item) ??
        (context.mounted
            ? await _showDeleteConfirmationDialog(
                context,
                title: l10n.deleteItem,
                message: l10n.deleteConfirmMessage(item.name),
              )
            : false);
    if (!confirmed) return;

    appRouter.go(Destinations.home);
    _deleteItemInBackground(viewModel, isPlaylist: false);
  }
}
