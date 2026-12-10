import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:moonfin/auth/repositories/session_repository.dart';
import 'package:moonfin/auth/repositories/user_repository.dart';
import 'package:moonfin/data/repositories/item_mutation_repository.dart';
import 'package:moonfin/data/repositories/mdblist_repository.dart';
import 'package:moonfin/data/repositories/offline_repository.dart';
import 'package:moonfin/data/repositories/tmdb_repository.dart';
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

/// Answers every item query with an empty page, and [getItem] with the one
/// item under test, so each type's page builds without a server.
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

// Classic draws every item type that has no layout of its own. This builds
// it once per type so moving its code around can't quietly break one.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Client client;
  late UserPreferences prefs;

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
    when(
      () => GetIt.instance<PlaybackManager>().queueService,
    ).thenReturn(_QueueService());
    when(
      () => GetIt.instance<OfflineRepository>().getItem(any()),
    ).thenAnswer((_) async => null);
    when(
      () => GetIt.instance<OfflineRepository>().getSeriesEpisodes(any()),
    ).thenAnswer((_) async => const []);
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

    PlatformDetection.setTvMode(true);
  });

  tearDown(() async {
    PlatformDetection.setTvMode(false);
    await GetIt.instance.reset();
  });

  final items = <String, Map<String, dynamic>>{
    'Movie': {'Overview': 'A film.', 'RunTimeTicks': 72000000000},
    'Series': {'Overview': 'A show.', 'ChildCount': 2},
    'Episode': {
      'SeriesId': 'series-1',
      'SeriesName': 'A show',
      'SeasonId': 'season-1',
      'ParentIndexNumber': 1,
      'IndexNumber': 3,
      'RunTimeTicks': 15000000000,
    },
    'Person': {'Overview': 'A biography.'},
    'MusicAlbum': {
      'AlbumArtist': 'An artist',
      'AlbumArtists': [
        {'Name': 'An artist', 'Id': 'artist-1'},
      ],
    },
    'BoxSet': {'Overview': 'A collection.', 'ChildCount': 3},
  };

  for (final MapEntry(key: type, value: extra) in items.entries) {
    testWidgets('Classic builds a $type', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final raw = <String, dynamic>{
        'Id': 'item-1',
        'Name': '$type name',
        'Type': type,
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

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(ThemeRegistry.active),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: classicDetailContentForTesting(viewModel: vm, prefs: prefs),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(tester.takeException(), isNull);
      expect(find.text('$type name'), findsWidgets);
    });
  }
}
