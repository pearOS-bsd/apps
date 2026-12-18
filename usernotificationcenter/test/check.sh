#!/bin/sh
# sh check.sh SRCDIR MODE   (macOS, in a session where System Events may press buttons)
# MODE agent: our agent behind Apple's uncd (Apple's agent job booted out; only com.apple.UNCUserNotificationAgent is ours).
# MODE both:  our program serves com.apple.UNCUserNotificationAgent and com.apple.UNCUserNotification (Apple's client talks to it directly).
# For each kind of client (test/client.c) a notification is shown, a picture and the accessibility tree are taken, one button is pressed and the
# response flags the client got are printed.  Results in /tmp/unct/.
S="$1"; MODE="${2:-agent}"; O=/tmp/unct; U=$(id -u)
rm -rf $O; mkdir -p $O/b
sh "$S/build.sh" $O/b > $O/build.txt 2>&1 || { cat $O/build.txt; exit 1; }
cat > $O/job.plist <<EOT
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>com.pear.unc</string>
<key>ProgramArguments</key><array><string>$O/b/UserNotificationCenter.app/Contents/MacOS/UserNotificationCenter</string>$( [ "$MODE" = both ] && echo '<string>--uncd</string>' )</array>
<key>EnvironmentVariables</key><dict><key>UNC_LOG</key><string>1</string></dict>
<key>StandardErrorPath</key><string>$O/server.log</string>
<key>MachServices</key><dict><key>com.apple.UNCUserNotificationAgent</key><true/>$( [ "$MODE" = both ] && echo '<key>com.apple.UNCUserNotification</key><true/>' )</dict>
</dict></plist>
EOT
launchctl bootout gui/$U/com.apple.UserNotificationCenterAgent >/dev/null 2>&1
if [ "$MODE" = both ]; then echo pear | sudo -S -p "" launchctl bootout system/com.apple.UserNotificationCenter >/dev/null 2>&1; fi
pkill -x UserNotificationCenter; sleep 1
launchctl bootstrap gui/$U $O/job.plist > $O/bootstrap.txt 2>&1
sleep 1
T() { perl -e 'alarm shift; exec @ARGV' "$@"; }
# press: KIND BUTTONTITLE
press() { cat > $O/press.js <<EOJ
function run(argv) { const se = Application('System Events'); const p = se.processes.byName('UserNotificationCenter'); const w = p.windows()[0]; if (!w) return 'NOWINDOW';
 const all = w.entireContents(); for (const e of all) { let r = ''; try { r = e.role() } catch (x) { continue } if (r == 'AXButton' && e.title() == argv[0]) { e.actions.byName('AXPress').perform(); return 'PRESSED'; } } return 'NOBUTTON'; }
EOJ
osascript -l JavaScript $O/press.js "$1" 2>&1; }
for K in 0 1 2 3 4 5 6 7; do
  case $K in 0) B=Other;; 1) B=OK;; 2) B=Cancel;; 3) B=OK;; 4) B=Cancel;; 5) B=Default;; 6) B=Second;; 7) B=Default;; esac
  /tmp/unct/b/uncclient $K 30 > $O/client-$K.out 2>&1 &
  sleep 4
  screencapture -x $O/k$K.png
  osascript -l JavaScript /tmp/ax.js UserNotificationCenter > $O/ax-$K.txt 2>&1
  echo "kind $K press $B: $(press "$B")" >> $O/press.txt
  sleep 2
done
cat $O/client-*.out > $O/results.txt
launchctl bootout gui/$U/com.pear.unc >/dev/null 2>&1
launchctl bootstrap gui/$U /System/Library/LaunchAgents/com.apple.UserNotificationCenterAgent.plist >/dev/null 2>&1
if [ "$MODE" = both ]; then echo pear | sudo -S -p "" launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.UserNotificationCenter.plist >/dev/null 2>&1; fi
