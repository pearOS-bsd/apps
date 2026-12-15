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

# --- representations, search terms, application rows and the Sidebar124.plist layout (made-up bundles) ---
R2=$(mktemp -d); trap 'rm -rf "$R" "$R2"' EXIT
R_SAVE=$R; R=$R2
mk $E/Power.appex test.Power PowerX '<key>searchTermsFileName</key><string>Power</string><key>representations</key><array><dict><key>predicate</key><string>powersource.battery != YES</string><key>sidebar-name</key><string>ENERGY_TITLE</string></dict><dict><key>predicate</key><string>powersource.battery == YES</string><key>sidebar-name</key><string>BATTERY_TITLE</string></dict></array>'
mkdir -p $R$E/Power.appex/Contents/Resources/en.lproj
printf '"ENERGY_TITLE" = "Energy";\n"BATTERY_TITLE" = "Battery";\n' > $R$E/Power.appex/Contents/Resources/en.lproj/Localizable.strings
cat > $R$E/Power.appex/Contents/Resources/en.lproj/Power.searchTerms <<'EOT'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>a</key><dict><key>localizableStrings</key><array>
<dict><key>title</key><string>Low Power Mode</string><key>index</key><string>saver, economy</string><key>portableOnly</key><true/></dict>
<dict><key>title</key><string>UPS</string><key>index</key><string>uninterruptible supply</string><key>desktopOnly</key><true/></dict>
</array></dict></dict></plist>
EOT
mk $E/Gated.appex test.Gated Gated '<key>representations</key><array><dict><key>predicate</key><string>showGated == YES</string><key>values_from_preferences</key><array><dict><key>domain</key><string>test.pearos.settings.nothing</string><key>key</key><string>showGated</string></dict></array></dict><dict><key>hidden</key><true/><key>predicate</key><string>showGated != YES</string><key>values_from_preferences</key><array><dict><key>domain</key><string>test.pearos.settings.nothing</string><key>key</key><string>showGated</string></dict></array></dict></array>'
mk $E/Plain.appex test.Plain Plain ''
mkdir -p "$R/System/Applications/Passwords.app/Contents"
cat > "$R/System/Applications/Passwords.app/Contents/Info.plist" <<EOT
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>test.Passwords</string><key>CFBundleName</key><string>Passwords</string></dict></plist>
EOT
S="$R/System/Applications/System Settings.app/Contents/Resources"; mkdir -p "$S"
cat > "$S/Sidebar.plist" <<EOT
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><array>
<dict><key>ordered_content</key><array><string>test.Power</string><string>test.Gated</string></array><key>sortable_content</key><array><string>test.Plain</string></array></dict>
<dict><key>content</key><array><string>test.Passwords</string></array></dict>
<dict><key>catch_all</key><true/></dict>
</array></plist>
EOT
same "$("$APP" -r "$R" --dump | tr '\n' '|')" "Energy|Plain||Passwords|" "representation name (no battery), hidden pane gone, ordered_content + sortable_content, application row"
same "$("$APP" -r "$R" --dump | tr '\n' '|')" "$("$TOOL" -r "$R" sidebar | tr '\n' '|')" "same sidebar as settingspanes (representations, application row)"
same "$("$APP" -r "$R" --search uninterruptible | tr '\n' '|')" "Energy|" "search term of a desktop-only entry"
same "$("$APP" -r "$R" --search economy | tr '\n' '|')" "" "search term of a portable-only entry is not used here"
same "$("$APP" -r "$R" --search plain | tr '\n' '|')" "$("$TOOL" -r "$R" search plain | tr '\n' '|')" "name search, same as settingspanes"
same "$("$APP" -r "$R" --search uninterruptible | tr '\n' '|')" "$("$TOOL" -r "$R" search uninterruptible | tr '\n' '|')" "term search, same as settingspanes"
R=$R_SAVE
