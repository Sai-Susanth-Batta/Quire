# Quire

A cross-platform Flutter productivity and academic companion app for **Android** and **Windows**, featuring two-way Google Drive synchronization, built-in PDF viewing, custom dark-mode branding, and scheduled local notifications.

> **Built in [Google Antigravity](https://antigravity.google).**

---

## Features

- **Cross-Platform (Android & Windows):** Single Flutter codebase compiled natively to an Android release APK and a Windows desktop executable (`quire.exe`).
- **Two-Way Google Drive Sync:** Uses the minimal `drive.file` scope to store and sync data inside a dedicated `Quire/` folder in Google Drive (with Trash-on-delete so removed items go to Drive Trash instead of being permanently erased).
- **Local Notifications:** Scheduled reminders and morning check-ins powered by `flutter_local_notifications` (including native Windows toast notifications via `flutter_local_notifications_windows`).
- **Built-in PDF Viewer:** Integrated document reading via `pdfrx`.
- **Academic & Task Tracking:** Dedicated screens for Today's Tasks, Calendar, Academics, and Pages using `provider` state management.
- **Custom Branding:** Adaptive Android launcher icons and Windows `.ico` assets generated with `flutter_launcher_icons`.

---

## Tech Stack

| Category | Packages / Tools |
|---|---|
| **Framework** | Flutter (Dart `^3.14.3`) |
| **Environment** | Google Antigravity, VS Code |
| **State Management** | `provider` |
| **Cloud & Auth** | `googleapis`, `googleapis_auth`, `google_sign_in`, `http` |
| **Notifications** | `flutter_local_notifications`, `timezone`, `flutter_timezone` |
| **Documents & Files** | `pdfrx`, `file_picker`, `path_provider` |
| **UI & Utilities** | `material_ui`, `google_fonts`, `intl`, `uuid`, `url_launcher` |
| **Branding** | `flutter_launcher_icons` |

---

## Prerequisites

- **Flutter SDK** with Dart `^3.14.3`
- **Android:** Standard Flutter Android toolchain
- **Windows:** Visual Studio Build Tools with:
  - **Desktop development with C++** workload
  - **C++ ATL for x64/x86 (Latest MSVC)** *(required by `flutter_local_notifications_windows`)*

---

## Getting Started

1. **Install dependencies:**
   ```powershell
   flutter pub get
   ```

2. **Generate app icons (Android & Windows):**
   ```powershell
   dart run flutter_launcher_icons
   ```

---

## OAuth Configuration

OAuth credentials are injected at build time using `--dart-define` so no secrets are hardcoded in the repository.

In **Google Cloud Console** (with the **Google Drive API** enabled), create three OAuth 2.0 Client IDs:
1. **Web application** — passed as `QUIRE_GOOGLE_ANDROID_SERVER_CLIENT_ID` on Android (`google_sign_in` v7+ requires this for `serverClientId`).
2. **Android** — configured with your app package name and SHA-1 signing fingerprint.
3. **Desktop app** — provides `QUIRE_GOOGLE_DESKTOP_CLIENT_ID` and `QUIRE_GOOGLE_DESKTOP_CLIENT_SECRET` for Windows.

---

## Build Commands (PowerShell)

### Android (Release APK)

```powershell
flutter build apk --release `
  --dart-define=QUIRE_GOOGLE_ANDROID_SERVER_CLIENT_ID=YOUR_WEB_CLIENT_ID.apps.googleusercontent.com
```

Output:
```text
build\app\outputs\flutter-apk\app-release.apk
```

### Windows (Release `.exe`)

```powershell
flutter build windows --release `
  --dart-define=QUIRE_GOOGLE_DESKTOP_CLIENT_ID=YOUR_WINDOWS_CLIENT_ID.apps.googleusercontent.com `
  --dart-define=QUIRE_GOOGLE_DESKTOP_CLIENT_SECRET=YOUR_WINDOWS_CLIENT_SECRET
```

Output:
```text
build\windows\x64\runner\Release\quire.exe
```

> **Note:** Keep `quire.exe` inside the `Release\` folder alongside all generated `.dll` files and the `data\` directory.

### Adding Quire to the Windows Start Menu
1. Right-click `build\windows\x64\runner\Release\quire.exe` → **Create shortcut**, and rename it to **Quire**.
2. Press `Win + R`, enter `shell:programs`, and press **Enter**.
3. Move the **Quire** shortcut into that folder. Future rebuilds overwrite `quire.exe` in place, so the shortcut stays up to date automatically.

---

## Notes & Troubleshooting

- **`clientConfigurationError` on Android:** Ensure you pass a **Web application** OAuth Client ID via `--dart-define=QUIRE_GOOGLE_ANDROID_SERVER_CLIENT_ID=...`.
- **`Cannot open include file: 'atlbase.h'` on Windows:** Open Visual Studio Installer → **Modify** Build Tools → enable **C++ ATL for x64/x86 (Latest MSVC)**.
- **Android Notifications:** On devices with aggressive battery management (such as Realme UI), allow background activity for Quire so scheduled reminders fire reliably.
- **Persistent Windows Sign-In:** Because desktop OAuth uses `googleapis_auth` loopback consent, credentials must be persisted locally (e.g., via `flutter_secure_storage`) if you want sessions to survive app restarts.
