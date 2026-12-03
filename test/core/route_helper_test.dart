import 'dart:async';
import 'package:authsync/core/routing/go_router_refresh_stream.dart';
import 'package:authsync/core/routing/route_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RouteHelper.redirectFor', () {
    String? signedOut(String path) =>
        RouteHelper.redirectFor(path, isLoggedIn: false);
    String? signedIn(String path) =>
        RouteHelper.redirectFor(path, isLoggedIn: true);

    test('root goes to home when signed out and profile when signed in', () {
      expect(signedOut(RouteHelper.root), RouteHelper.home);
      expect(signedIn(RouteHelper.root), RouteHelper.profile);
    });

    test('home is the signed-out landing page', () {
      expect(signedOut(RouteHelper.home), isNull);
      expect(signedIn(RouteHelper.home), RouteHelper.profile);
    });

    test('protected screens redirect to home when signed out', () {
      for (final path in [
        RouteHelper.profile,
        RouteHelper.accounts,
        RouteHelper.updateEmail,
        RouteHelper.changePassword,
        RouteHelper.deleteAccount,
        RouteHelper.verifyEmail,
      ]) {
        expect(signedOut(path), RouteHelper.home, reason: path);
        expect(signedIn(path), isNull, reason: path);
      }
    });

    test('public screens stay reachable in both states', () {
      // Sign-in must stay open while signed in: "add another account".
      for (final path in [
        RouteHelper.signIn,
        RouteHelper.createAccount,
        RouteHelper.forgotPassword,
        RouteHelper.phoneVerification,
      ]) {
        expect(signedOut(path), isNull, reason: path);
        expect(signedIn(path), isNull, reason: path);
      }
    });
  });

  test('GoRouterRefreshStream notifies on every stream event', () async {
    final controller = StreamController<int>();
    final refresh = GoRouterRefreshStream(controller.stream);
    var count = 0;
    refresh.addListener(() => count++);

    controller
      ..add(1)
      ..add(2);
    await Future<void>.delayed(Duration.zero);

    expect(count, 2);
    refresh.dispose();
    await controller.close();
  });
}
