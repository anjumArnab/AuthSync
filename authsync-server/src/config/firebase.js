const admin = require('firebase-admin');

/**
 * Initializes the Firebase Admin SDK from FIREBASE_SERVICE_ACCOUNT_KEY (JSON
 * string) or, as a fallback, a local serviceAccountKey.json file.
 * Throws if credentials are missing or invalid.
 */
function initFirebase() {
  const serviceAccount = process.env.FIREBASE_SERVICE_ACCOUNT_KEY
    ? JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT_KEY)
    : require('../../serviceAccountKey.json');

  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
    projectId: process.env.FIREBASE_PROJECT_ID,
  });

  console.log('Firebase Admin SDK initialized successfully');
}

module.exports = { initFirebase };
