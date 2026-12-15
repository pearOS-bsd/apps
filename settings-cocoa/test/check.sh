#!/bin/sh
# The application's model against the registry tool, on made-up extension bundles (no Apple file).
# usage: check.sh "/path/System Settings" /path/settingspanes
set -e
APP="$1"; TOOL="$2"
R=$(mktemp -d); trap 'rm -rf "$R"' EXIT
mk() { mkdir -p "$R$1/Contents"; cat > "$R$1/Contents/Info.plist" <<EOT
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>$2</string><key>CFBundleDisplayName</key><string>$3</string>
<key>EXAppExtensionAttributes</key><dict><key>EXExtensionPointIdentifier</key><string>com.apple.Settings.extension.ui</string>
<key>SettingsExtensionAttributes</key><dict>$4</dict></dict></dict></plist>
EOT
}
E=/System/Library/ExtensionKit/Extensions
mk $E/Wifi.appex test.Wifi Wi-Fi '<key>legacyBundleIdentifier</key><string>test.pref.wifi</string>'
mk $E/General.appex test.General General '<key>hosted_bundles</key><array><string>test.About</string></array>'
mk $E/About.appex test.About About ''
mk $E/Zed.appex test.Zed Zed ''
mk $E/Alpha.appex test.Alpha Alpha ''
same() { [ "$1" = "$2" ] || { echo "FAIL $3: got '$1', want '$2'"; exit 1; }; echo "ok $3"; }
# no Sidebar.plist: one section, by name (About is hosted by General but a plain list does not know that)
same "$("$APP" -r "$R" --dump | tr '\n' '|')" "About|Alpha|General|Wi-Fi|Zed|" "no Sidebar.plist: one list by name"
S="$R/System/Applications/System Settings.app/Contents/Resources"; mkdir -p "$S"
cat > "$S/Sidebar.plist" <<EOT
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><array>
<dict><key>content</key><array><string>test.Wifi</string></array></dict>
<dict><key>catch_all</key><true/></dict>
<dict><key>content</key><array><string>test.General</string></array></dict>
</array></plist>
EOT
same "$("$APP" -r "$R" --dump | tr '\n' '|')" "Wi-Fi||Alpha|Zed||General|" "sidebar order, catch-all, hosted pane left out"
same "$("$APP" -r "$R" --dump | tr '\n' '|')" "$("$TOOL" -r "$R" sidebar | tr '\n' '|')" "same sidebar as settingspanes"
T=$(printf '\t')
same "$("$APP" -r "$R" --dump 'x-apple.systempreferences:test.pref.wifi?Hotspot')" "test.Wifi${T}Hotspot" "URL with legacy identifier and anchor"
same "$("$APP" -r "$R" --dump 'x-apple.systempreferences:test.Zed')" "$("$TOOL" -r "$R" resolve 'x-apple.systempreferences:test.Zed')" "URL, same as settingspanes"
if "$APP" -r "$R" --dump 'x-apple.systempreferences:test.nothing' >/dev/null; then echo "FAIL unknown pane resolved"; exit 1; fi
echo "ok unknown pane refused"
