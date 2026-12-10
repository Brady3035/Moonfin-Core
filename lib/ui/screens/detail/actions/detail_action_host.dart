part of '../item_detail_screen.dart';

/// What the detail action logic needs from the widget it acts for: a context
/// to show dialogs and push routes from, whether that widget is still
/// mounted, and the page's item and version.
///
/// [DetailActionButtonsState] is the host for now.
abstract interface class DetailActionHost {
  BuildContext get context;
  bool get mounted;
  ItemDetailViewModel get viewModel;
  String? get itemId;
  String? get selectedMediaSourceId;
  ValueChanged<String?> get onSelectedMediaSourceChanged;
  List<AggregatedItem>? get playlistTracksOverride;
}
