# Home

Our `/System/Applications/Home.app` (`com.apple.Home`): the window the original shows with no iCloud account (1024 x 698, icon, "You must be signed into iCloud to use Home", explanation, iCloud Preferences… button) and the original's full menu bar (File: Add Scene / Automation / Room / People; Edit: Edit Home / Edit Room; View: Home, Automation, Discover).

    sh build.sh OUTDIR     # macOS

Needs services we do not have: HomeKit (homed, iCloud): accessories, rooms, scenes and automations are not built. The icon is ours.

CI: `.github/workflows/home.yml` is build-only and waits for a hosted macOS runner.
