import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Standard scaffold wrapper keeping consistent light/dark background and
/// responsive max width across phones and tablets.
class AppScaffold extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;
  final double maxWidth;
  final bool useSafeArea;

  const AppScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.maxWidth = 860,
    this.useSafeArea = true,
  });

  @override
  Widget build(BuildContext context) {
    final content = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: body,
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.background(context),
      appBar: appBar,
      body: useSafeArea ? SafeArea(child: content) : content,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomNavigationBar,
    );
  }
}
