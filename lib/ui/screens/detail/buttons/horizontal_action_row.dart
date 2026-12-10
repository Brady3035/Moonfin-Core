
import 'package:flutter/material.dart';

import '../../../../util/platform_detection.dart';
import '../detail_layout_metrics.dart';

class HorizontalActionRow extends StatefulWidget {
  final List<Widget> children;
  final double spacing;
  final double? buttonWidth;
  final AlignmentGeometry alignment;
  final CrossAxisAlignment crossAxisAlignment;

  const HorizontalActionRow({
    super.key,
    required this.children,
    required this.spacing,
    this.buttonWidth,
    this.alignment = AlignmentDirectional.centerStart,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  @override
  State<HorizontalActionRow> createState() => _HorizontalActionRowState();
}

class _HorizontalActionRowState extends State<HorizontalActionRow> {
  final ScrollController _scrollController = ScrollController();
  bool _canScrollLeft = false;
  bool _canScrollRight = false;
  bool _hasOverflow = false;
  int _fitCount = 1;
  double _effectiveButtonWidth = 108.0;
  Key? _focusedChildKey;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateScrollMetrics);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollMetrics());
  }

  @override
  void didUpdateWidget(covariant HorizontalActionRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateScrollMetrics();
      // A focused button shifts when the ones before it come and go, and it's
      // only scrolled to when focus moves, so it could slide out of view.
      final key = _focusedChildKey;
      if (key == null) return;
      final index = widget.children.indexWhere((child) => child.key == key);
      if (index >= 0) _scrollToIndex(index);
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_updateScrollMetrics);
    _scrollController.dispose();
    super.dispose();
  }

  void _updateScrollMetrics() {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (!position.hasContentDimensions) return;
    final maxScroll = position.maxScrollExtent;
    final hasOverflow = maxScroll > 0;
    final canLeft = position.pixels > 0;
    final canRight = position.pixels < maxScroll;
    if (hasOverflow != _hasOverflow ||
        canLeft != _canScrollLeft ||
        canRight != _canScrollRight) {
      setState(() {
        _hasOverflow = hasOverflow;
        _canScrollLeft = canLeft;
        _canScrollRight = canRight;
      });
    }
  }

  void _scrollToIndex(int index) {
    if (!mounted || !_scrollController.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) _scrollToIndex(index);
      });
      return;
    }
    final stride = _effectiveButtonWidth + widget.spacing;
    final visibleContentWidth =
        _fitCount * _effectiveButtonWidth + (_fitCount - 1) * widget.spacing;
    final currentOffset = _scrollController.offset;
    final bStart = index * stride;
    final bEnd = bStart + _effectiveButtonWidth;

    if (bStart >= currentOffset - 1.0 &&
        bEnd <= currentOffset + visibleContentWidth + 1.0) {
      return;
    }

    double targetOffset;
    if (bEnd > currentOffset + visibleContentWidth) {
      targetOffset = (index - _fitCount + 1) * stride;
    } else {
      targetOffset = index * stride;
    }

    final maxOffset = _scrollController.position.maxScrollExtent;
    targetOffset = targetOffset.clamp(0.0, maxOffset);

    _scrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _scrollByButtons(int count) {
    if (!_scrollController.hasClients) return;
    final stride = _effectiveButtonWidth + widget.spacing;
    final current = _scrollController.offset;
    final targetIndex = ((current + count * stride) / stride).round();
    final maxOffset = _scrollController.position.maxScrollExtent;
    final maxIndex = (maxOffset / stride).ceil();
    final clampedIndex = targetIndex.clamp(0, maxIndex);
    final target = (clampedIndex * stride).clamp(0.0, maxOffset);
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final showDesktopChevrons =
        _hasOverflow && PlatformDetection.useDesktopUi && !PlatformDetection.isTV;

    final scrollRow = NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        _updateScrollMetrics();
        return false;
      },
      child: SingleChildScrollView(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        physics: PlatformDetection.isTV
            ? const NeverScrollableScrollPhysics()
            : const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: widget.crossAxisAlignment,
            children: [
              for (var i = 0; i < widget.children.length; i++) ...[
                if (i > 0) SizedBox(width: widget.spacing),
                Focus(
                  // Lets a button's element follow it when the ones before it
                  // come and go.
                  key: widget.children[i].key,
                  canRequestFocus: false,
                  skipTraversal: true,
                  onFocusChange: (focused) {
                    final key = widget.children[i].key;
                    if (focused) {
                      _focusedChildKey = key;
                      _scrollToIndex(i);
                    } else if (_focusedChildKey == key) {
                      _focusedChildKey = null;
                    }
                  },
                  child: widget.children[i],
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollMetrics());

        final isMobile = detailIsCompact(context);
        final desktopScale = detailDesktopScale();
        final double bWidth = widget.buttonWidth ??
            (isMobile ? 80.0 : 108.0 * desktopScale);
        final double spacing = widget.spacing;
        _effectiveButtonWidth = bWidth;

        const double horizontalPadding = 14.0;
        const double totalPadding = horizontalPadding * 2;

        final double stride = bWidth + spacing;
        // With no width limit there's nothing to scroll, so every button fits.
        int fitCount = constraints.hasBoundedWidth
            ? ((constraints.maxWidth - totalPadding + spacing) / stride).floor()
            : widget.children.length;
        fitCount = fitCount.clamp(1, widget.children.length);
        _fitCount = fitCount;

        final double snappedInnerWidth =
            fitCount * bWidth + (fitCount - 1) * spacing;
        final double pillWidth = snappedInnerWidth + totalPadding;

        Widget pillRow = scrollRow;
        if (_hasOverflow) {
          pillRow = Container(
            width: pillWidth,
            clipBehavior: Clip.antiAlias,
            padding: const EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.32),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.15),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: scrollRow,
          );
        }

        if (!showDesktopChevrons) {
          return Align(
            alignment: widget.alignment,
            child: pillRow,
          );
        }

        final int chevronStep = fitCount >= 5 ? 3 : (fitCount >= 3 ? 2 : 1);

        return Align(
          alignment: widget.alignment,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: pillWidth,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    Focus(
                      canRequestFocus: false,
                      skipTraversal: true,
                      descendantsAreFocusable: false,
                      child: IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: _canScrollLeft
                            ? () => _scrollByButtons(-chevronStep)
                            : null,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    Focus(
                      canRequestFocus: false,
                      skipTraversal: true,
                      descendantsAreFocusable: false,
                      child: IconButton(
                        icon: const Icon(Icons.chevron_right),
                        onPressed: _canScrollRight
                            ? () => _scrollByButtons(chevronStep)
                            : null,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              pillRow,
            ],
          ),
        );
      },
    );
  }
}
