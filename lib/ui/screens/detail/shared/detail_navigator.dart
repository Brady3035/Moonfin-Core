import 'package:flutter/widgets.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:server_core/server_core.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/services/media_server_client_factory.dart';
import '../../../navigation/destinations.dart';

/// Shared navigation helpers used across all detail screen styles.
abstract final class DetailNavigator {
  static final RegExp _tmdbPrefix = RegExp(r'^tmdb:(?:movie:|tv:)?');

  static String _seerrTargetId(AggregatedItem item) {
    final tmdbId = item.tmdbId;
    if (tmdbId != null && tmdbId.isNotEmpty) return tmdbId;
    return item.id.replaceAll(_tmdbPrefix, '');
  }

  static String _seerrMediaType(AggregatedItem item) =>
      item.seerrMediaType ??
      (item.type == 'Series' ||
              item.type == 'Season' ||
              item.type == 'Episode' ||
              item.type == 'tv'
          ? 'tv'
          : 'movie');

  /// Opens [item] on its detail screen, routing Seerr-only items to Seerr
  /// media details and local server items to [Destinations.item].
  static void openItem(
    BuildContext context,
    AggregatedItem item, {
    bool replace = false,
    bool full = false,
    String? seasonContext,
    Object? extra,
  }) {
    if (item.serverId == 'seerr') {
      openSeerrMedia(
        context,
        _seerrTargetId(item),
        mediaType: _seerrMediaType(item),
        title: item.name,
        replace: replace,
      );
      return;
    }
    openItemById(
      context,
      item.id,
      serverId: item.serverId,
      replace: replace,
      full: full,
      seasonContext: seasonContext,
      extra: extra,
    );
  }

  /// Opens an item by [itemId] on its detail screen.
  static void openItemById(
    BuildContext context,
    String itemId, {
    String? serverId,
    bool replace = false,
    bool full = false,
    String? seasonContext,
    Object? extra,
  }) {
    final location = Destinations.item(
      itemId,
      serverId: serverId,
      full: full,
      seasonContext: seasonContext,
    );
    if (replace) {
      context.pushReplacement(location, extra: extra);
    } else {
      context.push(location, extra: extra);
    }
  }

  /// Opens [item] on its detail screen or photo viewer, routing Seerr-only
  /// items to Seerr media details.
  static void openItemOrPhoto(
    BuildContext context,
    AggregatedItem item, {
    bool replace = false,
  }) {
    if (item.serverId == 'seerr') {
      openSeerrMedia(
        context,
        _seerrTargetId(item),
        mediaType: _seerrMediaType(item),
        title: item.name,
        replace: replace,
      );
      return;
    }
    final location = Destinations.itemOrPhoto(
      item.id,
      serverId: item.serverId,
      type: item.type,
      channelId: item.channelId,
    );
    if (replace) {
      context.pushReplacement(location);
    } else {
      context.push(location);
    }
  }

  /// Opens a person's detail screen, choosing Seerr person details when
  /// [isSeerrOnly] is true and local server person details otherwise.
  static void openPerson(
    BuildContext context,
    String personId, {
    required bool isSeerrOnly,
    String? serverId,
  }) {
    if (isSeerrOnly) {
      openSeerrPerson(context, personId);
    } else {
      openItemById(context, personId, serverId: serverId);
    }
  }

  /// Opens a Seerr media detail screen for [mediaId] and [mediaType].
  static void openSeerrMedia(
    BuildContext context,
    String mediaId, {
    required String mediaType,
    String? title,
    bool replace = false,
  }) {
    final location = Destinations.seerrMedia(
      mediaId,
      mediaType: mediaType,
      title: title,
    );
    if (replace) {
      context.pushReplacement(location);
    } else {
      context.push(location);
    }
  }

  /// Opens a Seerr person detail screen for [personId].
  static void openSeerrPerson(BuildContext context, String personId) {
    context.push(Destinations.seerrPerson(personId));
  }

  /// Opens a studio browse screen for [name].
  static void openStudio(
    BuildContext context,
    String name, {
    String? serverId,
  }) {
    context.push(Destinations.studio(name, serverId: serverId));
  }

  /// Opens requests for [item] (a person). Silo's requests have no people, so
  /// there the person's name is searched instead.
  static void openRequestsForPerson(BuildContext context, AggregatedItem item) {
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
}
