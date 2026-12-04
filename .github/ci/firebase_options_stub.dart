// CI-only placeholder for the git-ignored lib/firebase_options.dart.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => const FirebaseOptions(
        apiKey: 'ci-placeholder',
        appId: 'ci-placeholder',
        messagingSenderId: '0',
        projectId: 'ci-placeholder',
      );
}
