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
import 'package:moonfin/data/services/plugin_sync_service.dart';
import 'package:moonfin/data/services/row_data_source.dart';
import 'package:moonfin/data/viewmodels/item_detail_view_model.dart';
import 'package:moonfin/l10n/app_localizations.dart';
import 'package:moonfin/preference/detail_section_layout.dart';
import 'package:moonfin/preference/preference_constants.dart'
    show OriginalTitleDisplay;
import 'package:moonfin/preference/seerr_preferences.dart';
import 'package:moonfin/preference/user_preferences.dart';
import 'package:moonfin/ui/screens/detail/item_detail_screen.dart';
import 'package:moonfin/ui/screens/detail/marquee/marquee_detail_content.dart';
import 'package:moonfin/ui/screens/detail/marquee/marquee_hero.dart';
import 'package:moonfin/ui/screens/detail/marquee/marquee_layout.dart';
import 'package:moonfin/ui/screens/detail/minimalist/minimalist_detail_content.dart';
import 'package:moonfin/ui/screens/detail/modern/modern_detail_content.dart';
import 'package:moonfin/ui/screens/detail/nouveau/nouveau_detail_content.dart';
import 'package:moonfin/ui/screens/detail/premiere/premiere_detail_content.dart';
import 'package:moonfin/ui/screens/detail/spotlight/spotlight_detail_content.dart';
import 'package:moonfin/ui/screens/detail/stage/stage_detail_content.dart';
import 'package:moonfin/ui/theme/app_theme.dart';
import 'package:moonfin/ui/widgets/logo_view.dart';
import 'package:moonfin/util/original_title.dart';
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
    ).thenAnswer((inv) {
      final id = inv.positionalArguments[0] as String;
      final tag = inv.namedArguments[#tag] as String?;
      return 'http://test/logo/$id?tag=$tag';
    });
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

  Future<ItemDetailViewModel> loadVm(Map<String, dynamic> raw) async {
    when(() => client.itemsApi).thenReturn(_ItemsApi(raw));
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
      'Premiere' => PremiereDetailContent(
        viewModel: vm,
        prefs: prefs,
        backdropUrl: backdrop,
        onSelectedMediaSourceChanged: (_) {},
        actionsExpanded: false,
        onActionsExpandedChanged: (_) {},
      ),
      'Stage' => StageDetailContent(
        viewModel: vm,
        prefs: prefs,
        backdropUrl: backdrop,
        onSelectedMediaSourceChanged: (_) {},
        actionsExpanded: false,
        onActionsExpandedChanged: (_) {},
      ),
      'Minimalist' => MinimalistDetailContent(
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

  Future<void> pumpStyle(
    WidgetTester tester,
    String style,
    ItemDetailViewModel vm,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final backdrop = ValueNotifier<String?>(null);
    addTearDown(backdrop.dispose);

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
        routerConfig: router,
        theme: AppTheme.buildTheme(ThemeRegistry.active),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> disposeTree(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  const logoStyles = [
    'Classic',
    'Modern',
    'Spotlight',
    'Premiere',
    'Stage',
    'Minimalist',
    'Marquee',
    'Nouveau',
  ];

  group('Movie with logo & original title', () {
    for (final style in logoStyles) {
      testWidgets('$style renders LogoView and OriginalTitleSubtitle', (
        tester,
      ) async {
        await prefs.set(
          UserPreferences.detailOriginalTitleMode,
          OriginalTitleDisplay.subtitle,
        );
        final vm = await loadVm({
          'Id': 'movie-1',
          'Name': 'Spirited Away',
          'OriginalTitle': 'Sen to Chihiro no Kamikakushi',
          'Type': 'Movie',
          'ImageTags': {'Logo': 'logo-tag-1'},
          'Overview': 'A girl enters a spirit world.',
          'RunTimeTicks': 72000000000,
          'ProviderIds': const {},
        });

        await pumpStyle(tester, style, vm);
        expect(tester.takeException(), isNull);

        if (style == 'Nouveau') {
          verify(
            () => client.imageApi.getLogoImageUrl(
              'movie-1',
              maxWidth: any(named: 'maxWidth'),
              tag: 'logo-tag-1',
            ),
          ).called(greaterThanOrEqualTo(1));
        } else {
          final logos = tester.widgetList<LogoView>(find.byType(LogoView));
          expect(
            logos.any(
              (l) => l.imageUrl == 'http://test/logo/movie-1?tag=logo-tag-1',
            ),
            isTrue,
            reason: '$style should render movie LogoView',
          );
          expect(
            find.byType(OriginalTitleSubtitle),
            findsOneWidget,
            reason: '$style should render OriginalTitleSubtitle under logo',
          );
        }
        await disposeTree(tester);
      });
    }
  });

  group('Movie without logo', () {
    for (final style in logoStyles) {
      testWidgets('$style renders text heading when logo missing', (
        tester,
      ) async {
        final vm = await loadVm({
          'Id': 'movie-2',
          'Name': 'No Logo Film',
          'Type': 'Movie',
          'Overview': 'Plain heading.',
          'RunTimeTicks': 72000000000,
          'ProviderIds': const {},
        });

        await pumpStyle(tester, style, vm);
        expect(tester.takeException(), isNull);
        expect(find.byType(LogoView), findsNothing);

        final expectedText =
            style == 'Premiere' ? 'NO LOGO FILM' : 'No Logo Film';
        expect(find.text(expectedText), findsWidgets);
        await disposeTree(tester);
      });
    }
  });

  group('Episode with seriesLogoImageTag fallback', () {
    for (final style in logoStyles) {
      testWidgets('$style handles episode seriesLogoImageTag', (tester) async {
        final vm = await loadVm({
          'Id': 'ep-1',
          'Name': 'Pilot Episode',
          'Type': 'Episode',
          'SeriesId': 'series-9',
          'SeriesName': 'Great Show',
          'ParentLogoImageTag': 'series-logo-9',
          'SeasonId': 'season-1',
          'ParentIndexNumber': 1,
          'IndexNumber': 1,
          'Overview': 'First episode.',
          'RunTimeTicks': 18000000000,
          'ProviderIds': const {},
        });

        if (style == 'Marquee') {
          // MarqueeDetailContent redirects Episode to its Series route;
          // test MarqueeHero directly for Episode seriesLogoImageTag fallback.
          tester.view.physicalSize = const Size(1920, 1080);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          final synopsisNode = FocusNode();
          addTearDown(synopsisNode.dispose);
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.buildTheme(ThemeRegistry.active),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Builder(
                  builder: (context) => MarqueeHero(
                    item: vm.item!,
                    vm: vm,
                    prefs: prefs,
                    metrics: MarqueeMetrics.of(context),
                    sections: DetailSectionVisibility.of(prefs),
                    compact: false,
                    strip: const SizedBox.shrink(),
                    mediaLine: const SizedBox.shrink(),
                    overview: 'First episode.',
                    synopsisNode: synopsisNode,
                    onSynopsisUp: () {},
                    onSynopsisDown: () {},
                    steady: true,
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 200));
        } else {
          await pumpStyle(tester, style, vm);
        }
        expect(tester.takeException(), isNull);

        if (style == 'Classic') {
          // Classic intentionally skips series logo on episodes and renders
          // seriesName + SxE badge instead.
          expect(find.byType(LogoView), findsNothing);
          expect(find.text('Great Show'), findsWidgets);
        } else if (style == 'Nouveau') {
          verify(
            () => client.imageApi.getLogoImageUrl(
              'series-9',
              maxWidth: any(named: 'maxWidth'),
              tag: 'series-logo-9',
            ),
          ).called(greaterThanOrEqualTo(1));
        } else {
          final logos = tester.widgetList<LogoView>(find.byType(LogoView));
          expect(
            logos.any(
              (l) => l.imageUrl == 'http://test/logo/series-9?tag=series-logo-9',
            ),
            isTrue,
            reason: '$style should fall back to seriesLogoImageTag on Episode',
          );
        }
        await disposeTree(tester);
      });
    }
  });
}
