import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:moonfin/auth/repositories/user_repository.dart';
import 'package:moonfin/data/models/aggregated_item.dart';
import 'package:moonfin/data/repositories/offline_repository.dart';
import 'package:moonfin/data/services/plugin_sync_service.dart';
import 'package:moonfin/data/viewmodels/item_detail_view_model.dart';
import 'package:moonfin/l10n/app_localizations.dart';
import 'package:moonfin/preference/seerr_preferences.dart';
import 'package:moonfin/preference/user_preferences.dart';
import 'package:moonfin/ui/screens/detail/detail_buttons.dart';
import 'package:moonfin/ui/screens/detail/item_detail_screen.dart';
import 'package:moonfin/util/platform_detection.dart';
import 'package:playback_core/playback_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockViewModel extends Mock implements ItemDetailViewModel {}

class _MockSync extends Mock implements PluginSyncService {}

class _MockSeerrPrefs extends Mock implements SeerrPreferences {}

class _MockUserRepository extends Mock implements UserRepository {}

class _MockOffline extends Mock implements OfflineRepository {}

class _MockPlayback extends Mock implements PlaybackManager {}

class _MockQueue extends Mock implements QueueService {}

AggregatedItem _richMovie() => AggregatedItem(
  id: 'movie-cap-1',
  serverId: 'server-1',
  rawData: const {
    'Id': 'movie-cap-1',
    'Name': 'Cap Matrix Movie',
    'Type': 'Movie',
    'RunTimeTicks': 72000000000,
    'UserData': {
      'Played': false,
      'IsFavorite': false,
      'PlaybackPositionTicks': 12000000000,
    },
    'MediaSources': [
      {
        'Id': 'src-1',
        'Name': '4K',
        'MediaStreams': [
          {'Type': 'Audio', 'Index': 1, 'Language': 'eng'},
          {'Type': 'Audio', 'Index': 2, 'Language': 'spa'},
          {'Type': 'Subtitle', 'Index': 3, 'Language': 'eng'},
        ],
      },
      {
        'Id': 'src-2',
        'Name': '1080p',
        'MediaStreams': [
          {'Type': 'Audio', 'Index': 1, 'Language': 'eng'},
        ],
      },
    ],
  },
);

void main() {
  group('DetailButtonStyle presets', () {
    test('classicTile defaults are non-modern and inline-expand', () {
      const s = DetailButtonStyle.classicTile;
      expect(s.faceKind, DetailButtonFaceKind.classicTile);
      expect(s.isModern, isFalse);
      expect(s.isFrosted, isFalse);
      expect(s.isNouveau, isFalse);
      expect(s.isMarquee, isFalse);
      expect(s.overflowAsMenu, isFalse);
      expect(s.fullWidthPrimary, isFalse);
      expect(s.centerRow, isFalse);
      expect(s.labelsUnderCircles, isFalse);
      expect(s.capsAll, isFalse);
      expect(s.omitTrackButtons, isFalse);
      expect(s.omitDownloads, isFalse);
    });

    test('presets match each detail style configuration', () {
      expect(DetailButtonStyle.modernLandscape.isModern, isTrue);
      expect(DetailButtonStyle.modernLandscape.fullWidthPrimary, isFalse);
      expect(DetailButtonStyle.modernPortrait.fullWidthPrimary, isTrue);

      final frostPhone = DetailButtonStyle.frost(compact: true);
      expect(frostPhone.isFrosted, isTrue);
      expect(frostPhone.isModern, isTrue);
      expect(frostPhone.fullWidthPrimary, isTrue);
      expect(frostPhone.centerRow, isTrue);
      expect(frostPhone.overflowAsMenu, isTrue);
      expect(frostPhone.capsAll, isTrue);
      expect(frostPhone.omitTrackButtons, isTrue);

      final marquee = DetailButtonStyle.marquee(stub: '2h 0m');
      expect(marquee.isMarquee, isTrue);
      expect(marquee.isModern, isTrue);
      expect(marquee.marqueeStub, '2h 0m');
      expect(marquee.overflowAsMenu, isTrue);
      expect(marquee.omitDownloads, isTrue);

      final premiere = DetailButtonStyle.premiere(
        landscape: true,
        kidsMode: false,
      );
      expect(premiere.centerRow, isTrue);
      expect(premiere.overflowAsMenu, isTrue);
      expect(premiere.omitTrackButtons, isTrue);
      expect(premiere.omitDownloads, isTrue);
      expect(premiere.labelsUnderCircles, isTrue);

      final premiereKids = DetailButtonStyle.premiere(
        landscape: false,
        kidsMode: true,
      );
      expect(premiereKids.overflowAsMenu, isFalse);
      expect(premiereKids.fullWidthPrimary, isTrue);
      expect(premiereKids.labelsUnderCircles, isFalse);

      final ql = DetailButtonStyle.quickLook(landscape: true);
      expect(ql.capsAll, isTrue);
      expect(ql.overflowAsMenu, isTrue);
      expect(ql.omitTrackButtons, isTrue);
      expect(ql.labelsUnderCircles, isTrue);

      final stage = DetailButtonStyle.stage(landscape: true, kidsMode: false);
      expect(stage.fullWidthPrimary, isTrue);
      expect(stage.capsAll, isTrue);
      expect(stage.overflowAsMenu, isTrue);
      expect(stage.omitTrackButtons, isTrue);
      expect(stage.omitDownloads, isTrue);
      expect(stage.labelsUnderCircles, isTrue);

      final nouveau = DetailButtonStyle.nouveau(fullWidthPrimary: true);
      expect(nouveau.isNouveau, isTrue);
      expect(nouveau.isModern, isTrue);
      expect(nouveau.fullWidthPrimary, isTrue);
    });

    test('copyWith and value equality work', () {
      const base = DetailButtonStyle.modernLandscape;
      final copy = base.copyWith(centerRow: true, capsAll: true);
      expect(copy.centerRow, isTrue);
      expect(copy.capsAll, isTrue);
      expect(copy.faceKind, DetailButtonFaceKind.modernPill);
      expect(copy, isNot(equals(base)));
      expect(
        copy,
        equals(
          const DetailButtonStyle(
            faceKind: DetailButtonFaceKind.modernPill,
            centerRow: true,
            capsAll: true,
          ),
        ),
      );
      expect(
        copy.hashCode,
        const DetailButtonStyle(
          faceKind: DetailButtonFaceKind.modernPill,
          centerRow: true,
          capsAll: true,
        ).hashCode,
      );
    });
  });

  group('DetailActionItem & DetailActionId', () {
    test('DetailActionId equality distinguishes primary, button, cancel', () {
      expect(
        const DetailPrimaryActionId(),
        equals(const DetailPrimaryActionId()),
      );
      expect(
        const DetailButtonActionId(DetailButton.favorite),
        equals(const DetailButtonActionId(DetailButton.favorite)),
      );
      expect(
        const DetailButtonActionId(DetailButton.seerrRequest),
        isNot(equals(const DetailCancelActionId(DetailButton.seerrRequest))),
      );
    });

    test('DetailActionList.allItems preserves primary/extras/collections/secondary order', () {
      final primary = DetailActionItem(
        id: const DetailPrimaryActionId(),
        label: 'Play',
        icon: Icons.play_arrow,
        isPrimary: true,
      );
      final extras = DetailActionItem(
        id: const DetailExtrasActionId(),
        label: 'Extras',
        icon: Icons.video_library_outlined,
      );
      final fav = DetailActionItem(
        id: const DetailButtonActionId(DetailButton.favorite),
        label: 'Favorite',
        icon: Icons.favorite,
      );
      final list = DetailActionList(
        primary: primary,
        extras: extras,
        collections: null,
        orderedSecondary: [fav],
      );
      expect(list.allItems.map((a) => a.id).toList(), [
        const DetailPrimaryActionId(),
        const DetailExtrasActionId(),
        const DetailButtonActionId(DetailButton.favorite),
      ]);
    });
  });

  group('DetailActionBar cap matrix across styles', () {
    setUp(() async {
      await GetIt.instance.reset();
      SharedPreferences.setMockInitialValues({});
      final store = PreferenceStore();
      await store.init();
      GetIt.instance.registerSingleton<UserPreferences>(UserPreferences(store));

      final sync = _MockSync();
      when(() => sync.seerrAvailable).thenReturn(false);
      GetIt.instance.registerSingleton<PluginSyncService>(sync);

      final seerrPrefs = _MockSeerrPrefs();
      when(() => seerrPrefs.showRequestStatus).thenReturn(false);
      GetIt.instance.registerSingleton<SeerrPreferences>(seerrPrefs);

      final userRepo = _MockUserRepository();
      when(
        () => userRepo.currentUserStream,
      ).thenAnswer((_) => const Stream.empty());
      GetIt.instance.registerSingleton<UserRepository>(userRepo);

      final offline = _MockOffline();
      when(() => offline.getItem(any())).thenAnswer((_) async => null);
      GetIt.instance.registerSingleton<OfflineRepository>(offline);

      final queue = _MockQueue();
      final playback = _MockPlayback();
      when(() => playback.queueService).thenReturn(queue);
      GetIt.instance.registerSingleton<PlaybackManager>(playback);
    });

    tearDown(() async {
      PlatformDetection.setInterfaceLayout(InterfaceLayout.automatic);
      await GetIt.instance.reset();
    });

    Future<void> pumpStyleBar(
      WidgetTester tester, {
      required DetailButtonStyle style,
      required InterfaceLayout layout,
      required Size size,
      required int prefLimit,
      int? maxVisibleOverride,
      double? rowMaxWidth,
    }) async {
      PlatformDetection.setInterfaceLayout(layout);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await GetIt.instance<UserPreferences>().set(
        UserPreferences.detailButtonsMaxVisible,
        prefLimit,
      );

      final item = _richMovie();
      final vm = _MockViewModel();
      when(() => vm.item).thenReturn(item);
      when(() => vm.isSeerrOnly).thenReturn(false);
      when(() => vm.actionsSettled).thenReturn(true);
      when(() => vm.supportsPersonalRating).thenReturn(false);
      when(() => vm.searchesYouTubeForTrailer).thenReturn(false);
      when(() => vm.features).thenReturn(const []);
      when(() => vm.togglePlayed()).thenAnswer((_) async {});
      when(() => vm.toggleFavorite()).thenAnswer((_) async {});

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: const [Locale('en')],
          home: Scaffold(
            body: SingleChildScrollView(
              child: DetailActionBar(
                viewModel: vm,
                itemId: item.id,
                onSelectedMediaSourceChanged: (_) {},
                style: style,
                maxVisibleButtonsOverride: maxVisibleOverride,
                rowMaxWidth: rowMaxWidth,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    final cases = <({
      String name,
      DetailButtonStyle style,
      InterfaceLayout layout,
      Size size,
      int prefLimit,
      int? autoCap,
      bool hardCap,
      bool expectOverflowMenu,
      bool expectInlineMore,
    })>[
      (
        name: 'Spotlight landscape auto (cap 5) uses popup menu',
        style: DetailButtonStyle.spotlight(landscape: true, overflowAsMenu: true),
        layout: InterfaceLayout.desktop,
        size: const Size(1280, 720),
        prefLimit: 0,
        autoCap: 5,
        hardCap: false,
        expectOverflowMenu: true,
        expectInlineMore: false,
      ),
      (
        name: 'Spotlight landscape pref=3 uses popup menu',
        style: DetailButtonStyle.spotlight(landscape: true, overflowAsMenu: true),
        layout: InterfaceLayout.desktop,
        size: const Size(1280, 720),
        prefLimit: 3,
        autoCap: 5,
        hardCap: false,
        expectOverflowMenu: true,
        expectInlineMore: false,
      ),
      (
        name: 'Spotlight landscape pref=-1 (All) disables overflow',
        style: DetailButtonStyle.spotlight(landscape: true, overflowAsMenu: false),
        layout: InterfaceLayout.desktop,
        size: const Size(1280, 720),
        prefLimit: -1,
        autoCap: 5,
        hardCap: false,
        expectOverflowMenu: false,
        expectInlineMore: false,
      ),
      (
        name: 'Frost desktop pref=-1 still caps via capsAll + popup menu',
        style: DetailButtonStyle.frost(compact: false),
        layout: InterfaceLayout.desktop,
        size: const Size(1280, 720),
        prefLimit: -1,
        autoCap: 6,
        hardCap: true,
        expectOverflowMenu: true,
        expectInlineMore: false,
      ),
      (
        name: 'Frost desktop pref=3 caps and shows popup menu',
        style: DetailButtonStyle.frost(compact: false),
        layout: InterfaceLayout.desktop,
        size: const Size(1280, 720),
        prefLimit: 3,
        autoCap: 6,
        hardCap: true,
        expectOverflowMenu: true,
        expectInlineMore: false,
      ),
      (
        name: 'Marquee TV pref=3 caps and shows popup menu',
        style: DetailButtonStyle.marquee(stub: '2h 0m'),
        layout: InterfaceLayout.tv,
        size: const Size(1920, 1080),
        prefLimit: 3,
        autoCap: 6,
        hardCap: true,
        expectOverflowMenu: true,
        expectInlineMore: false,
      ),
      (
        name: 'Classic desktop pref=3 uses inline More button',
        style: DetailButtonStyle.classicTile,
        layout: InterfaceLayout.desktop,
        size: const Size(1280, 720),
        prefLimit: 3,
        autoCap: null,
        hardCap: false,
        expectOverflowMenu: false,
        expectInlineMore: true,
      ),
      (
        name: 'Modern phone portrait pref=3 uses inline More without overflow',
        style: DetailButtonStyle.modernPortrait,
        layout: InterfaceLayout.phone,
        size: const Size(390, 844),
        prefLimit: 3,
        autoCap: null,
        hardCap: false,
        expectOverflowMenu: false,
        expectInlineMore: true,
      ),
      (
        name: 'QuickLook landscape pref=3 uses popup menu',
        style: DetailButtonStyle.quickLook(landscape: true),
        layout: InterfaceLayout.desktop,
        size: const Size(1280, 720),
        prefLimit: 3,
        autoCap: 6,
        hardCap: true,
        expectOverflowMenu: true,
        expectInlineMore: false,
      ),
      (
        name: 'Premiere landscape pref=3 uses popup menu',
        style: DetailButtonStyle.premiere(landscape: true, kidsMode: false),
        layout: InterfaceLayout.desktop,
        size: const Size(1280, 720),
        prefLimit: 3,
        autoCap: 6,
        hardCap: false,
        expectOverflowMenu: true,
        expectInlineMore: false,
      ),
      (
        name: 'Stage landscape pref=3 uses popup menu',
        style: DetailButtonStyle.stage(landscape: true, kidsMode: false),
        layout: InterfaceLayout.desktop,
        size: const Size(1280, 720),
        prefLimit: 3,
        autoCap: 5,
        hardCap: true,
        expectOverflowMenu: true,
        expectInlineMore: false,
      ),
    ];

    for (final c in cases) {
      testWidgets(c.name, (tester) async {
        final maxVisibleOverride = c.autoCap != null
            ? DetailButtonCapacity.resolveMaxVisible(
                prefLimit: c.prefLimit,
                autoCap: c.autoCap,
                hardCap: c.hardCap,
              )
            : null;
        await pumpStyleBar(
          tester,
          style: c.style,
          layout: c.layout,
          size: c.size,
          prefLimit: c.prefLimit,
          maxVisibleOverride: maxVisibleOverride,
        );
        expect(tester.takeException(), isNull);
        expect(
          find.byIcon(Icons.more_horiz),
          c.expectOverflowMenu ? findsOneWidget : findsNothing,
        );
        expect(
          find.byIcon(Icons.expand_more),
          c.expectInlineMore ? findsOneWidget : findsNothing,
        );
      });
    }
  });
}
