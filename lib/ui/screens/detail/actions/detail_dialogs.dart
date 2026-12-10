part of 'detail_action_controller.dart';

const _destructiveRed = Color(0xFFD32F2F);
const _destructiveRedDim = Color(0xFFB71C1C);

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
void deleteItemInBackground(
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
Future<bool?> confirmSharedRecordingDelete(
  BuildContext context,
  AggregatedItem item,
) async {
  if (item.isFolder || item.type == 'Playlist') return null;
  if (!ownersCoverServer(item.serverId)) return null;
  final others = await freshOtherOwners(OwnedKind.item, item.id);
  if (others.isEmpty || !context.mounted) return null;
  return confirmSharedDelete(context, others);
}

Future<bool> showDeleteConfirmationDialog(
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

mixin _DetailDialogs on _DetailActionCore {
  PersonalRatingStyle personalRatingStyle() {
    final style = GetIt.instance<UserPreferences>().get(
      UserPreferences.personalRatingStyle,
    );
    return viewModel.supportsNumericUserRatings
        ? style
        : PersonalRatingStyle.thumbs;
  }

  int personalRatingIntervals() =>
      personalRatingStyle() != PersonalRatingStyle.thumbs &&
          viewModel.supportsFractionalRatings
      ? GetIt.instance<UserPreferences>().get(
          UserPreferences.personalRatingIntervals,
        )
      : defaultPersonalRatingIntervals;

  bool? displayRatingLikes(AggregatedItem item) =>
      item.personalRatingLikes ??
      (item.personalRating == null
          ? null
          : item.personalRating! >= AggregatedItem.likedRatingThreshold);

  String personalRatingActionLabel(
    AppLocalizations l10n,
    AggregatedItem item,
  ) {
    final rating = item.personalRating;
    switch (personalRatingStyle()) {
      case PersonalRatingStyle.thumbs:
        // A thumb rating only stores Likes on the server, so the numeric
        // rating alone can't say whether this item was rated.
        final likes = displayRatingLikes(item);
        if (likes == null) return l10n.rate;
        return likes ? l10n.like : l10n.dislike;
      case PersonalRatingStyle.stars:
        if (rating == null) return l10n.rate;
        return formatPersonalStarActionLabel(
          rating,
          personalRatingIntervals(),
          l10n.personalRatingOutOfFive('0'),
        );
      case PersonalRatingStyle.numeric:
        return rating == null ? l10n.rate : l10n.personalRatingRated;
    }
  }

  Future<void> showPersonalRatingDialog(BuildContext context) {
    final item = viewModel.item;
    if (item == null) return Future.value();
    return PersonalRatingDialog.show(
      context,
      style: personalRatingStyle(),
      intervals: personalRatingIntervals(),
      rating: item.personalRating,
      likes: displayRatingLikes(item),
      onSetThumbRating: viewModel.setThumbRating,
      onSetNumericRating: viewModel.setNumericRating,
      onClearRating: viewModel.clearRating,
    );
  }

  Set<DetailAdminAction> adminActionsFor(AggregatedItem item) =>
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

  void showAdminDialog(BuildContext context, AggregatedItem item) {
    final l10n = AppLocalizations.of(context);
    final actions = adminActionsFor(item);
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
        await confirmSharedRecordingDelete(context, item) ??
        (context.mounted
            ? await showDeleteConfirmationDialog(
                context,
                title: l10n.deleteItem,
                message: l10n.deleteConfirmMessage(item.name),
              )
            : false);
    if (!confirmed) return;

    appRouter.go(Destinations.home);
    deleteItemInBackground(viewModel, isPlaylist: false);
  }
}
