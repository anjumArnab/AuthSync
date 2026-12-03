import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import '../../features/accounts/views/accounts_page.dart';
import '../../features/auth/views/create_acc_page.dart';
import '../../features/auth/views/email_verification_page.dart';
import '../../features/auth/views/forgot_password_page.dart';
import '../../features/auth/views/phone_verification_code_page.dart';
import '../../features/auth/views/phone_verification_page.dart';
import '../../features/auth/views/sign_in_page.dart';
import '../../features/home/views/homepage.dart';
import '../../features/profile/views/change_password_page.dart';
import '../../features/profile/views/delete_account_page.dart';
import '../../features/profile/views/profile_page.dart';
import '../../features/profile/views/update_email_page.dart';
import 'go_router_refresh_stream.dart';

/// Arguments for the phone verification code screen, passed as route `extra`.
class PhoneVerificationArgs {
  final String verificationId;
  final String phoneNumber;

  const PhoneVerificationArgs({
    required this.verificationId,
    required this.phoneNumber,
  });
}

/// Single place for route paths, the [GoRouter] configuration (including the
/// auth redirect) and navigation helpers. Pages call the helpers instead of
/// using paths or `Navigator` directly.
class RouteHelper {
  RouteHelper._();

  // ---- Paths ----
  static const String root = '/';
  static const String home = '/home';
  static const String signIn = '/sign-in';
  static const String createAccount = '/create-account';
  static const String forgotPassword = '/forgot-password';
  static const String phoneVerification = '/phone-verification';
  static const String phoneVerificationCode = '/phone-verification-code';
  static const String profile = '/profile';
  static const String accounts = '/account';
  static const String updateEmail = '/update-email';
  static const String changePassword = '/change-password';
  static const String deleteAccount = '/delete-account';
  static const String verifyEmail = '/verify-email';

  /// Screens that need a signed-in user.
  static const Set<String> _protected = {
    profile,
    accounts,
    updateEmail,
    changePassword,
    deleteAccount,
    verifyEmail,
  };

  // ---- Router ----

  /// Builds the app router. Defaults to the live FirebaseAuth session; both
  /// [isLoggedIn] and [authChanges] can be overridden (e.g. in tests).
  static GoRouter createRouter({
    bool Function()? isLoggedIn,
    Stream<dynamic>? authChanges,
  }) {
    final loggedIn =
        isLoggedIn ?? () => FirebaseAuth.instance.currentUser != null;

    return GoRouter(
      initialLocation: root,
      refreshListenable: GoRouterRefreshStream(
        authChanges ?? FirebaseAuth.instance.authStateChanges(),
      ),
      redirect: (context, state) =>
          redirectFor(state.uri.path, isLoggedIn: loggedIn()),
      routes: [
        // Placeholder: always redirected to home or profile.
        GoRoute(
          path: root,
          builder: (context, state) => const SizedBox.shrink(),
        ),
        GoRoute(path: home, builder: (_, __) => const Homepage()),
        GoRoute(path: signIn, builder: (_, __) => const SignInPage()),
        GoRoute(
          path: createAccount,
          builder: (_, __) => const CreateAccountPage(),
        ),
        GoRoute(
          path: forgotPassword,
          builder: (_, __) => const ForgotPasswordPage(),
        ),
        GoRoute(
          path: phoneVerification,
          builder: (_, __) => const PhoneVerificationPage(),
        ),
        GoRoute(
          path: phoneVerificationCode,
          // Without args (e.g. after a restart) go back to the phone form.
          redirect: (context, state) =>
              state.extra is PhoneVerificationArgs ? null : phoneVerification,
          builder: (context, state) {
            final args = state.extra! as PhoneVerificationArgs;
            return PhoneVerificationCodePage(
              verificationId: args.verificationId,
              phoneNumber: args.phoneNumber,
            );
          },
        ),
        GoRoute(path: profile, builder: (_, __) => const ProfilePage()),
        GoRoute(path: accounts, builder: (_, __) => const AccountsPage()),
        GoRoute(
          path: updateEmail,
          builder: (_, __) => const UpdateEmailPage(),
        ),
        GoRoute(
          path: changePassword,
          builder: (_, __) => const ChangePasswordPage(),
        ),
        GoRoute(
          path: deleteAccount,
          builder: (_, __) => const DeleteAccountPage(),
        ),
        GoRoute(
          path: verifyEmail,
          builder: (_, __) => const EmailVerificationPage(),
        ),
      ],
    );
  }

  /// Auth redirect rules. Returns the path to redirect to, or null to stay.
  /// Public screens (sign-in, sign-up, ...) stay reachable while signed in,
  /// because "add another account" opens the sign-in screen.
  @visibleForTesting
  static String? redirectFor(String path, {required bool isLoggedIn}) {
    if (path == root || path == home) {
      return isLoggedIn ? profile : (path == root ? home : null);
    }
    if (!isLoggedIn && _protected.contains(path)) return home;
    return null;
  }

  // ---- Navigation helpers ----

  /// Replace the whole stack (like `pushNamedAndRemoveUntil`).
  static void goHome(BuildContext context) => context.go(home);
  static void goProfile(BuildContext context) => context.go(profile);
  static void goSignIn(BuildContext context) => context.go(signIn);

  /// Push a screen on top of the current one. Screens that report a result
  /// (see [back]) return `true` when something changed.
  static Future<bool?> pushSignIn(BuildContext context) =>
      context.push<bool>(signIn);
  static Future<bool?> pushCreateAccount(BuildContext context) =>
      context.push<bool>(createAccount);
  static Future<bool?> pushForgotPassword(BuildContext context) =>
      context.push<bool>(forgotPassword);
  static Future<bool?> pushPhoneVerification(BuildContext context) =>
      context.push<bool>(phoneVerification);
  static Future<bool?> pushPhoneVerificationCode(
    BuildContext context,
    PhoneVerificationArgs args,
  ) =>
      context.push<bool>(phoneVerificationCode, extra: args);
  static Future<bool?> pushAccounts(BuildContext context) =>
      context.push<bool>(accounts);
  static Future<bool?> pushUpdateEmail(BuildContext context) =>
      context.push<bool>(updateEmail);
  static Future<bool?> pushChangePassword(BuildContext context) =>
      context.push<bool>(changePassword);
  static Future<bool?> pushDeleteAccount(BuildContext context) =>
      context.push<bool>(deleteAccount);
  static Future<bool?> pushVerifyEmail(BuildContext context) =>
      context.push<bool>(verifyEmail);

  /// Replace the current screen with a fresh code screen (e.g. on resend).
  static void replaceWithPhoneVerificationCode(
    BuildContext context,
    PhoneVerificationArgs args,
  ) =>
      context.pushReplacement(phoneVerificationCode, extra: args);

  /// Pop the current screen, optionally returning [result] to the caller.
  static void back(BuildContext context, [bool? result]) => context.pop(result);
}
