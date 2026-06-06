import 'package:flutter/widgets.dart';

class ResponsiveUtils {
  ResponsiveUtils._();

  static bool isCompact(BuildContext context) {
    return MediaQuery.of(context).size.width < 320;
  }

  static bool isNarrow(BuildContext context) {
    return MediaQuery.of(context).size.width < 375;
  }

  static bool isNormal(BuildContext context) {
    return MediaQuery.of(context).size.width >= 375 &&
        MediaQuery.of(context).size.width < 600;
  }

  static bool isTablet(BuildContext context) {
    return MediaQuery.of(context).size.shortestSide >= 600;
  }

  static bool isDesktop(BuildContext context) {
    return MediaQuery.of(context).size.shortestSide >= 1024;
  }

  static double getSpacing(BuildContext context) {
    if (isCompact(context)) return 4;
    if (isNarrow(context)) return 6;
    return 8;
  }

  static double getHorizontalPadding(BuildContext context) {
    if (isCompact(context)) return 4;
    if (isNarrow(context)) return 6;
    return 8;
  }

  static double getVerticalPadding(BuildContext context) {
    if (isCompact(context)) return 6;
    return 8;
  }

  static double getTextScaleFactor(BuildContext context) {
    if (isCompact(context)) return 0.9;
    if (isNarrow(context)) return 0.95;
    return 1.0;
  }
}