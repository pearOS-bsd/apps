# Voice Memos

Our `/System/Applications/VoiceMemos.app` (`com.apple.VoiceMemos`, executable `VoiceMemos`): the 1024 x 698 window with the toolbar (Sidebar, title, Search), the 320 point recordings pane with the "No Recordings" empty state and the red Record button, the detail pane (title, date, waveform, play, jump 15 s), the hidden sidebar (All Recordings, Favorites, Recently Deleted), the original's menu bar (File: Start New Recording; Edit: Trim / Favorite / Enhance Recording ...; Controls: Play/Pause, Jump Backward / Forward 15s).

Recording and playback use AVFoundation: m4a files in `~/Library/Group Containers/group.com.apple.VoiceMemos.shared/Recordings` (the folder of the original); titles and favourites are read from `CloudRecordings.db` (Core Data, table ZCLOUDRECORDING) when it exists. `VM_DIR` points elsewhere (tests).

    sh build.sh OUTDIR     # macOS
    VoiceMemos --selftest

Not done / not verified: recording (the VM has no microphone), writing CloudRecordings.db (the Core Data metadata is not decoded, so our recordings have no row there), iCloud sync, trim / enhance / studio voice, the What's New sheet, the Sidebar button sits at the right of the list pane instead of next to the traffic lights.

CI: `.github/workflows/voicememos.yml` is build-only and waits for a hosted macOS runner.
