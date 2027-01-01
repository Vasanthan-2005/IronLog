# app_updater

Finds, downloads and installs updates of an Android app from its own GitHub Releases.

The same folder is in IronLog, Expense Tracker and Task Manager. It has no app-specific code:
change it in one repository, run its tests, then copy the whole folder to the other two.

```dart
final updater = AppUpdater(
  const UpdaterConfig(appName: 'IRONLOG', owner: 'Vasanthan-2005', repository: 'IronLog'),
);
updater.start();        // after the first frame
UpdateAnnouncer(        // opens the update dialog by itself, once for every new version
  updater,
  child: UpdateBanner(updater), // one line on the home screen, only while there is an update
)
UpdatePanel(updater)    // the "App Updates" part of the settings
```

- **Checks** 2 seconds after the start, when the app comes back and while it stays open, at most
  every 15 minutes. A check that fails is repeated after 5 minutes at the earliest and never
  disturbs the user.
- **Tells the user** by itself: the dialog opens once for every new version, but never while
  `busyReason` says that the app must not be interrupted. After that the banner stays until the
  update is installed; "Later" hides it for a day.
- **Newer** means a higher `versionCode`. The version name is only shown.
- **Downloads** only files below `github.com/<owner>/<repository>/releases/download/`, and continues
  an interrupted download.
- **Before installing** it compares the SHA-256, the package name, the version code and the signing
  key. Android then asks the user, and checks the signing key again.
- **Debug builds** do not check by themselves. They are signed with another key.

`bin/release.dart` works out the next version and writes `update.json` in the release workflow.

Tests: `flutter test packages/app_updater/test`, from the app's folder.
