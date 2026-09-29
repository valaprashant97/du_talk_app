import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

class RouteLogMiddleware extends GetMiddleware {
  @override
  int? get priority => 2;

  @override
  GetPage? onPageCalled(GetPage? page) {
    if (kDebugMode) {
      debugPrint('[RouteLogMiddleware] Navigating to page: ${page?.name}');
    }
    return super.onPageCalled(page);
  }

  @override
  Widget onPageBuilt(Widget page) {
    if (kDebugMode) {
      debugPrint('[RouteLogMiddleware] Built page: ${page.runtimeType}');
    }
    return super.onPageBuilt(page);
  }

  @override
  void onPageDispose() {
    if (kDebugMode) {
      debugPrint('[RouteLogMiddleware] Page disposed');
    }
    super.onPageDispose();
  }
}
