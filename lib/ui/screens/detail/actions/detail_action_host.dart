import 'package:flutter/widgets.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/viewmodels/item_detail_view_model.dart';

/// What the detail action logic needs from the widget it acts for: a context
/// to show dialogs and push routes from, whether that widget is still
/// mounted, and the page's item and version.
///
/// [DetailActionBarState] hosts the controller it makes for itself;
/// a screen that owns one uses [DetailActionStateHost].
abstract interface class DetailActionHost {
  BuildContext get context;
  bool get mounted;
  ItemDetailViewModel get viewModel;
  String? get itemId;
  String? get selectedMediaSourceId;
  ValueChanged<String?> get onSelectedMediaSourceChanged;
  List<AggregatedItem>? get playlistTracksOverride;
}

/// The host for a screen that runs the detail actions itself instead of
/// through a button row: Kids, each Marquee item, Nouveau and the
/// [DetailPage] styles. The context comes from [state]; the item and version
/// are read through callbacks, so they follow the screen's current values.
class DetailActionStateHost implements DetailActionHost {
  DetailActionStateHost(
    this.state, {
    required this.viewModel,
    this.readItemId,
    this.readSelectedMediaSourceId,
    this.onSourceChanged,
    this.readPlaylistTracksOverride,
  });

  final State state;
  @override
  final ItemDetailViewModel viewModel;
  final String? Function()? readItemId;
  final String? Function()? readSelectedMediaSourceId;
  final ValueChanged<String?>? onSourceChanged;
  final List<AggregatedItem>? Function()? readPlaylistTracksOverride;

  @override
  BuildContext get context => state.context;
  @override
  bool get mounted => state.mounted;
  @override
  String? get itemId => readItemId?.call();
  @override
  String? get selectedMediaSourceId => readSelectedMediaSourceId?.call();
  @override
  ValueChanged<String?> get onSelectedMediaSourceChanged =>
      onSourceChanged ?? (_) {};
  @override
  List<AggregatedItem>? get playlistTracksOverride =>
      readPlaylistTracksOverride?.call();
}
