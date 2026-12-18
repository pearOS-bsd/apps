#!/usr/bin/env python3
"""gen-keys.py: for each app that read a system loctable at run time, list the string literals of its source as candidate keys
(layouttool strings keeps the ones the table holds).  Output: layouttool/keys/<app>.txt, one line "BUNDLE|TABLE|KEY..." per table.
Written for pearOS, BSD-2-Clause."""
import os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CS = "/System/Library/CoreServices/"
APPS = {   # app dir: (source file, [(bundle path, table, extra key patterns)])
    "applediagnostics": ("applediagnostics/src/main.m", [(CS + "Apple Diagnostics.app", "Localizable", [])]),
    "enhancedlogging": ("enhancedlogging/src/main.m", [(CS + "Enhanced Logging.app", "Localizable", [])]),
    "stagemanageronboarding": ("stagemanageronboarding/src/main.m", [(CS + "StageManagerOnboarding.app", "Localizable", [])]),
    "workoutalert": ("workoutalert/src/main.m", [(CS + "WorkoutAlert-Mac.app", "WorkoutAlertMac", [])]),
    "screencaptureui": ("screencaptureui/src/main.m", [(CS + "screencaptureui.app", "Localizable", [])]),
    "addprinter": ("addprinter/src/main.m", [(CS + "AddPrinter.app", "Localizable", [])]),
    "weather-menu": ("weather/menu/main.m", [("/System/Applications/Weather.app/Contents/Library/LoginItems/WeatherMenu.app", "Localizable", [])]),
    "kerberosmenuextra": ("kerberosmenuextra/src/main.m", [("/System/Library/PrivateFrameworks/AppSSOKerberos.framework/Support/KerberosMenuExtra.app", "Localizable", []), ("/System/Library/PrivateFrameworks/AppSSOKerberos.framework/Support/KerberosMenuExtra.app", "MainMenu", [])]),
    "problemreporter": ("problemreporter/src/main.m", [(CS + "Problem Reporter.app", "Localizable", [])]),
    "unmountassistantagent": ("unmountassistantagent/src/main.m", [(CS + "UnmountAssistantAgent.app", "Localizable", [])]),
    "wifiagent": ("wifiagent/src/main.m", [(CS + "WiFiAgent.app", "Localizable", [])]),
    "bluetoothuiserver": ("bluetoothuiserver/src/main.m", [(CS + "BluetoothUIServer.app", "Localizable", [])]),
    "captivenetworkassistant": ("captivenetworkassistant/src/main.m", [(CS + "Captive Network Assistant.app", "Localizable", ["JOIN_*", "MSG_*", "INFO_*", "*_TOOLTIP"])]),
    "netauthagent": ("netauthagent/src/main.m", [(CS + "NetAuthAgent.app", "Localizable", ["EMSG_*", "EINFO_*", "SMB_MSG", "AFP_MSG", "WEBDAV_MSG", "FTP_MSG", "ENTER_VOLUME_PASSWORD"])]),
    "universalaccessauthwarn": ("universalaccessauthwarn/src/main.m", [("/System/Library/PrivateFrameworks/UniversalAccess.framework/Versions/A/Resources/universalAccessAuthWarn.app", "Localizable", ["message.*", "unknown.application"])]),
}
os.makedirs(os.path.join(ROOT, "layouttool", "keys"), exist_ok=True)
for app, (src, tables) in APPS.items():
    text = open(os.path.join(ROOT, src), encoding="utf-8").read()
    lits = sorted({m for m in re.findall(r'@"((?:[^"\\\n]|\\.)+)"', text) if len(m) < 400 and not m.startswith("/")})
    with open(os.path.join(ROOT, "layouttool", "keys", app + ".txt"), "w", encoding="utf-8") as f:
        for b, t, extra in tables:
            f.write("%s|%s|%s\n" % (b, t, "\x1f".join(extra + lits)))
print("ok", len(APPS))
