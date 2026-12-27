import 'package:flutter/material.dart';

import '../../../core/theme/app_layout.dart';
import 'glass.dart';

class FinarcScaffold extends StatelessWidget {
  const FinarcScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.bottomNavigationBar,
    this.safeAreaBottom = true,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final Widget? bottomNavigationBar;
  final bool safeAreaBottom;

  @override
  Widget build(BuildContext context) {
    return GlassBackdrop(
      child: CenteredContent(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: appBar,
          body: SafeArea(
            top: appBar == null,
            bottom: safeAreaBottom,
            child: body,
          ),
          floatingActionButton: floatingActionButton,
          floatingActionButtonLocation: floatingActionButtonLocation,
          bottomNavigationBar: bottomNavigationBar,
        ),
      ),
    );
  }
}
