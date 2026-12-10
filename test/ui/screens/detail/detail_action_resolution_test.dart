// Pins which actions the detail action row offers for each item type and
// state, in order, with label, icon, primary and active flags, so moving the
// row's logic out of DetailActionBarState can't change them unnoticed.
// Also pins the download action's label in each download state, as the
// overflow menu builds it.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:moonfin/auth/models/user.dart';
import 'package:moonfin/auth/repositories/session_repository.dart';
import 'package:moonfin/auth/repositories/user_repository.dart';
import 'package:moonfin/data/database/offline_database.dart';
import 'package:moonfin/data/models/aggregated_item.dart';
import 'package:moonfin/data/repositories/item_mutation_repository.dart';
import 'package:moonfin/data/repositories/mdblist_repository.dart';
import 'package:moonfin/data/repositories/offline_repository.dart';
import 'package:moonfin/data/repositories/tmdb_repository.dart';
import 'package:moonfin/data/services/download_service.dart';
import 'package:moonfin/data/services/media_server_client_factory.dart';
import 'package:moonfin/data/services/plugin_sync_service.dart';
import 'package:moonfin/data/services/row_data_source.dart';
import 'package:moonfin/data/viewmodels/item_detail_view_model.dart';
import 'package:moonfin/l10n/app_localizations.dart';
import 'package:moonfin/preference/seerr_preferences.dart';
import 'package:moonfin/preference/user_preferences.dart';
import 'package:moonfin/ui/screens/detail/item_detail_screen.dart';
import 'package:moonfin/ui/theme/app_theme.dart';
import 'package:moonfin/util/platform_detection.dart';
import 'package:moonfin_design/moonfin_design.dart';
import 'package:playback_core/playback_core.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Mock implements MediaServerClient {}

class _UserLibraryApi extends Mock implements UserLibraryApi {}

class _ImageApi extends Mock implements ImageApi {}

class _PluginSync extends Mock implements PluginSyncService {}

class _SessionRepository extends Mock implements SessionRepository {}

class _PlaybackManager extends Mock implements PlaybackManager {}

class _OfflineRepository extends Mock implements OfflineRepository {}

class _QueueService extends Mock implements QueueService {}

class _Downloads extends Mock implements DownloadService {}

class _Users extends Mock implements UserRepository {}

class _Row extends Mock implements DownloadedItem {}

class _ClientFactory extends Mock implements MediaServerClientFactory {}

class _ItemsApi implements ItemsApi {
  _ItemsApi(this.item);

  final Map<String, dynamic> item;

  static const _listCalls = {
    #getAncestors,
    #getLocalTrailers,
    #getIntros,
    #getSpecialFeatures,
    #getAdditionalParts,
    #getMediaSegments,
    #searchRemoteSubtitles,
  };

  @override
  Future<Map<String, dynamic>> getItem(
    String itemId, {
    String? mediaSourceId,
    String? fields,
  }) async => item;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (_listCalls.contains(invocation.memberName)) {
      return Future<List<Map<String, dynamic>>>.value(const []);
    }
    return Future<Map<String, dynamic>>.value({
      'Items': const <Map<String, dynamic>>[],
      'TotalRecordCount': 0,
    });
  }
}

const _video = {
  'MediaType': 'Video',
  'RunTimeTicks': 72000000000,
  'MediaSources': [
    {
      'Id': 'src-1',
      'Name': 'Main',
      'MediaStreams': [
        {'Type': 'Video', 'Index': 0, 'Codec': 'h264'},
        {'Type': 'Audio', 'Index': 1, 'Codec': 'aac', 'Language': 'eng'},
        {'Type': 'Audio', 'Index': 2, 'Codec': 'ac3', 'Language': 'fre'},
        {'Type': 'Subtitle', 'Index': 3, 'Codec': 'srt', 'Language': 'eng'},
      ],
    },
  ],
};

Map<String, dynamic> _userData({int position = 0, bool played = false}) => {
  'UserData': {
    'Played': played,
    'IsFavorite': false,
    'PlaybackPositionTicks': position,
  },
};

/// Item types and states, each with the extra raw fields it needs.
final _cases = <String, Map<String, dynamic>>{
  'Movie unwatched': {'Type': 'Movie', ..._video, ..._userData()},
  'Movie in progress': {
    'Type': 'Movie',
    ..._video,
    ..._userData(position: 18000000000),
  },
  'Movie played': {'Type': 'Movie', ..._video, ..._userData(played: true)},
  'Series': {'Type': 'Series', 'ChildCount': 2, ..._userData()},
  'Season': {
    'Type': 'Season',
    'SeriesId': 'series-1',
    'SeriesName': 'A show',
    ..._userData(),
  },
  'Episode': {
    'Type': 'Episode',
    'SeriesId': 'series-1',
    'SeriesName': 'A show',
    'SeasonId': 'season-1',
    'ParentIndexNumber': 1,
    'IndexNumber': 3,
    ..._video,
    ..._userData(),
  },
  'BoxSet': {'Type': 'BoxSet', 'ChildCount': 3, 'IsFolder': true},
  'MusicAlbum': {
    'Type': 'MusicAlbum',
    'IsFolder': true,
    'AlbumArtist': 'An artist',
    'AlbumArtists': [
      {'Name': 'An artist', 'Id': 'artist-1'},
    ],
  },
  'Audio': {'Type': 'Audio', 'MediaType': 'Audio', 'Album': 'An album'},
  'Book': {'Type': 'Book', 'Path': '/books/a.epub'},
  'Person': {'Type': 'Person'},
  'Playlist': {'Type': 'Playlist', 'IsFolder': true, 'MediaType': 'Video'},
};

/// The row as built, one line per action: label, icon code point, and
/// P(rimary)/A(ctive) flags. Download widgets show by type.
List<String> _actionSignature(WidgetTester tester) {
  final row = find.byType(DetailActionBar);
  final out = <String>[];
  for (final element
      in find
          .descendant(
            of: row,
            matching: find.byWidgetPredicate(
              (w) => const {
                '_DetailActionButton',
                '_DownloadButton',
                '_DeleteDownloadButton',
              }.contains(w.runtimeType.toString()),
            ),
          )
          .evaluate()) {
    final dynamic w = element.widget;
    final type = w.runtimeType.toString();
    if (type != '_DetailActionButton') {
      out.add(type);
      continue;
    }
    final icon = w.icon as IconData?;
    final flags =
        '${(w.isPrimary as bool) ? 'P' : ''}${(w.isActive as bool) ? 'A' : ''}';
    out.add('${w.label}|${icon?.codePoint.toRadixString(16)}|$flags');
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Client client;
  late UserPreferences prefs;

  setUpAll(() {
    registerFallbackValue(const DownloadProgress(itemId: '', fileName: ''));
    registerFallbackValue(
      AggregatedItem(id: '', serverId: '', rawData: const {}),
    );
  });

  setUp(() async {
    await GetIt.instance.reset();
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    client = _Client();
    final userLibrary = _UserLibraryApi();
    when(() => userLibrary.supportsNumericUserRatings).thenReturn(false);

    final plugin = _PluginSync();
    when(() => plugin.seerrAvailable).thenReturn(false);
    when(() => plugin.tmdbPersonLinksAvailable).thenReturn(false);
    GetIt.instance.registerSingleton<PluginSyncService>(plugin);
    GetIt.instance.registerSingleton<UserPreferences>(prefs);
    GetIt.instance.registerSingleton<UserRepository>(UserRepository());
    GetIt.instance.registerSingleton<PlaybackManager>(_PlaybackManager());
    GetIt.instance.registerSingleton<OfflineRepository>(_OfflineRepository());
    when(() => GetIt.instance<PlaybackManager>().queueService)
        .thenReturn(_QueueService());
    when(() => GetIt.instance<OfflineRepository>().getItem(any()))
        .thenAnswer((_) async => null);
    when(() => GetIt.instance<OfflineRepository>().getSeriesEpisodes(any()))
        .thenAnswer((_) async => const []);
    when(() => GetIt.instance<OfflineRepository>().getSeasonEpisodes(any()))
        .thenAnswer((_) async => const []);
    when(() => GetIt.instance<OfflineRepository>().isAvailableOffline(any()))
        .thenAnswer((_) async => false);
    final seerrStore = PreferenceStore();
    await seerrStore.init();
    GetIt.instance.registerSingleton<SeerrPreferences>(
      SeerrPreferences(seerrStore, _SessionRepository()),
    );

    when(() => client.userLibraryApi).thenReturn(userLibrary);
    final imageApi = _ImageApi();
    when(
      () => imageApi.getPrimaryImageUrl(
        any(),
        maxWidth: any(named: 'maxWidth'),
        maxHeight: any(named: 'maxHeight'),
        tag: any(named: 'tag'),
      ),
    ).thenReturn('');
    when(() => client.imageApi).thenReturn(imageApi);
    when(() => client.baseUrl).thenReturn('http://test-server');
    when(() => client.serverType).thenReturn(ServerType.jellyfin);
    GetIt.instance.registerSingleton<MediaServerClient>(client);
    final factory = _ClientFactory();
    when(() => factory.getClientIfExists(any())).thenReturn(client);
    when(() => factory.clientForServerOrActive(any())).thenReturn(client);
    GetIt.instance.registerSingleton<MediaServerClientFactory>(factory);

    PlatformDetection.setTvMode(true);
  });

  tearDown(() async {
    PlatformDetection.setTvMode(false);
    await GetIt.instance.reset();
  });

  Future<ItemDetailViewModel> loadItem(Map<String, dynamic> extra) async {
    final raw = <String, dynamic>{
      'Id': 'item-1',
      'Name': 'An item',
      'ServerId': 'server-1',
      'ProviderIds': const {},
      ...extra,
    };
    when(() => client.itemsApi).thenReturn(_ItemsApi(raw));
    GetIt.instance.registerSingleton<RowDataSource>(RowDataSource(client));
    final vm = ItemDetailViewModel(
      itemId: 'item-1',
      client: client,
      mutations: ItemMutationRepository(client),
      mdbListRepository: MdbListRepository(client, TmdbRepository(client)),
      tmdbRepository: TmdbRepository(client),
    );
    await vm.load();
    return vm;
  }

  Future<void> pumpRow(
    WidgetTester tester,
    ItemDetailViewModel vm, {
    int maxVisible = 99,
    bool overflowAsMenu = false,
    ValueListenable<bool>? showRow,
  }) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(ThemeRegistry.active),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ValueListenableBuilder<bool>(
              valueListenable: showRow ?? ValueNotifier(true),
              builder: (context, show, _) => show
                  ? DetailActionBar(
                      viewModel: vm,
                      itemId: 'item-1',
                      onSelectedMediaSourceChanged: (_) {},
                      style: DetailButtonStyle(
                        overflowMode: overflowAsMenu
                            ? DetailOverflowMode.popupMenu
                            : DetailOverflowMode.inlineExpand,
                      ),
                      maxVisibleButtonsOverride: maxVisible,
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
  }

  // Captured before the action logic moved out of DetailActionButtonsState.
  const expected = <String, List<String>>{
    'Movie unwatched': [
      'Play|e4cb|P',
      'Audio|e0b6|',
      'Subtitles|e619|',
      'Unwatched|e15a|',
      'Favorite|e25b|',
      'Rate|f440|',
      'Add to Playlist|e4d2|',
    ],
    'Movie in progress': [
      'Resume from 30m|e4cb|P',
      'Restart|e531|',
      'Audio|e0b6|',
      'Subtitles|e619|',
      'Unwatched|e15a|',
      'Favorite|e25b|',
      'Rate|f440|',
      'Add to Playlist|e4d2|',
    ],
    'Movie played': [
      'Play|e4cb|P',
      'Audio|e0b6|',
      'Subtitles|e619|',
      'Watched|e159|A',
      'Favorite|e25b|',
      'Rate|f440|',
      'Add to Playlist|e4d2|',
    ],
    'Series': [
      'Replay|e4cb|P',
      'Restart|e531|',
      'Trailer|f1f5|',
      'Unwatched|e15a|',
      'Favorite|e25b|',
      'Rate|f440|',
      'Add to Playlist|e4d2|',
    ],
    'Season': [
      'Resume|e4cb|P',
      'Unwatched|e15a|',
      'Favorite|e25b|',
      'Rate|f440|',
      'Add to Playlist|e4d2|',
      'Go to Series|e687|',
    ],
    'Episode': [
      'Play|e4cb|P',
      'Audio|e0b6|',
      'Subtitles|e619|',
      'Unwatched|e15a|',
      'Favorite|e25b|',
      'Rate|f440|',
      'Add to Playlist|e4d2|',
      'Go to Series|e687|',
    ],
    'BoxSet': [
      'Play|e4cb|P',
      'Shuffle|f0177|',
      'Unwatched|e15a|',
      'Favorite|e25b|',
      'Rate|f440|',
      'Add to Playlist|e4d2|',
    ],
    'MusicAlbum': [
      'Play|e4cb|P',
      'Shuffle|f0177|',
      'Unwatched|e15a|',
      'Favorite|e25b|',
      'Rate|f440|',
      'Add to Playlist|e4d2|',
    ],
    'Audio': [
      'Play|e4cb|P',
      'Unwatched|e15a|',
      'Favorite|e25b|',
      'Rate|f440|',
      'Add to Playlist|e4d2|',
    ],
    'Book': ['Read|e3dd|P', 'Unread|e15a|', 'Favorite|e25b|', 'Rate|f440|'],
    'Person': ['Favorite|e25b|P', 'Display|e683|'],
    'Playlist': [
      'Play|e4cb|P',
      'Shuffle|f0177|',
      'Unwatched|e15a|',
      'Favorite|e25b|',
      'Add to Playlist|e4d2|',
    ],
  };

  for (final MapEntry(key: name, value: extra) in _cases.entries) {
    testWidgets('actions for $name', (tester) async {
      final vm = await loadItem(extra);
      await pumpRow(tester, vm);
      expect(tester.takeException(), isNull);
      expect(_actionSignature(tester), expected[name]);
    });
  }

  // Captured before the move too.
  group('with downloads allowed', () {
    late _Downloads downloads;

    setUp(() async {
      // Downloads show on a desktop, for a user who may download.
      PlatformDetection.setTvMode(false);
      final users = _Users();
      when(() => users.currentUserStream)
          .thenAnswer((_) => const Stream.empty());
      when(() => users.currentUser).thenReturn(
        PrivateUser(
          id: 'me-id',
          name: 'Me',
          serverId: 'server-1',
          accessToken: 't',
          lastUsed: DateTime(2026),
          canDownload: true,
        ),
      );
      await GetIt.instance.unregister<UserRepository>();
      GetIt.instance.registerSingleton<UserRepository>(users);
      downloads = _Downloads();
      when(() => downloads.batchProgressFor(any())).thenReturn(null);
      when(() => downloads.activeDownloads).thenReturn(const {});
      GetIt.instance.registerSingleton<DownloadService>(downloads);
      when(() => GetIt.instance<OfflineRepository>().isAvailableOffline(any()))
          .thenAnswer((_) async => false);
    });

    const expectedWithDownloads = <String, List<String>>{
      'Movie unwatched': [
        'Play|e4cb|P',
        'Audio|e0b6|',
        'Subtitles|e619|',
        'Cast|e144|',
        'Unwatched|e15a|',
        'Favorite|e25b|',
        'Rate|f440|',
        'Add to Playlist|e4d2|',
        '_DownloadButton',
        'Download|e203|',
      ],
      'Series': [
        'Replay|e4cb|P',
        'Restart|e531|',
        'Cast|e144|',
        'Trailer|f1f5|',
        'Unwatched|e15a|',
        'Favorite|e25b|',
        'Rate|f440|',
        'Add to Playlist|e4d2|',
        '_DownloadButton',
        'Download|e203|',
      ],
      'Season': [
        'Resume|e4cb|P',
        'Cast|e144|',
        'Unwatched|e15a|',
        'Favorite|e25b|',
        'Rate|f440|',
        'Add to Playlist|e4d2|',
        '_DownloadButton',
        'Download|e203|',
        'Go to Series|e687|',
      ],
      'Episode': [
        'Play|e4cb|P',
        'Audio|e0b6|',
        'Subtitles|e619|',
        'Cast|e144|',
        'Unwatched|e15a|',
        'Favorite|e25b|',
        'Rate|f440|',
        'Add to Playlist|e4d2|',
        '_DownloadButton',
        'Download|e203|',
        'Go to Series|e687|',
      ],
    };

    for (final name in expectedWithDownloads.keys) {
      testWidgets('actions for $name', (tester) async {
        final vm = await loadItem(_cases[name]!);
        await pumpRow(tester, vm);
        expect(tester.takeException(), isNull);
        expect(_actionSignature(tester), expectedWithDownloads[name]);
      });
    }

    testWidgets('an offline copy shows Downloaded and Delete', (tester) async {
      final row = _Row();
      when(() => row.downloadStatus).thenReturn(2);
      final offline = GetIt.instance<OfflineRepository>();
      when(() => offline.getItem(any())).thenAnswer((_) async => row);
      when(() => offline.isAvailableOffline(any()))
          .thenAnswer((_) async => true);
      when(() => downloads.hasDownloadedFiles(any()))
          .thenAnswer((_) async => true);
      final vm = await loadItem(_cases['Movie unwatched']!);
      await pumpRow(tester, vm);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      expect(_actionSignature(tester), [
        'Play|e4cb|P',
        'Audio|e0b6|',
        'Subtitles|e619|',
        'Cast|e144|',
        'Unwatched|e15a|',
        'Favorite|e25b|',
        'Rate|f440|',
        'Add to Playlist|e4d2|',
        '_DownloadButton',
        'Downloaded|e202|A',
        '_DeleteDownloadButton',
        'Delete Downloaded Files|e1bb|A',
      ]);
    });

    Future<List<String>> menuLabels(WidgetTester tester) async {
      final vm = await loadItem(_cases['Movie unwatched']!);
      await pumpRow(tester, vm, maxVisible: 2, overflowAsMenu: true);
      tester
          .state<DetailActionBarState>(find.byType(DetailActionBar))
          .openOverflowMenu();
      await tester.pumpAndSettle();
      final labels = [
        for (final e
            in find
                .byWidgetPredicate(
                  (w) => w.runtimeType.toString() == '_SpotlightOverflowTile',
                )
                .evaluate())
          (e.widget as dynamic).action.label as String,
      ];
      return labels.where(_downloadish).toList();
    }

    final states = <String, (DownloadProgress?, String)>{
      'idle': (null, 'Download'),
      'queued': (
        const DownloadProgress(itemId: 'item-1', fileName: 'f', isQueued: true),
        'Queued',
      ),
      'percent': (
        const DownloadProgress(itemId: 'item-1', fileName: 'f', progress: 0.42),
        '42%',
      ),
      'bytes': (
        const DownloadProgress(
          itemId: 'item-1',
          fileName: 'f',
          progress: -1,
          bytesReceived: 3 * 1048576,
        ),
        '3.0 MB',
      ),
      'complete': (
        const DownloadProgress(
          itemId: 'item-1',
          fileName: 'f',
          progress: 1,
          isComplete: true,
        ),
        'Downloaded',
      ),
      // Since #358 the menu shares the row button's states, Retry included.
      'failed': (
        const DownloadProgress(itemId: 'item-1', fileName: 'f', error: 'boom'),
        'Retry',
      ),
    };

    for (final MapEntry(key: name, value: (progress, label))
        in states.entries) {
      testWidgets(name, (tester) async {
        when(() => downloads.activeDownloads).thenReturn({'item-1': ?progress});
        final labels = await menuLabels(tester);
        expect(labels, contains(label));
      });
    }

    testWidgets('a failed download shows Retry on the row', (tester) async {
      when(() => downloads.activeDownloads).thenReturn({
        'item-1': const DownloadProgress(
          itemId: 'item-1',
          fileName: 'f',
          error: 'boom',
        ),
      });
      final vm = await loadItem(_cases['Movie unwatched']!);
      await pumpRow(tester, vm);
      await tester.pump(const Duration(milliseconds: 100));
      expect(_actionSignature(tester), contains('Retry|e238|A'));
    });

    testWidgets('the menu keeps its download row after its button row goes', (
      tester,
    ) async {
      when(() => downloads.activeDownloads).thenReturn({
        'item-1': const DownloadProgress(
          itemId: 'item-1',
          fileName: 'f',
          progress: 0.42,
        ),
      });
      final showRow = ValueNotifier(true);
      addTearDown(showRow.dispose);
      final vm = await loadItem(_cases['Movie unwatched']!);
      await pumpRow(
        tester,
        vm,
        maxVisible: 2,
        overflowAsMenu: true,
        showRow: showRow,
      );
      tester
          .state<DetailActionBarState>(find.byType(DetailActionBar))
          .openOverflowMenu();
      await tester.pumpAndSettle();
      // The page under the menu drops the row, then the menu rebuilds.
      showRow.value = false;
      await tester.pump();
      tester.view.physicalSize = const Size(1600, 1000);
      await tester.pump();
      expect(tester.takeException(), isNull);
      final labels = [
        for (final e
            in find
                .byWidgetPredicate(
                  (w) => w.runtimeType.toString() == '_SpotlightOverflowTile',
                )
                .evaluate())
          (e.widget as dynamic).action.label as String,
      ];
      expect(labels, contains('42%'));
    });

    testWidgets('an offline copy offers Delete in the menu', (tester) async {
      final row = _Row();
      when(() => row.downloadStatus).thenReturn(2);
      final offline = GetIt.instance<OfflineRepository>();
      when(() => offline.getItem(any())).thenAnswer((_) async => row);
      when(() => offline.isAvailableOffline(any()))
          .thenAnswer((_) async => true);
      final labels = await menuLabels(tester);
      expect(labels, containsAll(['Downloaded', 'Delete Downloaded Files']));
    });
  });
}

bool _downloadish(String label) =>
    label.contains('ownload') ||
    label.contains('%') ||
    label.contains('MB') ||
    label.contains('Queued') ||
    label.contains('Retry') ||
    label.contains('Finaliz');
