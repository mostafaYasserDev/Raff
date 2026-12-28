import 'package:flutter/widgets.dart';

class LayoutBreakpoints {
  const LayoutBreakpoints._();

  static const double tablet = 640;
  static const double desktop = 1024;

  static bool isTablet(BuildContext context) {
    return MediaQuery.sizeOf(context).width >= tablet;
  }

  static bool isDesktop(BuildContext context) {
    return MediaQuery.sizeOf(context).width >= desktop;
  }

  /// Calculates responsive book grid column count for phones and tablets.
  static int gridColumns(double width) {
    if (width >= 1100) return 5;
    if (width >= 820) return 4;
    if (width >= 560) return 3;
    return 2;
  }
}
