import 'package:flutter/material.dart';

import '../utils/responsive.dart';

/// Distribución adaptable: >= 840 dp muestra dos paneles lado a lado; < 840 dp apila en un solo panel.
class PanelResponsive extends StatelessWidget {
  const PanelResponsive({
    super.key,
    required this.leftPanel,
    required this.rightPanel,
    this.leftFlex = 5,
    this.rightFlex = 4,
    this.gap = 16,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget leftPanel;
  final Widget rightPanel;
  final int leftFlex;
  final int rightFlex;
  final double gap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (ResponsiveBreakpoints.isTwoPaneWidth(constraints.maxWidth)) {
          return Padding(
            padding: padding,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: leftFlex, child: leftPanel),
                SizedBox(width: gap),
                Expanded(flex: rightFlex, child: rightPanel),
              ],
            ),
          );
        }

        return SingleChildScrollView(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              rightPanel,
              SizedBox(height: gap),
              leftPanel,
            ],
          ),
        );
      },
    );
  }
}
