// CI-only placeholder for the git-ignored lib/firebase_options.dart.
//
// Used ONLY when the real file cannot be restored from secrets (pull requests
// from forks, where GitHub withholds secrets). It lets `flutter analyze` and
// the unit tests run. It contains no real project values and is never used to
// build the APK.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => const FirebaseOptions(
        apiKey: 'ci-placeholder',
        appId: 'ci-placeholder',
        messagingSenderId: '0',
        projectId: 'ci-placeholder',
      );
}
