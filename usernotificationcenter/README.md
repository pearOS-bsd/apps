# UserNotificationCenter

Our `/System/Library/CoreServices/UserNotificationCenter.app` (`com.apple.UserNotificationCenter` 82, `NSUIElement`): the alert window of `CFUserNotification`.  Daemons and programs that call `CFUserNotificationCreate`, `CFUserNotificationDisplayAlert` or `CFUserNotificationDisplayNotice` get this window (disk, power, security and crash prompts).

    sh build.sh OUTDIR                      # macOS -> OUTDIR/UserNotificationCenter.app and OUTDIR/uncclient (a test client)
    sh test/check.sh SRCDIR agent|both      # macOS, in a session that may press buttons through System Events

## The wire (measured on macOS 26.7.2, Mac VM, 2026-12-18)

```
client (Apple's CoreFoundation, open source CFUserNotification.c)
   -- Mach message, msgh_id = flags, body = 4 bytes + XML plist, reply port = send-once -->  com.apple.UNCUserNotification   (daemon uncd)
   -- the same plist plus AlertSource, same flags and the same reply port -->                 com.apple.UNCUserNotificationAgent (this program)
   -- reply on the client's send-once port: msgh_id = response flags, body = 4 bytes + plist (TextFieldValues) -->
```

The second hop was captured with a dump server in place of Apple's agent (`launchctl bootout` of the agent job, a job of our own with the same Mach service).  The first hop is Apple's open source.  This program serves the agent name; started with `--uncd` it also serves the daemon name (pearOS has no `uncd`).  Both names must be in the launchd job: `launchd/com.apple.UserNotificationCenterAgent.plist`.

Flags: low 3 bits the alert level (0 stop, 1 note, 2 caution, 3 plain), `1<<3` cancel, `1<<4` update, `1<<6` radio buttons, `1<<(16+i)` text field `i` is secure.  Reply: button 0 default, 1 alternate, 2 other, 3 cancel (also what a timeout answers), check box `i` = `1<<(8+i)`, pop-up selection `n<<24`.

## The window (Mac VM, 1280 x 800)

Alert panel 260 wide (349 with text fields), level 8, subrole `AXSystemDialog`.  Icon 66 x 66 at the top left (stop and note: CoreTypes `AlertStopIcon`, `AlertNoteIcon`; caution a yellow triangle; plain this application's icon, the generic one), the header in bold, the message, then progress bar, pop-up, text fields (label right aligned, field 250 wide), check boxes (radio buttons with the radio flag), then the buttons: one full width; two side by side with the default on the right; three stacked default, alternate, other.  Pictures: `~/.pear/pics/apps/usernotificationcenter-*-window.png` (the Mac's) and `usernotificationcenter-ours-window.png`.

## Verified on the Mac VM (2026-12-18)

* Apple's client against our program standing in for both Apple processes (`check.sh both`), and Apple's `uncd` against our agent (`check.sh agent`): the eight kinds of `test/client.c` (caution with three buttons, note, plain with progress / pop-up / two text fields / check box, stop, secure field, radio buttons, two buttons, two check boxes) show, the pressed button comes back as the response flags the client reports.
* Not done: the text typed into the fields coming back (the test presses the button without typing), `AlertTopMost` above the screen saver, the sound, the localization bundle (`LocalizationURL`), the login window instance, the update flag beyond the texts and the progress value.  Not run on pearOS: pearOS's own CoreFoundation shows `CFUserNotification` in-process (`CoreFoundation/src/CFUserNotification.c`) and does not send this message yet; the Mac's CF does.
