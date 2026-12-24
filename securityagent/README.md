# securityagent

`SecurityAgent` (`com.apple.SecurityAgent`): the password windows that `authd` and `securityd` ask for. It speaks their XPC wire, read in Apple's open source (`Security/OSX/authd/agent.c`, `securityd/src/agentquery.cpp`); button titles and sentences are those of SecurityAgent's `.loctable` files on macOS 26.7.2.

Served mechanisms: `builtin:authenticate`, `confirm-access-password`, `confirm-access-user-password`, `unlock-keychain`, `new-passphrase`, `change-passphrase`, `generic-new-passphrase`, `generic-unlock`. Not served: third party plug-ins, the login window instance. Window geometry measured on macOS 26.7.2. The password strength meter, key button and Password Assistant are Apple's `SecurityInterface.framework`; its resources and AppKit's `StandardKeyBinding.dict` (Escape) come from the user's Mac through `macdeps/framework-resources.sh`.

Tried on pearOS 2026-12-24 (test VM, keyboard): new keychain (mismatch, weak password, success), password change (wrong old password, success), unlock, Allow/Deny window (shown, Escape denies). Tried earlier with the previous layout: authorization password, trust settings change, Allow / Always Allow. Not tried: export password window, Password Assistant panel on pearOS. Which help anchor the "?" button should open is a guess.

`test/show.m` shows one window without authd or securityd: `show MECHANISM [hint=value...]` (on a Mac: `clang -fobjc-arc -mmacosx-version-min=14.0 test/show.m -o show -framework Cocoa`).

The launchd job `launchd/com.apple.security.agent.plist` runs it on demand as the console user; `iso/apps-loop.sh` installs both.

Build: `sh build.sh OUT` on a Mac, `sh common/build-bsd-generic.sh securityagent OUT` on FreeBSD.
