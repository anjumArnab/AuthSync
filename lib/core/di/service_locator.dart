import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../constants/api_constants.dart';
import '../network/api_client.dart';
import '../routing/route_helper.dart';
import '../../features/accounts/data/account_storage_service.dart';
import '../../features/accounts/data/multi_account_manager.dart';
import '../../features/accounts/providers/accounts_provider.dart';
import '../../features/auth/data/auth_service.dart';
import '../../features/profile/providers/profile_provider.dart';
import '../../features/token/data/custom_token_service.dart';

/// Global service locator. Call [setupServiceLocator] once before `runApp`.
final GetIt sl = GetIt.instance;

void setupServiceLocator() {
  // Core
  sl.registerLazySingleton<GoRouter>(() => RouteHelper.createRouter());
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
}
