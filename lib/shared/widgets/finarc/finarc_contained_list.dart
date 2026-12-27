import 'package:flutter/material.dart';

/// A list that sits inside a scrolling page. It is as tall as its rows, and
/// past [maxHeight] it scrolls on its own. With [showAll] it never scrolls
/// and shows every row, so only use that for short lists.
class FinarcContainedList extends StatelessWidget {
  const FinarcContainedList({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.maxHeight = 320,
    this.emptyHeight = 164,
    this.separatorHeight = 8,
    this.emptyState,
    this.showAll = false,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double maxHeight;
  final double emptyHeight;
  final double separatorHeight;
  final Widget? emptyState;
  final bool showAll;

  @override
  Widget build(BuildContext context) {
    if (itemCount == 0) {
      return ConstrainedBox(
        constraints: BoxConstraints(minHeight: emptyHeight),
        child: emptyState,
      );
    }

    final list = ListView.separated(
      primary: false,
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: showAll
          ? const NeverScrollableScrollPhysics()
          : const ClampingScrollPhysics(),
      itemCount: itemCount,
      separatorBuilder: (_, _) => SizedBox(height: separatorHeight),
      itemBuilder: itemBuilder,
    );
    if (showAll) return list;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Scrollbar(child: list),
    );
  }
}
