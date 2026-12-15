# controlcenter-cocoa

Our ControlCenter: Objective-C on the Cocoa API, one source for a real macOS and for pearOS (`pearos/`). Plan, measurements and status: `docs/development/CONTROLCENTER-REPLACEMENT.md` (pearOS-bsd/docs). Same method as `../dock-cocoa`: trace the real process (`research/cc-trace`), reproduce its services and SkyLight calls, compare.

## Sound
The sound slider reads and sets `kAudioHardwareServiceDeviceProperty_VirtualMainVolume` of CoreAudio's default output (`CCAudio.c`; a level above zero unmutes, zero mutes); mixer(8) only where CoreAudio answers nothing.  On pearOS CoreAudio is loaded when `/usr/sbin/coreaudiod` is installed (`CC_NO_COREAUDIO=1` turns it off), also with `CC_NO_SYSTEM_SERVICES`.  `test/audio_test.c` checks it (the Mac, or pearOS with coreaudiod).  Not done: the feedback sound when the slider is released.

## Clicks
The clock opens Notification Center (NSXPC `com.apple.notificationcenterui.menu`, `CCNotificationMenu.h`; served by `../notificationcenter-cocoa`; its panel lists the delivered notifications of usernoted), the Wi-Fi item its page, the AirPlay button of the Sound tile the list of outputs, the Now Playing buttons send previous / play-pause / next, Escape closes the panel.

## The volume banner
`CCBanner.m`: the NSXPC server of `com.apple.SystemBanner` (`OSDUIHelperProtocol`), which on macOS 26 is what draws the on-screen volume and brightness display (not OSDUIHelper).  The callers are Apple's `OSD.framework` (`OSDManager`): BezelServices in loginwindow on a Mac, `d/darwin/bezelservices` on pearOS.  Tried on the Mac VM with Apple's BezelServices as the caller.  Measurements and the protocol: `docs/development/VOLUME-HUD.md`.  `test/banner_test.m` checks the protocol's encodings against the Mac's.

## Install on a Mac (SIP and AMFI off)
`sh mac/install.sh` builds, signs ad hoc with the entitlements read from Apple's own ControlCenter binary, gives `com.apple.controlcenter` the TCC rows the event tap needs, installs the app in `~/Applications-pearos/`, writes the LaunchAgent `~/Library/LaunchAgents/com.pearos.controlcenter.plist` (same MachServices as Apple's job), disables Apple's job (`launchctl disable gui/UID/com.apple.controlcenter`; nothing under /System changes) and starts ours. `sh mac/uninstall.sh` reverses it. Tested on the Mac VM (install, then uninstall: Apple's job came back running). Run it only on a Mac whose owner accepts the replacement; what is not finished is listed in the development document.

## Build
`make` (needs `../dock-cocoa` for the shared window code). `make check-platform` runs the FreeBSD bindings tests (`CCPlatform.c`) on a FreeBSD machine.

## Building on pearOS (FreeBSD), without a Mac
`sh build-bsd.sh OUTDIR` on the FreeBSD VM (needs `/root/oss` = where `dyld/tools/sdk` was run, llvm with `ld64.lld`, the repositories next to `apps/`): clang for x86_64-apple-macosx, our headers (ravynOS' Foundation / CoreGraphics patched, QuartzCore, SDK, CoreText, IOKit) and `compat/` (the few declarations they lack: xpc, ImageIO, ApplicationServices' event tap API, NSXPCConnection, a handful of CG / CT functions). The frameworks are empty-symbol text stubs: the symbols bind at run time. Three traps found: ravynOS' CoreGraphics headers say `typedef float CGFloat` AND spell `float` in the prototypes of the drawing functions (the build patches a copy: CGFloat = double everywhere, the ABI of the real frameworks; without it the colours and coordinates are garbage and everything is drawn transparent), and a call to an undeclared function compiles with the wrong ABI without a warning (the build refuses implicit declarations). Result: the same program as the Mac build; it starts on the Mac and on pearOS (darwinator) and behaves the same. Not yet in `iso/build.sh`.

## Wi-Fi, Bluetooth
The Wi-Fi page joins a network (CoreWLAN `associateToNetwork:password:error:`; on FreeBSD `ccp_wifi_join` through `wpa_cli`; a network that needs a new passphrase opens the settings).  The Bluetooth page lists the paired devices of `/etc/bluetooth/hcsecd.conf` where IOBluetooth is missing.  `make check-platform` tests both against fake tools.
