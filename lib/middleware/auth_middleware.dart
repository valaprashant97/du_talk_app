import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

class AuthMiddleware extends GetMiddleware {
  @override
  int? get priority => 1;

  @override
  RouteSettings? redirect(String? route) {
    if (kDebugMode) {
      debugPrint('[AuthMiddleware] Evaluating access control for route: $route');
    }
    return null;
  }
}
