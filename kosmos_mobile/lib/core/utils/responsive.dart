import 'package:flutter/widgets.dart';

/// Breakpoint oficial de Kosmos WMS: >= 840 dp usa vista de dos paneles.
abstract final class ResponsiveBreakpoints {
  static const double tabletTwoPane = 840.0;

  static bool isTwoPane(BuildContext context) {
    return MediaQuery.sizeOf(context).width >= tabletTwoPane;
  }

  static bool isTwoPaneWidth(double maxWidth) {
    return maxWidth >= tabletTwoPane;
  }
}
