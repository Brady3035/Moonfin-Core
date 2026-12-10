import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:moonfin/auth/repositories/session_repository.dart';
import 'package:moonfin/auth/repositories/user_repository.dart';
import 'package:moonfin/data/repositories/item_mutation_repository.dart';
import 'package:moonfin/data/repositories/mdblist_repository.dart';
import 'package:moonfin/data/repositories/offline_repository.dart';
import 'package:moonfin/data/repositories/tmdb_repository.dart';
import 'package:moonfin/data/services/media_server_client_factory.dart';
import 'package:moonfin/data/services/plugin_sync_service.dart';
import 'package:moonfin/data/services/row_data_source.dart';
import 'package:moonfin/data/viewmodels/item_detail_view_model.dart';
import 'package:moonfin/l10n/app_localizations.dart';
import 'package:moonfin/preference/detail_metadata_layout.dart';
import 'package:moonfin/preference/seerr_preferences.dart';
import 'package:moonfin/preference/user_preferences.dart';
import 'package:moonfin/ui/screens/detail/item_detail_screen.dart';
import 'package:moonfin/ui/screens/detail/marquee/marquee_detail_content.dart';
import 'package:moonfin/ui/screens/detail/modern/modern_detail_content.dart';
import 'package:moonfin/ui/screens/detail/nouveau/nouveau_detail_content.dart';
import 'package:moonfin/ui/screens/detail/spotlight/spotlight_detail_content.dart';
import 'package:moonfin/ui/theme/app_theme.dart';
import 'package:moonfin/ui/widgets/status_pill.dart';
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

class _ClientFactory extends Mock implements MediaServerClientFactory {}

class _ItemsApi implements ItemsApi {
  _ItemsApi(this.item, {this.children = const []});

  final Map<String, dynamic> item;
  final List<Map<String, dynamic>> children;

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
    if (invocation.memberName == #getItems &&
        invocation.namedArguments[#parentId] == item['Id'] &&
        children.isNotEmpty) {
      return Future<Map<String, dynamic>>.value({
        'Items': children,
        'TotalRecordCount': children.length,
      });
    }
    return Future<Map<String, dynamic>>.value({
      'Items': const <Map<String, dynamic>>[],
      'TotalRecordCount': 0,
    });
  }
}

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
    when(() => plugin.pluginAvailable).thenReturn(false);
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
    when(
      () => GetIt.instance<OfflineRepository>().getSeasonEpisodes(any()),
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
    when(
      () => imageApi.getBackdropImageUrl(
        any(),
        maxWidth: any(named: 'maxWidth'),
        tag: any(named: 'tag'),
        index: any(named: 'index'),
      ),
    ).thenReturn('');
    when(
      () => imageApi.getLogoImageUrl(
        any(),
        maxWidth: any(named: 'maxWidth'),
        tag: any(named: 'tag'),
      ),
    ).thenReturn('');
    when(() => client.imageApi).thenReturn(imageApi);
    when(() => client.baseUrl).thenReturn('http://test-server');
    when(() => client.serverType).thenReturn(ServerType.jellyfin);
    GetIt.instance.registerSingleton<MediaServerClient>(client);
    final tmdb = TmdbRepository(client);
    GetIt.instance.registerSingleton<TmdbRepository>(tmdb);
    GetIt.instance.registerSingleton<MdbListRepository>(
      MdbListRepository(client, tmdb),
    );
    final clientFactory = _ClientFactory();
    when(
      () => clientFactory.clientForServerOrActive(any()),
    ).thenReturn(client);
    GetIt.instance.registerSingleton<MediaServerClientFactory>(clientFactory);

    PlatformDetection.setTvMode(true);
  });

  tearDown(() async {
    PlatformDetection.setTvMode(false);
    await GetIt.instance.reset();
  });

  Future<ItemDetailViewModel> loadVm(
    Map<String, dynamic> raw, {
    List<Map<String, dynamic>> children = const [],
  }) async {
    when(() => client.itemsApi).thenReturn(_ItemsApi(raw, children: children));
    if (GetIt.instance.isRegistered<RowDataSource>()) {
      GetIt.instance.unregister<RowDataSource>();
    }
    GetIt.instance.registerSingleton<RowDataSource>(RowDataSource(client));
    final vm = ItemDetailViewModel(
      itemId: raw['Id'] as String,
      client: client,
      mutations: ItemMutationRepository(client),
      mdbListRepository: MdbListRepository(client, TmdbRepository(client)),
      tmdbRepository: TmdbRepository(client),
    );
    await vm.load();
    return vm;
  }

  Widget buildStyle(
    String style,
    ItemDetailViewModel vm,
    ValueNotifier<String?> backdrop,
  ) {
    return switch (style) {
      'Classic' => classicDetailContentForTesting(
        viewModel: vm,
        prefs: prefs,
      ),
      'Modern' => ModernDetailContent(
        viewModel: vm,
        prefs: prefs,
        backdropUrl: backdrop,
        onSelectedMediaSourceChanged: (_) {},
        actionsExpanded: false,
        onActionsExpandedChanged: (_) {},
      ),
      'Spotlight' => SpotlightDetailContent(
        viewModel: vm,
        prefs: prefs,
        backdropUrl: backdrop,
        onSelectedMediaSourceChanged: (_) {},
        actionsExpanded: false,
        onActionsExpandedChanged: (_) {},
      ),
      'Marquee' => MarqueeDetailContent(
        viewModel: vm,
        prefs: prefs,
        backdropUrl: backdrop,
        onSelectedMediaSourceChanged: (_) {},
        actionsExpanded: false,
        onActionsExpandedChanged: (_) {},
      ),
      'Nouveau' => NouveauDetailContent(
        viewModel: vm,
        prefs: prefs,
        backdropUrl: backdrop,
        selectedMediaSourceId: null,
        onSelectedMediaSourceChanged: (_) {},
        actionsExpanded: false,
        onActionsExpandedChanged: (_) {},
      ),
      _ => throw ArgumentError('Unknown style: $style'),
    };
  }

  Future<List<String>> pumpAndCollectText(
    WidgetTester tester,
    String style,
    ItemDetailViewModel vm,
  ) async {
    final backdrop = ValueNotifier<String?>(null);
    addTearDown(backdrop.dispose);

    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(body: buildStyle(style, vm, backdrop)),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(
        theme: AppTheme.buildTheme(ThemeRegistry.active),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    final texts = <String>[];
    for (final widget in tester.widgetList<Text>(find.byType(Text))) {
      final data = widget.data;
      if (data != null && data.isNotEmpty) {
        texts.add(data);
      }
      final span = widget.textSpan;
      if (span != null) {
        final plain = span.toPlainText();
        if (plain.isNotEmpty) texts.add(plain);
      }
    }
    return texts;
  }

  Future<void> disposeTree(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  const twoHoursTicks = 2 * 60 * 60 * 10000000; // 2h 0m
  const fortyFiveMinTicks = 45 * 60 * 10000000; // 45m

  Map<String, dynamic> movieRaw() => {
    'Id': 'movie-meta-1',
    'Name': 'Signal Horizon',
    'Type': 'Movie',
    'ProductionYear': 2024,
    'OfficialRating': 'PG-13',
    'RunTimeTicks': twoHoursTicks,
    'Genres': ['Action', 'Sci-Fi', 'Drama', 'Thriller'],
  };

  Map<String, dynamic> seriesRaw() => {
    'Id': 'series-meta-1',
    'Name': 'Orbital Station',
    'Type': 'Series',
    'ProductionYear': 2022,
    'OfficialRating': 'TV-MA',
    'ChildCount': 3,
    'Status': 'Continuing',
    'Genres': ['Drama', 'Mystery'],
  };

  Map<String, dynamic> seasonRaw() => {
    'Id': 'season-meta-1',
    'Name': 'Season 2',
    'Type': 'Season',
    'SeriesId': 'series-meta-1',
    'SeriesName': 'Orbital Station',
    'ProductionYear': 2023,
    'ChildCount': 8,
  };

  Map<String, dynamic> episodeRaw() => {
    'Id': 'episode-meta-1',
    'Name': 'Airlock',
    'Type': 'Episode',
    'SeriesId': 'series-meta-1',
    'SeriesName': 'Orbital Station',
    'ParentIndexNumber': 2,
    'IndexNumber': 5,
    'ProductionYear': 2024,
    'OfficialRating': 'TV-14',
    'RunTimeTicks': fortyFiveMinTicks,
  };

  Map<String, dynamic> boxSetRaw() => {
    'Id': 'boxset-meta-1',
    'Name': 'Horizon Trilogy',
    'Type': 'BoxSet',
    'ProductionYear': 2020,
    'OfficialRating': 'PG-13',
    'Genres': ['Sci-Fi', 'Adventure'],
  };

  List<Map<String, dynamic>> boxSetChildren() => [
    {
      'Id': 'boxset-c1',
      'Name': 'Horizon I',
      'Type': 'Movie',
      'ProductionYear': 2020,
      'RunTimeTicks': twoHoursTicks,
    },
    {
      'Id': 'boxset-c2',
      'Name': 'Horizon II',
      'Type': 'Movie',
      'ProductionYear': 2024,
      'RunTimeTicks': twoHoursTicks,
    },
  ];

  Map<String, dynamic> albumRaw() => {
    'Id': 'album-meta-1',
    'Name': 'Midnight Transmissions',
    'Type': 'MusicAlbum',
    'ProductionYear': 2021,
    'Genres': ['Electronic', 'Ambient'],
    // Distinct from the 45m track sum so the Marquee test proves it totals
    // tracks rather than reading the album's own RunTimeTicks.
    'RunTimeTicks': 10 * 60 * 10000000,
  };

  List<Map<String, dynamic>> albumTracks() => [
    {
      'Id': 'track-1',
      'Name': 'Signal',
      'Type': 'Audio',
      'RunTimeTicks': 15 * 60 * 10000000,
    },
    {
      'Id': 'track-2',
      'Name': 'Drift',
      'Type': 'Audio',
      'RunTimeTicks': 30 * 60 * 10000000,
    },
  ];

  group('Movie metadata matrix across 5 styles', () {
    for (final style in const [
      'Classic',
      'Modern',
      'Spotlight',
      'Nouveau',
      'Marquee',
    ]) {
      testWidgets('$style renders Movie year, rating, runtime, genres', (
        tester,
      ) async {
        final vm = await loadVm(movieRaw());
        final texts = await pumpAndCollectText(tester, style, vm);
        final joined = texts.join('\n');

        if (style == 'Classic') {
          expect(texts, contains('2024'));
          expect(texts, contains('PG-13'));
          expect(texts, contains('2h 0m'));
          expect(texts, contains('Action \u2022 Sci-Fi \u2022 Drama'));
          expect(texts.any((t) => t.startsWith('Ends at ')), isTrue);
        } else if (style == 'Modern' || style == 'Spotlight') {
          expect(texts, contains('2024'));
          expect(texts, contains('PG-13'));
          expect(texts, contains('2h'));
          expect(texts, contains('Action \u00b7 Sci-Fi \u00b7 Drama'));
          expect(texts.any((t) => t.startsWith('Ends at ')), isTrue);
          expect(find.byIcon(Icons.schedule), findsWidgets);
        } else if (style == 'Nouveau') {
          expect(texts, contains('2024'));
          expect(texts, contains('PG-13'));
          expect(texts, contains('2h'));
          expect(texts, contains('ACTION  \u2022  SCI-FI  \u2022  DRAMA'));
          expect(texts.any((t) => t.startsWith('Ends at ')), isTrue);
        } else if (style == 'Marquee') {
          expect(joined, contains('2024'));
          expect(joined, contains('PG-13'));
          expect(joined, contains('2h'));
          expect(joined, contains('Action, Sci-Fi, Drama'));
          expect(joined, contains('Ends at '));
        }
        await disposeTree(tester);
      });
    }
  });

  group('Series metadata matrix across 5 styles', () {
    for (final style in const [
      'Classic',
      'Modern',
      'Spotlight',
      'Nouveau',
      'Marquee',
    ]) {
      testWidgets('$style renders Series year, rating, seasons, status', (
        tester,
      ) async {
        final vm = await loadVm(seriesRaw());
        final texts = await pumpAndCollectText(tester, style, vm);
        final joined = texts.join('\n');

        expect(joined, contains('2022'));
        expect(joined, contains('TV-MA'));
        expect(joined, contains('3 Seasons'));
        expect(find.byType(SeriesStatusPill), findsOneWidget);
        await disposeTree(tester);
      });
    }
  });

  group('Season metadata matrix across 4 styles', () {
    for (final style in const ['Classic', 'Modern', 'Spotlight', 'Nouveau']) {
      testWidgets('$style handles Season episode count per style rule', (
        tester,
      ) async {
        final vm = await loadVm(seasonRaw());
        final texts = await pumpAndCollectText(tester, style, vm);

        expect(texts, contains('2023'));
        if (style == 'Classic') {
          expect(texts, isNot(contains('8 episodes')));
        } else {
          expect(texts, contains('8 episodes'));
        }
        await disposeTree(tester);
      });
    }
  });

  group('Episode metadata matrix across 5 styles', () {
    for (final style in const [
      'Classic',
      'Modern',
      'Spotlight',
      'Nouveau',
      'Marquee',
    ]) {
      testWidgets('$style renders Episode code and runtime per style rule', (
        tester,
      ) async {
        final vm = await loadVm(episodeRaw());
        final texts = await pumpAndCollectText(tester, style, vm);
        final joined = texts.join('\n');

        expect(joined, contains('45m'));
        if (style == 'Modern' || style == 'Spotlight') {
          expect(texts, contains('S2:E5'));
        } else if (style == 'Nouveau') {
          expect(texts, contains('S2 E5'));
        } else if (style == 'Classic' || style == 'Marquee') {
          expect(joined, isNot(contains('S2:E5')));
        }
        await disposeTree(tester);
      });
    }
  });

  group('BoxSet & Album metadata matrix', () {
    testWidgets('Marquee renders BoxSet year span and film count', (
      tester,
    ) async {
      final vm = await loadVm(boxSetRaw(), children: boxSetChildren());
      final texts = await pumpAndCollectText(tester, 'Marquee', vm);
      final joined = texts.join('\n');

      expect(joined, contains('2020\u20132024'));
      expect(joined, contains('2 films'));
      expect(joined, contains('4h'));
      await disposeTree(tester);
    });

    testWidgets('Classic and Modern render BoxSet year and rating', (
      tester,
    ) async {
      for (final style in const ['Classic', 'Modern']) {
        final vm = await loadVm(boxSetRaw(), children: boxSetChildren());
        final texts = await pumpAndCollectText(tester, style, vm);
        expect(texts, contains('2020'));
        expect(texts, contains('PG-13'));
        await disposeTree(tester);
      }
    });

    testWidgets('Marquee renders MusicAlbum track count and total runtime', (
      tester,
    ) async {
      final vm = await loadVm(albumRaw(), children: albumTracks());
      final texts = await pumpAndCollectText(tester, 'Marquee', vm);
      final joined = texts.join('\n');

      expect(joined, contains('2021'));
      expect(joined, contains('2 tracks'));
      expect(joined, contains('45m'));
      expect(joined, contains('Electronic, Ambient'));
      await disposeTree(tester);
    });
  });

  group('Preference hiding and ordering across styles', () {
    for (final style in const [
      'Classic',
      'Modern',
      'Spotlight',
      'Nouveau',
      'Marquee',
    ]) {
      testWidgets('$style respects hidden parentalRating and genres prefs', (
        tester,
      ) async {
        await prefs.set(
          detailMetadataLayout.hiddenPreference,
          '${DetailMetadataItem.parentalRating.id},${DetailMetadataItem.genres.id}',
        );

        final vm = await loadVm(movieRaw());
        final texts = await pumpAndCollectText(tester, style, vm);
        final joined = texts.join('\n');

        expect(joined, contains('2024'));
        expect(joined, isNot(contains('PG-13')));
        expect(joined.toLowerCase(), isNot(contains('sci-fi')));
        await disposeTree(tester);
      });

      testWidgets('$style respects reordered metadata layout prefs', (
        tester,
      ) async {
        await prefs.set(
          detailMetadataLayout.orderPreference,
          '${DetailMetadataItem.parentalRating.id},${DetailMetadataItem.year.id}',
        );

        final vm = await loadVm(movieRaw());
        final texts = await pumpAndCollectText(tester, style, vm);
        final joined = texts.join('\n');

        final ratingIdx = joined.indexOf('PG-13');
        final yearIdx = joined.indexOf('2024');
        expect(ratingIdx, greaterThanOrEqualTo(0));
        expect(yearIdx, greaterThanOrEqualTo(0));
        expect(ratingIdx, lessThan(yearIdx));
        await disposeTree(tester);
      });
    }
  });
}
