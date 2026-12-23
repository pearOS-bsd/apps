"""The launchers: path on a Mac, identifier, versions (Launch Services refuses an Apple identifier older than it knows), source, and our name.
ours = the display and bundle name pearOS ships (trademarks of Apple get a name of our own, docs/development/DEFAULT-APPS.md); --names=apple keeps Apple's (to stand in for the original on a Mac)."""
F = "System/Library/CoreServices/Finder.app/Contents/Applications"
def a(mac, ours, path, ident, short, version, src, glyph, **extra):
    return dict(mac=mac, ours=ours, path=path, id=ident, short=short, version=version, src=src, glyph=glyph, extra=extra)
def fo(mac, ours, ident, glyph, target, icon):
    d = a(mac, ours, F, ident, "26.4", "1828.6.1", "finderopen.m", glyph, LSUIElement=True, CFBundleSignature="????"); d["target"] = target; d["icon"] = icon; return d      # icon: the name Apple gives CFBundleIconFile and CFBundleIconName (read on macOS 26.7.2; Recents uses the All My Files icon)
APPS = [
    a("Apps", "Apps", "System/Applications", "com.apple.apps.launcher", "1.0", "79.2.1", "apps.c", "grid", LSUIElement=True, NSPrincipalClass="NSApplication"),
    a("Mission Control", "Pear Control", "System/Applications", "com.apple.exposelauncher", "1.2", "79.2.1", "missioncontrol.c", "windows", LSUIElement="1"),
    a("Siri", "Piri", "System/Applications", "com.apple.siri.launcher", "1.0", "79.2.1", "siri.c", "wave", LSUIElement=True, NSPrincipalClass="NSApplication"),
    a("Time Machine", "Pime Machine", "System/Applications", "com.apple.backup.launcher", "1.3", "79.2.1", "timemachine.c", "clock", LSUIElement="1"),
    a("Screenshot", "Screenshot", "System/Applications/Utilities", "com.apple.screenshot.launcher", "1.0", "79.2.1", "screenshot.m", "screen", LSUIElement=True, NSPrincipalClass="NSApplication", MDItemKeywords="Grab"),
    a("About This Mac", "About This Mac", "System/Library/CoreServices/Applications", "com.apple.AboutThisMacLauncher", "1.0", "1", "aboutthismac.m", "info", LSUIElement=True, NSPrincipalClass="NSApplication"),
    fo("AirDrop", "PearDrop", "com.apple.finder.Open-AirDrop", "wave", "AirDrop", "OpenAirDropAppIcon"),
    fo("Computer", "Computer", "com.apple.finder.Open-Computer", "screen", "Computer", "OpenComputerAppIcon"),
    fo("Network", "Network", "com.apple.finder.Open-Network", "globe", "Network", "OpenNetworkAppIcon"),
    fo("Recents", "Recents", "com.apple.finder.Open-Recents", "clock", "Recents", "OpenAllMyFilesAppIcon"),
    fo("iCloud Drive", "Pear Cloud Drive", "com.apple.finder.Open-iCloudDrive", "cloud", "iCloud Drive", "OpenICloudDriveAppIcon"),
    fo("All My Files", "All My Files", "com.apple.finder.Open-AllMyFiles", "grid", "All My Files", "OpenAllMyFilesAppIcon"),
]
