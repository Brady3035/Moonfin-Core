import '../../../../data/models/aggregated_item.dart';
import '../../../../data/viewmodels/item_detail_view_model.dart';
import '../../../../data/viewmodels/seerr_media_detail_view_model.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../preference/detail_section_layout.dart';
import '../../../../preference/user_preferences.dart';
import '../../../widgets/seerr/seerr_item_status.dart';

/// Resolved Seerr state and per-section visibility flags for a detail screen.
typedef DetailSeerrSections = ({
  SeerrMediaDetailState? state,
  SeerrDetailPieces pieces,
});

/// A collection's own titles split into its movies, shows and the rest, with
/// the ones the library lacks slotted in when Seerr may show them. Kids Mode
/// keeps to the library, since Seerr's titles have had no rating check.
/// Anything that isn't a collection has none.
List<(String, String, List<AggregatedItem>)> collectionGroups(
  ItemDetailViewModel vm,
  UserPreferences prefs,
  AppLocalizations l10n,
) => DetailSectionCatalog.resolveCollectionGroups(vm, prefs, l10n);

/// What a collection's titles go by: its one kind when it holds only movies
/// or only shows, and Items otherwise.
String collectionLabel(
  List<(String, String, List<AggregatedItem>)> groups,
  AppLocalizations l10n,
) => switch (groups) {
  [('movies' || 'series', final title, _)] => title,
  _ => l10n.items,
};

/// Shared data-first section resolvers used across all detail styles (Seerr
/// sections and BoxSet collection grouping).
abstract final class DetailSectionCatalog {
  /// Resolves the Seerr tab state and visible [SeerrDetailPieces] in one call.
  /// When [enabled] is false, returns a null state and empty pieces.
  static DetailSeerrSections resolveSeerrSections(
    ItemDetailViewModel vm,
    DetailSectionVisibility visibility,
    AppLocalizations l10n, {
    bool enabled = true,
  }) {
    final state = enabled ? seerrItemTabState(vm) : null;
    final pieces = SeerrDetailPieces.resolve(state, visibility, l10n);
    return (state: state, pieces: pieces);
  }

  /// Whether Seerr's missing collection items should be merged into a BoxSet.
  static bool showsMissingCollectionItems(
    UserPreferences prefs, {
    bool respectKidsMode = true,
  }) =>
      prefs.get(UserPreferences.seerrShowMissingCollectionItems) &&
      (!respectKidsMode || !prefs.get(UserPreferences.kidsModeEnabled));

  /// Returns `vm.collectionItems`, with `vm.missingCollectionItems` merged in
  /// release order when enabled by preferences.
  static List<AggregatedItem> mergedCollectionItems(
    ItemDetailViewModel vm,
    UserPreferences prefs, {
    bool respectKidsMode = true,
  }) => showsMissingCollectionItems(prefs, respectKidsMode: respectKidsMode)
      ? mergeMissingByReleaseOrder(
          vm.collectionItems,
          vm.missingCollectionItems,
        )
      : vm.collectionItems;

  /// Sorts items chronologically by premiere date (falling back to production
  /// year), then alphabetically by lowercase name.
  static int compareByReleaseDate(AggregatedItem a, AggregatedItem b) {
    final aDate =
        a.premiereDate ??
        (a.productionYear != null ? DateTime(a.productionYear!) : null);
    final bDate =
        b.premiereDate ??
        (b.productionYear != null ? DateTime(b.productionYear!) : null);
    if (aDate == null && bDate == null) {
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    }
    if (aDate == null) return 1;
    if (bDate == null) return -1;
    final byDate = aDate.compareTo(bDate);
    if (byDate != 0) return byDate;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  /// Groups an already-merged list of collection [items] into
  /// `('movies' | 'series' | 'other', label, items)`.
  static List<(String, String, List<AggregatedItem>)> groupCollectionItems(
    List<AggregatedItem> items,
    AppLocalizations l10n, {
    String? otherLabel,
  }) {
    final movies = items.where((i) => i.type == 'Movie').toList();
    final series = items.where((i) => i.type == 'Series').toList();
    final other = items
        .where((i) => i.type != 'Movie' && i.type != 'Series')
        .toList();
    return [
      if (movies.isNotEmpty) ('movies', l10n.movies, movies),
      if (series.isNotEmpty) ('series', l10n.series, series),
      if (other.isNotEmpty) ('other', otherLabel ?? l10n.other, other),
    ];
  }

  /// Splits a BoxSet's items into `('movies' | 'series' | 'other', label, items)`.
  ///
  /// When [mergePerKind] is false (default), missing collection items are merged
  /// into `vm.collectionItems` before splitting. When [mergePerKind] is true,
  /// owned movies/series are sorted with [sortMovies]/[sortSeries] first and
  /// missing movies/series are merged per kind, while `other` keeps owned items.
  static List<(String, String, List<AggregatedItem>)> resolveCollectionGroups(
    ItemDetailViewModel vm,
    UserPreferences prefs,
    AppLocalizations l10n, {
    bool respectKidsMode = true,
    bool requireBoxSetType = true,
    bool mergePerKind = false,
    int Function(AggregatedItem, AggregatedItem)? sortMovies,
    int Function(AggregatedItem, AggregatedItem)? sortSeries,
    int Function(AggregatedItem, AggregatedItem)? sortOther,
    String? otherLabel,
  }) {
    assert(
      mergePerKind ||
          (sortMovies == null && sortSeries == null && sortOther == null),
      'sortMovies/sortSeries/sortOther require mergePerKind: true',
    );
    if (requireBoxSetType && vm.item?.type != 'BoxSet') return const [];
    final showMissing = showsMissingCollectionItems(
      prefs,
      respectKidsMode: respectKidsMode,
    );

    if (!mergePerKind) {
      final items = mergedCollectionItems(
        vm,
        prefs,
        respectKidsMode: respectKidsMode,
      );
      return groupCollectionItems(items, l10n, otherLabel: otherLabel);
    }

    final libraryMovies = vm.collectionItems
        .where((i) => i.type == 'Movie')
        .toList();
    if (sortMovies != null) libraryMovies.sort(sortMovies);
    final missingMovies = vm.missingCollectionItems
        .where((i) => i.type == 'Movie')
        .toList();
    final movies = showMissing
        ? mergeMissingByReleaseOrder(libraryMovies, missingMovies)
        : libraryMovies;

    final librarySeries = vm.collectionItems
        .where((i) => i.type == 'Series')
        .toList();
    if (sortSeries != null) librarySeries.sort(sortSeries);
    final missingSeries = vm.missingCollectionItems
        .where((i) => i.type == 'Series')
        .toList();
    final series = showMissing
        ? mergeMissingByReleaseOrder(librarySeries, missingSeries)
        : librarySeries;

    final other = vm.collectionItems
        .where((i) => i.type != 'Movie' && i.type != 'Series')
        .toList();
    if (sortOther != null) other.sort(sortOther);

    return [
      if (movies.isNotEmpty) ('movies', l10n.movies, movies),
      if (series.isNotEmpty) ('series', l10n.series, series),
      if (other.isNotEmpty) ('other', otherLabel ?? l10n.other, other),
    ];
  }
}
