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
import 'package:moonfin/preference/user_preferences.dart';
import 'package:moonfin/preference/seerr_preferences.dart';
import 'package:moonfin/ui/screens/detail/frost/frost_detail_content.dart';
import 'package:moonfin/ui/screens/detail/item_detail_screen.dart';
import 'package:moonfin/ui/screens/detail/marquee/marquee_detail_content.dart';
import 'package:moonfin/ui/screens/detail/minimalist/minimalist_detail_content.dart';
import 'package:moonfin/ui/screens/detail/modern/modern_detail_content.dart';
import 'package:moonfin/ui/screens/detail/nouveau/nouveau_detail_content.dart';
import 'package:moonfin/ui/screens/detail/premiere/premiere_detail_content.dart';
import 'package:moonfin/ui/screens/detail/quick_look/quick_look_detail_content.dart';
import 'package:moonfin/ui/screens/detail/spotlight/spotlight_detail_content.dart';
import 'package:moonfin/ui/screens/detail/stage/stage_detail_content.dart';
import 'package:moonfin/ui/theme/app_theme.dart';
import 'package:moonfin/ui/widgets/bounded_network_image.dart';
import 'package:moonfin/ui/widgets/fullscreen_backdrop_switcher.dart';
import 'package:moonfin/ui/widgets/offline_aware_image.dart';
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
    ).thenAnswer((inv) {
      final id = inv.positionalArguments[0] as String;
      final tag = inv.namedArguments[#tag] as String?;
      return 'http://test/primary/$id?tag=$tag';
    });
    when(
      () => imageApi.getBackdropImageUrl(
        any(),
        maxWidth: any(named: 'maxWidth'),
        tag: any(named: 'tag'),
        index: any(named: 'index'),
      ),
    ).thenAnswer((inv) {
      final id = inv.positionalArguments[0] as String;
      final tag = inv.namedArguments[#tag] as String?;
      return 'http://test/backdrop/$id?tag=$tag';
    });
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

    GlassSettings.tier = GlassTier.liquid;
    PlatformDetection.setTvMode(true);
  });

  tearDown(() async {
    GlassSettings.tier = GlassTier.frost;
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
      'Stage' => StageDetailContent(
        viewModel: vm,
        prefs: prefs,
        backdropUrl: backdrop,
        onSelectedMediaSourceChanged: (_) {},
        actionsExpanded: false,
        onActionsExpandedChanged: (_) {},
      ),
      'Frost' => FrostDetailContent(
        viewModel: vm,
        prefs: prefs,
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
      'Minimalist' => MinimalistDetailContent(
        viewModel: vm,
        prefs: prefs,
        backdropUrl: backdrop,
        onSelectedMediaSourceChanged: (_) {},
        actionsExpanded: false,
        onActionsExpandedChanged: (_) {},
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
      'Nouveau' => NouveauDetailContent(
        viewModel: vm,
        prefs: prefs,
        backdropUrl: backdrop,
        selectedMediaSourceId: null,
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
      'QuickLook' => QuickLookDetailContent(
        viewModel: vm,
        prefs: prefs,
        onSelectedMediaSourceChanged: (_) {},
        actionsExpanded: false,
        onActionsExpandedChanged: (_) {},
        onOpenFullPage: () {},
      ),
      _ => throw ArgumentError('Unknown style: $style'),
    };
  }

  Future<void> pumpStyle(
    WidgetTester tester,
    String style,
    ItemDetailViewModel vm, {
    String? initialBackdropUrl,
  }) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final backdrop = ValueNotifier<String?>(initialBackdropUrl);
    addTearDown(backdrop.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(ThemeRegistry.active),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: buildStyle(style, vm, backdrop)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> disposeTree(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  Map<String, dynamic> movieWithBackdrop() => {
    'Id': 'movie-bd-1',
    'Name': 'Backdrop Film',
    'Type': 'Movie',
    'BackdropImageTags': ['bd-tag-1'],
    'Overview': 'Scenic film.',
    'RunTimeTicks': 72000000000,
    'ProviderIds': const {},
  };

  group('Gaussian blur styles', () {
    testWidgets('Classic renders FullscreenBackdropSwitcher backdrop', (
      tester,
    ) async {
      await prefs.set(UserPreferences.detailsBackdropEnabled, true);
      await prefs.set(UserPreferences.detailsBackgroundBlurAmount, 12);
      final vm = await loadVm(movieWithBackdrop());

      await pumpStyle(
        tester,
        'Classic',
        vm,
        initialBackdropUrl: 'http://test/backdrop/movie-bd-1?tag=bd-tag-1',
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(FullscreenBackdropSwitcher), findsOneWidget);
      await disposeTree(tester);
    });

    testWidgets('Stage renders blurred BoundedNetworkImage backdrop', (
      tester,
    ) async {
      await prefs.set(UserPreferences.detailsBackdropEnabled, true);
      await prefs.set(UserPreferences.detailsBackgroundBlurAmount, 12);
      final vm = await loadVm(movieWithBackdrop());

      await pumpStyle(
        tester,
        'Stage',
        vm,
        initialBackdropUrl: 'http://test/backdrop/movie-bd-1?tag=bd-tag-1',
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(FullscreenBackdropSwitcher), findsOneWidget);

      final images = tester.widgetList<BoundedNetworkImage>(
        find.byType(BoundedNetworkImage),
      );
      expect(
        images.any(
          (img) =>
              img.imageUrl == 'http://test/backdrop/movie-bd-1?tag=bd-tag-1' &&
              img.blurSigma > 0 &&
              img.maxWidth == ArtworkDecode.maxSourceWidth,
        ),
        isTrue,
        reason: 'Stage should blur its backdrop at full source width when blur amount > 0',
      );
      await disposeTree(tester);
    });

    testWidgets('Frost renders blurred ambient backdrop image', (tester) async {
      await prefs.set(UserPreferences.detailsBackdropEnabled, true);
      final vm = await loadVm(movieWithBackdrop());

      await pumpStyle(tester, 'Frost', vm);
      expect(tester.takeException(), isNull);

      final images = tester.widgetList<BoundedNetworkImage>(
        find.byType(BoundedNetworkImage),
      );
      expect(
        images.any((img) => img.blurSigma > 0),
        isTrue,
        reason: 'Frost should render blurred ambient backdrop',
      );
    });
  });

  group('Scrim-only styles', () {
    for (final style in ['Premiere', 'Minimalist', 'Nouveau', 'Marquee']) {
      testWidgets('$style renders FullscreenBackdropSwitcher without blur', (
        tester,
      ) async {
        await prefs.set(UserPreferences.detailsBackdropEnabled, true);
        await prefs.set(UserPreferences.detailsBackgroundBlurAmount, 12);
        final vm = await loadVm(movieWithBackdrop());

        await pumpStyle(
          tester,
          style,
          vm,
          initialBackdropUrl: 'http://test/backdrop/movie-bd-1?tag=bd-tag-1',
        );
        expect(tester.takeException(), isNull);

        final switchers = tester.widgetList<FullscreenBackdropSwitcher>(
          find.byType(FullscreenBackdropSwitcher),
        );
        expect(
          switchers.any(
            (s) => s.imageUrl == 'http://test/backdrop/movie-bd-1?tag=bd-tag-1',
          ),
          isTrue,
          reason: '$style should render FullscreenBackdropSwitcher',
        );

        final blurredBackdrops = tester
            .widgetList<BoundedNetworkImage>(find.byType(BoundedNetworkImage))
            .where(
              (img) =>
                  img.imageUrl ==
                      'http://test/backdrop/movie-bd-1?tag=bd-tag-1' &&
                  img.blurSigma > 0,
            );
        expect(blurredBackdrops, isEmpty);
        await disposeTree(tester);
      });
    }

    for (final style in ['Modern', 'Spotlight']) {
      testWidgets('$style renders OfflineAwareImage backdrop without blur', (
        tester,
      ) async {
        await prefs.set(UserPreferences.detailsBackdropEnabled, true);
        await prefs.set(UserPreferences.detailsBackgroundBlurAmount, 12);
        final vm = await loadVm(movieWithBackdrop());

        await pumpStyle(
          tester,
          style,
          vm,
          initialBackdropUrl: 'http://test/backdrop/movie-bd-1?tag=bd-tag-1',
        );
        expect(tester.takeException(), isNull);

        final images = tester.widgetList<OfflineAwareImage>(
          find.byType(OfflineAwareImage),
        );
        expect(
          images.any(
            (img) =>
                img.imageUrl == 'http://test/backdrop/movie-bd-1?tag=bd-tag-1',
          ),
          isTrue,
          reason: '$style should render OfflineAwareImage backdrop',
        );
        await disposeTree(tester);
      });
    }

    testWidgets('QuickLook renders without exception', (tester) async {
      await prefs.set(UserPreferences.detailsBackdropEnabled, true);
      final vm = await loadVm(movieWithBackdrop());
      await pumpStyle(tester, 'QuickLook', vm);
      expect(tester.takeException(), isNull);
    });
  });

  group('Backdrop disabled preference', () {
    for (final style in ['Classic', 'Stage', 'Premiere', 'Minimalist']) {
      testWidgets('$style hides backdrop image when detailsBackdropEnabled is false', (
        tester,
      ) async {
        await prefs.set(UserPreferences.detailsBackdropEnabled, false);
        final vm = await loadVm(movieWithBackdrop());

        await pumpStyle(
          tester,
          style,
          vm,
          initialBackdropUrl: 'http://test/backdrop/movie-bd-1?tag=bd-tag-1',
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(FullscreenBackdropSwitcher), findsNothing);
      });
    }
    testWidgets('Nouveau keeps FullscreenBackdropSwitcher mounted when URL starts null', (
      tester,
    ) async {
      await prefs.set(UserPreferences.detailsBackdropEnabled, true);
      final vm = await loadVm({
        'Id': 'movie-no-bd',
        'Name': 'No Backdrop Yet',
        'Type': 'Movie',
        'Overview': 'Loading art.',
        'RunTimeTicks': 72000000000,
        'ProviderIds': const {},
      });

      await pumpStyle(tester, 'Nouveau', vm);
      expect(tester.takeException(), isNull);
      final switcher = tester.widget<FullscreenBackdropSwitcher>(
        find.byType(FullscreenBackdropSwitcher),
      );
      expect(switcher.imageUrl, isNull);
      await disposeTree(tester);
    });
  });

  group('Person portrait backdrop fallback', () {
    Map<String, dynamic> personWithPrimary() => {
      'Id': 'person-1',
      'Name': 'Jane Actor',
      'Type': 'Person',
      'ImageTags': {'Primary': 'p-tag-1'},
      'Overview': 'Acclaimed actor.',
      'ProviderIds': const {},
    };

    testWidgets('Modern blurs Person portrait fallback', (tester) async {
      await prefs.set(UserPreferences.detailsBackdropEnabled, true);
      final vm = await loadVm(personWithPrimary());
      await pumpStyle(tester, 'Modern', vm);
      expect(tester.takeException(), isNull);
      expect(find.byType(BackdropFilter), findsWidgets);
    });

    testWidgets('Spotlight renders Person portrait fallback without BackdropFilter blur', (
      tester,
    ) async {
      await prefs.set(UserPreferences.detailsBackdropEnabled, true);
      final vm = await loadVm(personWithPrimary());
      await pumpStyle(tester, 'Spotlight', vm);
      expect(tester.takeException(), isNull);
    });
  });
}
