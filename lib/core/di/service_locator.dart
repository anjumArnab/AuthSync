import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../constants/api_constants.dart';
import '../network/api_client.dart';
import '../routing/route_helper.dart';
import '../../features/accounts/data/account_storage_service.dart';
import '../../features/accounts/data/multi_account_manager.dart';
import '../../features/accounts/providers/accounts_provider.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/providers/create_account_provider.dart';
import '../../features/auth/providers/email_verification_provider.dart';
import '../../features/auth/providers/forgot_password_provider.dart';
import '../../features/auth/providers/phone_verification_provider.dart';
import '../../features/auth/providers/sign_in_provider.dart';
import '../../features/auth/data/auth_service.dart';
import '../../features/profile/providers/change_password_provider.dart';
import '../../features/profile/providers/delete_account_provider.dart';
import '../../features/profile/providers/profile_provider.dart';
import '../../features/profile/providers/update_email_provider.dart';
import '../../features/token/data/custom_token_service.dart';

/// Global service locator. Call [setupServiceLocator] once before `runApp`.
final GetIt sl = GetIt.instance;

void setupServiceLocator() {
  // Core
  sl.registerLazySingleton<ApiClient>(
    () => ApiClient(baseUrl: ApiConstants.baseUrl),
  );

  // Services
  sl.registerLazySingleton<CustomTokenService>(
    () => CustomTokenService(apiClient: sl<ApiClient>()),
  );
  sl.registerLazySingleton<AccountStorageService>(
    () => AccountStorageService(),
  );
  sl.registerLazySingleton<MultiAccountManager>(
    () => MultiAccountManager(
      storageService: sl<AccountStorageService>(),
      tokenService: sl<CustomTokenService>(),
    ),
  );
  sl.registerLazySingleton<AuthService>(
    () => AuthService(sl<MultiAccountManager>()),
  );

  // Providers (state holders): one instance per screen, so factories.
  sl.registerFactory<AccountsProvider>(
      () => AccountsProvider(sl<AuthService>()));
  sl.registerFactory<ProfileProvider>(() => ProfileProvider(sl<AuthService>()));

  // App-wide auth state; the router redirects based on it.
  sl.registerLazySingleton<AuthProvider>(() => AuthProvider(sl<AuthService>()));
  sl.registerLazySingleton<GoRouter>(
    () => RouteHelper.createRouter(
      refresh: sl<AuthProvider>(),
      isLoggedIn: () => sl<AuthProvider>().isLoggedIn,
    ),
  );

  // Form-screen providers. PhoneCodeProvider takes route args, so the page
  // creates it directly.
  sl.registerFactory<SignInProvider>(() => SignInProvider(sl<AuthService>()));
  sl.registerFactory<CreateAccountProvider>(
    () => CreateAccountProvider(sl<AuthService>()),
  );
  sl.registerFactory<ForgotPasswordProvider>(
    () => ForgotPasswordProvider(sl<AuthService>()),
  );
  sl.registerFactory<PhoneVerificationProvider>(
    () => PhoneVerificationProvider(sl<AuthService>()),
  );
  sl.registerFactory<EmailVerificationProvider>(
    () => EmailVerificationProvider(sl<AuthService>()),
  );
  sl.registerFactory<UpdateEmailProvider>(
    () => UpdateEmailProvider(sl<AuthService>()),
  );
  sl.registerFactory<ChangePasswordProvider>(
    () => ChangePasswordProvider(sl<AuthService>()),
  );
  sl.registerFactory<DeleteAccountProvider>(
    () => DeleteAccountProvider(sl<AuthService>()),
  );
}
