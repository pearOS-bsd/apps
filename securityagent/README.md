# securityagent

`SecurityAgent` (`com.apple.SecurityAgent`): the password windows that `authd` and `securityd` ask for. It speaks their XPC wire, read in Apple's open source (`Security/OSX/authd/agent.c`, `securityd/src/agentquery.cpp`); button titles and sentences are those of SecurityAgent's `.loctable` files on macOS 26.7.2.

Served mechanisms: `builtin:authenticate`, `confirm-access-password`, `unlock-keychain`. Not served: password change, new keychain password, secure notes, third party plug-ins, the login window instance. The window layout was not measured on a Mac (it is an `NSAlert` with the fields). Tried on pearOS 2026-12-24 (VM): authorization password, trust settings change, keychain Allow / Deny / Always Allow, keychain unlock.

The launchd job `launchd/com.apple.security.agent.plist` runs it on demand as the console user; `iso/apps-loop.sh` installs both.

Build: `sh build.sh OUT` on a Mac, `sh common/build-bsd-generic.sh securityagent OUT` on FreeBSD.
