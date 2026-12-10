// Pins the queue the detail screen's Play, Resume and Shuffle hand to the
// player for each item type, so moving the playback code out of
// DetailActionButtonsState can't change it unnoticed.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:moonfin/auth/repositories/session_repository.dart';
import 'package:moonfin/auth/repositories/user_repository.dart';
import 'package:moonfin/data/models/aggregated_item.dart';
import 'package:moonfin/data/repositories/item_mutation_repository.dart';
import 'package:moonfin/data/repositories/mdblist_repository.dart';
import 'package:moonfin/data/repositories/offline_repository.dart';
import 'package:moonfin/data/repositories/tmdb_repository.dart';
import 'package:moonfin/data/services/log_service.dart';
import 'package:moonfin/data/services/media_server_client_factory.dart';
import 'package:moonfin/data/services/plugin_sync_service.dart';
import 'package:moonfin/data/services/row_data_source.dart';
import 'package:moonfin/data/viewmodels/item_detail_view_model.dart';
import 'package:moonfin/l10n/app_localizations.dart';
import 'package:moonfin/preference/seerr_preferences.dart';
import 'package:moonfin/preference/user_preferences.dart';
import 'package:moonfin/ui/navigation/destinations.dart';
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

class _OfflineRepository extends Mock implements OfflineRepository {}

class _ClientFactory extends Mock implements MediaServerClientFactory {}

/// One playItems call, as the parts a test checks.
typedef _Play = ({
  List<String> ids,
  int startIndex,
  Duration startPosition,
  int? audio,
  int? subtitle,
});

/// Records what the detail screen asks to play instead of playing it.
class _RecordingManager extends PlaybackManager {
  final plays = <_Play>[];

  @override
  Future<void> playItems(
    List<dynamic> items, {
    int startIndex = 0,
    Duration startPosition = Duration.zero,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
    String? mediaSourceId,
    bool pinMediaSource = false,
    bool audioSelectionExplicit = false,
    bool subtitleSelectionExplicit = false,
    bool enableDirectPlay = true,
    bool enableDirectStream = true,
    bool enableTranscoding = true,
    bool autoPlay = true,
    bool carryTrackSelections = false,
    bool stopCurrentAsFinished = false,
  }) async {
    plays.add((
      ids: [for (final i in items) (i as AggregatedItem).id],
      startIndex: startIndex,
      startPosition: startPosition,
      audio: audioStreamIndex,
      subtitle: subtitleStreamIndex,
    ));
  }
}

/// Answers the calls the detail screen makes, from per-call lists.
class _ItemsApi implements ItemsApi {
  _ItemsApi(this.item);

  final Map<String, dynamic> item;
  final children = <Map<String, dynamic>>[];
  final episodes = <Map<String, dynamic>>[];
  final intros = <Map<String, dynamic>>[];
  final parts = <Map<String, dynamic>>[];
  final calls = <Symbol>[];

  @override
  Future<Map<String, dynamic>> getItem(
    String itemId, {
    String? mediaSourceId,
    String? fields,
  }) async => item;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(invocation.memberName);
    List<Map<String, dynamic>>? list;
    switch (invocation.memberName) {
      case #getIntros:
        list = intros;
      case #getAdditionalParts:
        list = parts;
      case #getAncestors ||
          #getLocalTrailers ||
          #getSpecialFeatures ||
          #getMediaSegments ||
          #searchRemoteSubtitles:
        list = const [];
    }
    if (list != null) return Future<List<Map<String, dynamic>>>.value(list);
    final page = invocation.memberName == #getEpisodes ? episodes : children;
    return Future<Map<String, dynamic>>.value({
      'Items': page,
      'TotalRecordCount': page.length,
    });
  }
}

// Each test plays an id of its own: a second start of the same id in one test
// run stalls on state the launch keeps between plays.
Map<String, dynamic> _video(String id, {String type = 'Movie', int? index}) => {
  'Id': id,
  'Name': id,
  'Type': type,
  'ServerId': 'server-1',
  'MediaType': 'Video',
  'RunTimeTicks': 72000000000,
  'IndexNumber': ?index,
  if (type == 'Episode') ...{
    'SeriesId': 'series-1',
    'SeasonId': 'season-1',
    'ParentIndexNumber': 1,
  },
  'MediaSources': [
    {
      'Id': id,
      'Name': 'Main',
      'MediaStreams': [
        {'Type': 'Video', 'Index': 0, 'Codec': 'h264'},
        {'Type': 'Audio', 'Index': 1, 'Codec': 'aac', 'Language': 'eng'},
        {'Type': 'Subtitle', 'Index': 2, 'Codec': 'srt', 'Language': 'eng'},
      ],
    },
  ],
  'UserData': {
    'Played': false,
    'IsFavorite': false,
    'PlaybackPositionTicks': 0,
  },
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Client client;
  late UserPreferences prefs;
  late _RecordingManager manager;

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
    manager = _RecordingManager();
    GetIt.instance.registerSingleton<PlaybackManager>(manager);
    final offline = _OfflineRepository();
    when(() => offline.getItem(any())).thenAnswer((_) async => null);
    when(() => offline.getSeriesEpisodes(any())).thenAnswer((_) async => []);
    when(() => offline.getSeasonEpisodes(any())).thenAnswer((_) async => []);
    GetIt.instance.registerSingleton<OfflineRepository>(offline);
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
    GetIt.instance.registerSingleton<LogService>(
      LogService(
        prefs,
        factory,
        const DeviceInfo(
          id: 'dev-1',
          name: 'Test Device',
          appName: 'Moonfin',
          appVersion: '0.0.0',
        ),
      ),
    );

    PlatformDetection.setTvMode(true);
  });

  tearDown(() async {
    PlatformDetection.setTvMode(false);
    manager.dispose();
    await GetIt.instance.reset();
  });

  /// Pumps [body] for [raw]'s view model under a router with stub player
  /// routes. With [loadFirst] false the item loads after the first frame.
  Future<ItemDetailViewModel> pumpPage(
    WidgetTester tester,
    _ItemsApi api,
    Widget Function(ItemDetailViewModel vm) body, {
    bool loadFirst = true,
    bool scroll = true,
  }) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    when(() => client.itemsApi).thenReturn(api);
    GetIt.instance.registerSingleton<RowDataSource>(RowDataSource(client));
    final vm = ItemDetailViewModel(
      itemId: api.item['Id'] as String,
      client: client,
      mutations: ItemMutationRepository(client),
      mdbListRepository: MdbListRepository(client, TmdbRepository(client)),
      tmdbRepository: TmdbRepository(client),
    );
    if (loadFirst) await vm.load();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: scroll ? SingleChildScrollView(child: body(vm)) : body(vm),
          ),
        ),
        // Auto play replaces the page with the item's own route first.
        GoRoute(
          path: '/item/:id',
          builder: (context, state) => const Text('item page'),
        ),
        GoRoute(
          path: Destinations.videoPlayer,
          builder: (context, state) => const Text('player'),
        ),
        GoRoute(
          path: Destinations.audioPlayer,
          builder: (context, state) => const Text('audio player'),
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
    if (!loadFirst) await tester.runAsync(vm.load);
    await tester.pump(const Duration(milliseconds: 500));
    return vm;
  }

  /// Loads [raw] as the detail item and pumps its action row under a router
  /// with a stub player route. Returns the row's state.
  Future<DetailActionButtonsState> pumpRow(
    WidgetTester tester,
    _ItemsApi api,
  ) async {
    await pumpPage(
      tester,
      api,
      (vm) => DetailActionButtons(
        viewModel: vm,
        itemId: vm.item!.id,
        onSelectedMediaSourceChanged: (_) {},
        maxVisibleButtonsOverride: 99,
      ),
    );
    return tester.state(find.byType(DetailActionButtons));
  }

  /// Runs [start], pumping frames and real async time until playback is
  /// asked for (the player route has to paint before it starts).
  Future<void> launch(
    WidgetTester tester,
    Future<void> Function() start,
  ) async {
    var finished = false;
    unawaited(start().whenComplete(() => finished = true));
    for (var i = 0; i < 60 && !finished; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
    }
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// The single play asked for, which must match.
  void expectPlay(
    List<String> ids, {
    int startIndex = 0,
    Duration startPosition = Duration.zero,
    int? audio,
    int? subtitle,
  }) {
    expect(manager.plays, hasLength(1));
    final play = manager.plays.single;
    expect(play.ids, ids);
    expect(play.startIndex, startIndex);
    expect(play.startPosition, startPosition);
    expect(play.audio, audio);
    expect(play.subtitle, subtitle);
  }

  Map<String, dynamic> withPosition(Map<String, dynamic> raw) => {
    ...raw,
    'UserData': {
      'Played': false,
      'IsFavorite': false,
      'PlaybackPositionTicks': 18000000000,
    },
  };

  testWidgets('movie play', (tester) async {
    final api = _ItemsApi(_video('m1'));
    final state = await pumpRow(tester, api);
    await launch(
      tester,
      () => state.playItem(state.context, state.viewModel.item!),
    );
    expectPlay(['m1'], audio: 1, subtitle: 2);
  });

  testWidgets('movie resume', (tester) async {
    final api = _ItemsApi(withPosition(_video('mr')));
    final state = await pumpRow(tester, api);
    await launch(
      tester,
      () => state.playItem(state.context, state.viewModel.item!, resume: true),
    );
    expectPlay(
      ['mr'],
      startPosition: const Duration(minutes: 30),
      audio: 1,
      subtitle: 2,
    );
  });

  testWidgets('movie restart from a resume point', (tester) async {
    final api = _ItemsApi(withPosition(_video('mrs')));
    final state = await pumpRow(tester, api);
    await launch(
      tester,
      () => state.playItem(state.context, state.viewModel.item!),
    );
    expectPlay(['mrs'], audio: 1, subtitle: 2);
  });

  testWidgets('movie with an intro', (tester) async {
    final api = _ItemsApi(_video('mi'))
      ..intros.add(_video('intro1', type: 'Trailer'));
    final state = await pumpRow(tester, api);
    await launch(
      tester,
      () => state.playItem(state.context, state.viewModel.item!),
    );
    expectPlay(['intro1', 'mi']);
  });

  testWidgets('movie with a second part', (tester) async {
    final api = _ItemsApi({..._video('mp'), 'PartCount': 2})
      ..parts.add(_video('mp-part2'));
    final state = await pumpRow(tester, api);
    await launch(
      tester,
      () => state.playItem(state.context, state.viewModel.item!),
    );
    expectPlay(['mp', 'mp-part2'], audio: 1, subtitle: 2);
  });

  testWidgets('episode', (tester) async {
    final api = _ItemsApi(_video('e2', type: 'Episode', index: 2))
      ..episodes.addAll([
        _video('e1', type: 'Episode', index: 1),
        _video('e2', type: 'Episode', index: 2),
        _video('e3', type: 'Episode', index: 3),
      ]);
    final state = await pumpRow(tester, api);
    await launch(
      tester,
      () => state.playItem(state.context, state.viewModel.item!),
    );
    expectPlay(['e1', 'e2', 'e3'], startIndex: 1, audio: 1, subtitle: 2);
  });

  Map<String, dynamic> boxSet() => {
    'Id': 'box1',
    'Name': 'box1',
    'Type': 'BoxSet',
    'ServerId': 'server-1',
    'IsFolder': true,
    'ChildCount': 3,
  };

  testWidgets('boxset play', (tester) async {
    final api = _ItemsApi(boxSet())
      ..children.addAll([_video('m1'), _video('m2'), _video('m3')]);
    final state = await pumpRow(tester, api);
    await launch(
      tester,
      () => state.playItem(state.context, state.viewModel.item!),
    );
    expectPlay(['m1', 'm2', 'm3'], audio: 1, subtitle: 2);
  });

  testWidgets('boxset shuffle', (tester) async {
    final api = _ItemsApi(boxSet())
      ..children.addAll([_video('m1'), _video('m2'), _video('m3')]);
    final state = await pumpRow(tester, api);
    await launch(
      tester,
      () async => state.shuffleItem(state.context, state.viewModel.item!),
    );
    expect(manager.plays, hasLength(1));
    expect(manager.plays.single.ids.toSet(), {'m1', 'm2', 'm3'});
    expect(manager.plays.single.audio, isNull);
  });

  testWidgets('series play', (tester) async {
    final api =
        _ItemsApi({
            'Id': 'series-1',
            'Name': 'series-1',
            'Type': 'Series',
            'ServerId': 'server-1',
            'IsFolder': true,
            'ChildCount': 1,
          })
          ..episodes.addAll([
            _video('e1', type: 'Episode', index: 1),
            _video('e2', type: 'Episode', index: 2),
          ])
          ..children.addAll([
            _video('e1', type: 'Episode', index: 1),
            _video('e2', type: 'Episode', index: 2),
          ]);
    final state = await pumpRow(tester, api);
    await launch(
      tester,
      () => state.playItem(state.context, state.viewModel.item!),
    );
    expectPlay(['e1', 'e2'], audio: 1, subtitle: 2);
  });

  testWidgets('a screen-owned controller plays without a row', (
    tester,
  ) async {
    final api = _ItemsApi(_video('owned-1'));
    await pumpPage(tester, api, (vm) => _Owner(viewModel: vm));
    final owner = tester.state<_OwnerState>(find.byType(_Owner));
    await launch(
      tester,
      () => owner.actions.playItem(owner.context, owner.widget.viewModel.item!),
    );
    expectPlay(['owned-1'], audio: 1, subtitle: 2);
  });

  testWidgets('a screen-owned controller auto plays once the item loads', (
    tester,
  ) async {
    final api = _ItemsApi(_video('owned-2'));
    await pumpPage(
      tester,
      api,
      (vm) => _Owner(viewModel: vm, autoPlay: true),
      loadFirst: false,
    );
    await launch(tester, () async {
      for (var i = 0; i < 40 && manager.plays.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    });
    expectPlay(['owned-2'], audio: 1, subtitle: 2);
  });

  testWidgets('a row auto plays its item once it has loaded', (tester) async {
    final api = _ItemsApi(_video('row-ap'));
    await pumpPage(
      tester,
      api,
      (vm) => vm.item == null
          ? const SizedBox.shrink()
          : DetailActionButtons(
              viewModel: vm,
              itemId: vm.item!.id,
              onSelectedMediaSourceChanged: (_) {},
              autoPlay: true,
            ),
    );
    await launch(tester, () async {
      for (var i = 0; i < 40 && manager.plays.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    });
    expectPlay(['row-ap'], audio: 1, subtitle: 2);
  });

  // Since #358 Classic's album header plays through the same controller
  // as the other styles: Play resumes at the first part-played track.
  _ItemsApi classicAlbum() {
    when(
      () => GetIt.instance<OfflineRepository>().watchItems(),
    ).thenAnswer((_) => Stream.value(const []));
    Map<String, dynamic> track(String id, int n, {int ticks = 0}) => {
      'Id': id,
      'Name': id,
      'Type': 'Audio',
      'MediaType': 'Audio',
      'ServerId': 'server-1',
      'IndexNumber': n,
      'AlbumId': 'album-c',
      'UserData': {
        'Played': false,
        'IsFavorite': false,
        'PlaybackPositionTicks': ticks,
      },
    };
    final tracks = [
      track('c1', 1),
      track('c2', 2, ticks: 100000000),
      track('c3', 3),
    ];
    return _ItemsApi({
        'Id': 'album-c',
        'Name': 'album-c',
        'Type': 'MusicAlbum',
        'ServerId': 'server-1',
        'IsFolder': true,
        'ChildCount': 3,
        'UserData': {'Played': false, 'IsFavorite': false, 'PlayedPercentage': 40},
      })
      ..children.addAll(tracks)
      ..episodes.addAll(tracks);
  }

  Future<void> tapAndLaunch(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).first);
    await launch(tester, () async {
      for (var i = 0; i < 40 && manager.plays.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    });
  }

  testWidgets('classic album play resumes at the part-played track', (
    tester,
  ) async {
    await pumpPage(
      tester,
      classicAlbum(),
      (vm) => classicDetailContentForTesting(viewModel: vm, prefs: prefs),
      scroll: false,
    );
    await tapAndLaunch(tester, 'Play');
    expect(manager.plays, hasLength(1));
    expect(manager.plays.single.ids, ['c1', 'c2', 'c3']);
    expect(manager.plays.single.startIndex, 1);
  });

  testWidgets('classic album shuffle plays every track', (tester) async {
    await pumpPage(
      tester,
      classicAlbum(),
      (vm) => classicDetailContentForTesting(viewModel: vm, prefs: prefs),
      scroll: false,
    );
    await tapAndLaunch(tester, 'Shuffle');
    expect(manager.plays, hasLength(1));
    expect(manager.plays.single.ids.toSet(), {'c1', 'c2', 'c3'});
  });

  testWidgets('a playlist of tracks opens the audio player', (tester) async {
    Map<String, dynamic> track(String id, int n) => {
      'Id': id,
      'Name': id,
      'Type': 'Audio',
      'MediaType': 'Audio',
      'ServerId': 'server-1',
      'IndexNumber': n,
    };
    // No MediaType on the playlist itself, as some servers send it.
    final api = _ItemsApi({
      'Id': 'pl-1',
      'Name': 'pl-1',
      'Type': 'Playlist',
      'ServerId': 'server-1',
      'IsFolder': true,
    })..children.addAll([track('p1', 1), track('p2', 2)]);
    final state = await pumpRow(tester, api);
    expect(state.viewModel.tracks, isNotEmpty);
    await launch(
      tester,
      () => state.playItem(state.context, state.viewModel.item!),
    );
    expect(manager.plays, hasLength(1));
    expect(find.text('audio player'), findsOneWidget);
  });

  testWidgets('album play', (tester) async {
    Map<String, dynamic> track(String id, int n) => {
      'Id': id,
      'Name': id,
      'Type': 'Audio',
      'MediaType': 'Audio',
      'ServerId': 'server-1',
      'IndexNumber': n,
      'AlbumId': 'album1',
    };
    final api = _ItemsApi({
      'Id': 'album1',
      'Name': 'album1',
      'Type': 'MusicAlbum',
      'ServerId': 'server-1',
      'IsFolder': true,
    })..children.addAll([track('t1', 1), track('t2', 2)]);
    final state = await pumpRow(tester, api);
    await launch(
      tester,
      () => state.playItem(state.context, state.viewModel.item!),
    );
    expectPlay(['t1', 't2']);
  });
}

/// A screen that owns its detail actions with no button row, as Kids does.
class _Owner extends StatefulWidget {
  const _Owner({required this.viewModel, this.autoPlay = false});

  final ItemDetailViewModel viewModel;
  final bool autoPlay;

  @override
  State<_Owner> createState() => _OwnerState();
}

class _OwnerState extends State<_Owner> {
  late final actions = DetailActionController(
    DetailActionStateHost(
      this,
      viewModel: widget.viewModel,
      readItemId: () => widget.viewModel.item?.id,
    ),
  );

  @override
  void initState() {
    super.initState();
    actions.attach(autoPlay: widget.autoPlay);
  }

  @override
  void dispose() {
    actions.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
