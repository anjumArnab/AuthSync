# AuthSync

A comprehensive Flutter authentication app with Firebase integration with custom multi-account switching functionality which overcomes Firebase's native single-account limitation.

## Features

- **Standard Authentication**: Email/Password, Google, Facebook, Phone
- **Account Management**: Sign up, Password reset, Email verification, Account deletion
- **Multi-Account System**: Custom implementation for multiple account switching
- **Secure Storage**: Encrypted local storage with automatic token cleanup
- **Server Integration**: Node.js backend with Firebase Admin SDK

## Preview
![AuthSync](assets/authsync.gif)


## Architecture Overview

```mermaid
flowchart TD
    A[User Action] --> B{Action Type}
    
    B -->|New Login| C[AuthService.signInWithEmail/Phone/etc]
    B -->|Switch Account| D[AuthService.switchToAccount]
    
    C --> E[Firebase Auth Login]
    E --> F{Login Success?}
    F -->|No| G[Return Error]
    F -->|Yes| H[AuthService.addCurrentAccountToStorage]
    
    D --> I[MultiAccountManager.switchToAccount]
    I --> J[AccountStorageService.getAccount]
    
    H --> K[MultiAccountManager.addCurrentAccountToStorage]
    J --> L{Token Valid?<br/>isTokenLikelyExpired}
    
    K --> M[CustomTokenService.generateCustomToken]
    L -->|Invalid/Expired| M
    L -->|Valid| N[Firebase Auth<br/>signInWithCustomToken]
    
    M --> O[Node.js Server<br/>POST /api/generateCustomToken]
    O --> P[Firebase Admin SDK<br/>createCustomToken]
    P --> Q[Token Generated]
    
    Q --> R{First Time Storage?}
    R -->|Yes| S[Create StoredAccount Object]
    R -->|No| T[AccountStorageService.updateAccountToken]
    
    S --> U[AccountStorageService.storeAccount]
    T --> N
    U --> V[Flutter Secure Storage<br/>Encrypted Save]
    
    V --> W[AccountStorageService.setActiveAccount]
    N --> W
    
    W --> X[AccountStorageService.updateLastUsed]
    X --> Y[Process Complete]

    style C fill:#e1f5fe
    style D fill:#e8f5e8  
    style M fill:#fff3e0
    style O fill:#fce4ec
```

## Project Structure

```
lib/
├─ main.dart                  # Firebase init, service locator, routes
├─ core/
│  ├─ constants/              # ApiConstants (base URL, paths, timeout)
│  ├─ network/                # ApiClient + ApiException
│  ├─ routing/                # RouteHelper: GoRouter config, auth redirect, navigation helpers
│  └─ di/                     # get_it service locator
├─ features/
│  ├─ auth/                   # AuthService, sign-in / sign-up / verification pages
│  ├─ accounts/               # Multi-account switching (manager, storage, provider)
│  ├─ token/                  # CustomTokenService + server response models
│  ├─ profile/                # Profile, email, password, delete-account pages
│  └─ home/
└─ shared/widgets/            # Reusable buttons and snack bars
authsync-server/
├─ server.js                  # Entry point (init Firebase, listen)
└─ src/
   ├─ app.js                  # Express app (helmet, CORS, rate limit, routes)
   ├─ config/firebase.js      # Admin SDK setup
   ├─ middleware/             # ID-token verification, 404 / error handlers
   └─ routes/                 # /health and /api routes
```

## Server Setup

### Prerequisites
- Node.js 18+
- Firebase Project with Admin SDK and Service Account Key

### Installation

1. **Install dependencies**
```bash
cd authsync-server
npm install
```

2. **Environment Setup**
Copy `.env.example` to `.env` and fill it in:
```env
PORT=3000
NODE_ENV=production
FIREBASE_PROJECT_ID=your-project-id
FIREBASE_SERVICE_ACCOUNT_KEY={"type":"service_account",...}
CORS_ORIGINS=https://your-web-app.example.com
```
`CORS_ORIGINS` is a comma-separated allow-list for browser clients. Native mobile
apps are unaffected. If unset, any origin is allowed outside production and none in
production.

3. **Service Account Key**
- Download from Firebase Console > Project Settings > Service Accounts
- Either place it as `serviceAccountKey.json` next to `server.js`, or set it in `.env`

4. **Start Server**
```bash
npm start        # production
npm run dev      # auto-reload with nodemon
npm test         # smoke tests
```

### API Endpoints
All `/api` routes require `Authorization: Bearer <Firebase ID token>`.

- `GET /health` - Health check (no auth)
- `POST /api/generateCustomToken` - Generate a custom token for your own UID
- `GET /api/userProfile/:uid` - Get your user profile

## Flutter Setup

```bash
flutter pub get
flutter run
```

The app finds the server automatically: `http://10.0.2.2:3000` on the Android
emulator and `http://localhost:3000` elsewhere. Point it at another server with:

```bash
flutter run --dart-define=API_BASE_URL=https://your-server.example.com
```

### Usage Example

Services are registered in `lib/core/di/service_locator.dart` and resolved with `sl`:

```dart
final authService = sl<AuthService>();

// Sign in and store account
await authService.signInWithEmail(
  email: 'user@example.com',
  password: 'password',
  addToStorage: true,
  accountLabel: 'Work Account',
);

// Switch accounts
final response = await authService.switchToAccount(uid);
if (response.result == AccountSwitchResult.success) {
  // Account switched successfully
}

// Get all stored accounts
final accounts = await authService.getAllStoredAccounts();
```

### Testing
```bash
flutter analyze
flutter test
```

## Security Features

- **Token Encryption**: Local storage with `flutter_secure_storage`
- **Server Validation**: Every `/api` route verifies the Firebase ID token and that it belongs to the requested UID
- **Rate Limiting**: 100 requests per 15 minutes per IP
- **Auto Cleanup**: Expired tokens removed automatically
- **Secure Headers**: Helmet.js security middleware
- **CORS**: Configurable origin allow-list

## Key Classes

| Class | Purpose |
|-------|---------|
| `RouteHelper` | Route paths, `GoRouter` setup with auth redirect, typed navigation helpers |
| `ApiClient` | HTTP wrapper: base URL, auth header, timeout, typed `ApiException` errors |
| `AuthService` | Main authentication interface |
| `MultiAccountManager` | Account switching logic |
| `AccountStorageService` | Encrypted local storage |
| `CustomTokenService` | Server communication via `ApiClient` |
| `AuthProvider` | App-wide auth state (current user); the router redirects based on it |
| Screen providers | One `ChangeNotifier` per screen (accounts, profile, sign-in, sign-up, phone, email verification, password and email changes, delete account) holding loading state and actions; pages keep only controllers and UI |
