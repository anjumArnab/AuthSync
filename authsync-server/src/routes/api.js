const express = require('express');
const admin = require('firebase-admin');
const verifyFirebaseToken = require('../middleware/verifyFirebaseToken');

const router = express.Router();

// Every /api route requires a valid Firebase ID token.
router.use(verifyFirebaseToken);

// Generate a custom token so the app can switch back to this account later.
router.post('/generateCustomToken', async (req, res) => {
  try {
    const { uid } = req.body;

    if (!uid) {
      return res.status(400).json({
        error: 'Bad Request',
        message: 'UID is required',
      });
    }

    // A user may only request a token for their own UID.
    if (req.user.uid !== uid) {
      return res.status(403).json({
        error: 'Forbidden',
        message: 'You do not have permission to request a custom token for this UID',
      });
    }

    const customToken = await admin.auth().createCustomToken(uid);

    // Log without exposing the token.
    console.log(`Custom token generated for user: ${uid} at ${new Date().toISOString()}`);

    res.json({
      success: true,
      customToken,
      expiresIn: '1h',
    });
  } catch (error) {
    console.error('Error generating custom token:', error);
    res.status(500).json({
      error: 'Internal Server Error',
      message: 'Failed to generate custom token',
      details: process.env.NODE_ENV === 'development' ? error.message : undefined,
    });
  }
});

router.get('/userProfile/:uid', async (req, res) => {
  try {
    const { uid } = req.params;

    if (req.user.uid !== uid && !req.user.admin) {
      return res.status(403).json({
        error: 'Forbidden',
        message: 'Access denied',
      });
    }

    const userRecord = await admin.auth().getUser(uid);

    res.json({
      success: true,
      user: {
        uid: userRecord.uid,
        email: userRecord.email,
        displayName: userRecord.displayName,
        photoURL: userRecord.photoURL,
        emailVerified: userRecord.emailVerified,
        creationTime: userRecord.metadata.creationTime,
        lastSignInTime: userRecord.metadata.lastSignInTime,
      },
    });
  } catch (error) {
    console.error('Error fetching user profile:', error);
    res.status(500).json({
      error: 'Internal Server Error',
      message: 'Failed to fetch user profile',
    });
  }
});

module.exports = router;
