# Field Visits

A field agent can log a shop visit without signal, close the app and find the visit on the phone when they return. The app saves to SQLite first and automatically retries unsynced visits when Android reports internet access.

**Android · Flutter · MVC · Provider · SQLite**

[**Watch screen recording**](https://drive.google.com/file/d/1ZL7aTw83_Rd4ucEiGvhywO8nt_32c2hK/view?usp=sharing) · Google Drive

## How to run it

1. Install Flutter and the Android SDK. Start an Android emulator or connect a phone with USB debugging enabled. I tested with Flutter 3.47.9, Dart 3.13.7 and an Android 15 emulator.
2. Download Repo from github. Open a terminal in the folder containing `pubspec.yaml`. Run these commands with internet available for the first dependency download.


```sh
flutter doctor
flutter pub get
flutter devices
flutter run
```

3. If Flutter lists multiple devices, select the Android target with `flutter run -d DEVICE_ID`. Replace `DEVICE_ID` with the ID shown by `flutter devices`. The app opens on **Today's Visits**.

No sign-in, API key or backend setup is required. To build an installable debug APK, run `flutter build apk --debug`. The file is written to `build/app/outputs/flutter-apk/app-debug.apk`.

> **What “Synced” means in this demo**  
> Android checks real internet connectivity. A local stub simulates a successful server response after one second. Visits and photos stay on the phone. Clearing app data or uninstalling the app can remove them.

## Two-minute interview demo

For the same counts as the screenshots, use a fresh emulator or a day with no logged visits.

| Step | What to do | What to look for |
| --- | --- | --- |
| 1. Save online | Tap **Log Visit**. Enter **River Road Bakery**, **Order confirmed** and the note **Deliver on Monday**. Tap **Save Visit**. | The app confirms the local save. The card changes to **Synced** without a retry tap. |
| 2. Save offline | Turn off Wi-Fi and mobile data. Wait for **Offline**, then log **Corner Market** with the outcome **Follow up**. Add a photo and save. | The summary shows two visits, one synced and one pending. Both retry controls are disabled. |
| 3. Check persistence | Force-stop the app while offline and reopen **Field Visits** from the launcher. Tap the photo thumbnail. | Both visits are present. The photo opens offline and the second visit is still **Pending**. |
| 4. Reconnect | Restore internet access while the list is open. Leave the retry buttons alone. | The offline message clears. The second card becomes **Synced**, and the total stays at two. |

## Screenshots

These captures use sample visits and the Android emulator’s virtual camera. Compare the last two images to see the same visit before and after reconnecting.

| **1. Start the day** | **2. Record a visit** | **3. Choose a source** |
| :---: | :---: | :---: |
| <img src="docs/screenshots/empty-day.png" width="245" alt="Empty list with the Log Visit button"> | <img src="docs/screenshots/log-visit.png" width="245" alt="River Road Bakery with an order and delivery note"> | <img src="docs/screenshots/photo-options.png" width="245" alt="Take photo and Choose from gallery options"> |

| **4. Check the photo** | **5. Reopen offline** | **6. Reconnect** |
| :---: | :---: | :---: |
| <img src="docs/screenshots/photo-attached.png" width="245" alt="Corner Market with a photo preview and Replace button"> | <img src="docs/screenshots/offline-restart.png" width="245" alt="Two visits after a restart with Corner Market still pending"> | <img src="docs/screenshots/synced.png" width="245" alt="Both visits synced with no duplicate rows"> |

## Features and how they work

| Feature | Behavior |
| --- | --- |
| Today's Visits | The list shows the newest visit first, along with the visit time, outcome, note, photo and sync status. Pull down to reload from SQLite. The date rolls over at local midnight. |
| Log Visit | Shop name and free-text outcome are required. A note and one shop-front photo are optional. The form rejects blank input, records the time automatically and disables Save during insertion. A failed save keeps the form open. |
| Offline photos | Take a photo or choose one from the gallery. Preview, replace or remove it before saving. Tap a saved thumbnail, then pinch to zoom. On startup, the app checks whether Android returned a photo after recreating the app. |
| Retry controls | **Retry** targets one visit. The sync icon in the app bar runs **Retry All** across all dates. Both are disabled offline. The queue skips synced rows and processes each outstanding ID one at a time. |

### What happens when I tap Save?

1. **Store the visit.** If the agent attached a photo, the app copies it into private device storage and saves its path with the visit. SQLite assigns the ID and stores the row as `pending`. If insertion fails, the app removes the new photo copy.
2. **Show the result.** The form closes after the local write succeeds. The controller reloads the list and starts sync separately, so the agent can log the next stop immediately.
3. **Check the connection.** Android reports whether the default network has validated internet access. The controller checks before sending and again before accepting the response. If connectivity drops mid-request, the visit remains eligible for retry.
4. **Recover automatically.** The controller checks outstanding rows on launch, resume, reconnect and every 30 seconds while active. Closing the app stops retries. Reopening it rebuilds the queue from SQLite, including older visits that no longer appear in today's list.

| Card status | Meaning |
| --- | --- |
| Pending | Saved on the device and waiting for sync. |
| Syncing | A request is in progress. This state exists only in memory, so a restart cannot leave a row stuck here. |
| Synced | The stub acknowledged the visit and SQLite recorded the sync time. |
| Sync failed | The service returned a failure or threw an error while online. The app increments the retry count. Tests simulate this case. |

The **Pending** count includes all of today's visits that have yet to sync, including in-progress and failed attempts.

## Architecture and code guide

Both screens share one Provider-backed controller. The model, views and controller have separate responsibilities.

| Area | Where to look | Responsibility |
| --- | --- | --- |
| Model and storage | `lib/models/`, `lib/database/` | `Visit` maps to a SQLite row. `VisitDao` stores UTC timestamps and queries today's local date range. Database version 2 adds an optional photo path while preserving existing rows. |
| Views and routes | `lib/views/`, `lib/app.dart` | Material 3 screens use named routes. `/` opens today's visits and `/log-visit` opens the form. |
| Controller | `lib/controllers/visit_controller.dart` | `VisitController` extends `ChangeNotifier`. It coordinates saves, list refreshes, sync and retry timers. Provider shares it above the navigator. |
| Services | `lib/services/`, Android `MainActivity.kt` | Flutter platform channels read and monitor Android connectivity. `ShopPhoto` handles image selection. `FakeSyncService` implements the replaceable `SyncService` interface. |

The three direct runtime packages are `provider` for shared state, `sqflite` for SQLite and `image_picker` for camera and gallery access.

## How I used Codex

I defined the field-agent workflow and chose the two-screen design, SQLite, Provider, MVC and named navigation. I used Codex to plan the implementation, write the Flutter and Android code, add tests and document the project.

Two iterations shaped the final app.

- **Sync.** The first demo deliberately failed every first attempt. I noticed that even online visits needed a retry and that an offline retry could appear successful. I asked Codex to base sync on actual connectivity. It added the Android network checks and tests for offline retries, interrupted requests and automatic reconnection.
- **Photos.** I requested one optional shop-front photo per visit. After I reported problems with the custom camera and gallery flow, Codex switched it to `image_picker`, retained the local photo-copy logic and verified both paths on the emulator.

Codex also ran the Flutter checks, exercised the app on Android and captured the screenshots above. The most useful check was saving offline, restarting, then reconnecting and confirming that the same two visits remained.

## Tests and verification

Run these commands from the project root. Substitute the Android device ID from `flutter devices` in the last command.

```sh
flutter analyze
flutter test
flutter test integration_test -d DEVICE_ID
```

| Check | Result on version 1.2.0+3 | Coverage |
| --- | --- | --- |
| Static analysis | No issues | Flutter and Dart analysis |
| Unit tests | 19 passed | Validation, mapping, queue ordering, connectivity, timers and midnight rollover |
| Widget tests | 12 passed | Navigation, form errors, double taps, photo cancellation and offline controls |
| Android integration tests | 9 passed | Real SQLite files, migration, photo persistence, interrupted sync and recovery |

**Current limits.** Only saved visits survive a restart. There is no background worker or remote backup. For production, I would replace the stub with an authenticated API that accepts a stable visit identifier, handles repeated submissions safely and acknowledges the photo together with the visit.
