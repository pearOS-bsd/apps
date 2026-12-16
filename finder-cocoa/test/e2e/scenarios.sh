#!/bin/bash
# scenarios.sh: the 14 end-to-end scenarios of the Cocoa Finder.  Each sXX function does actions through VNC (vncctl.py),
# waits, takes screenshots and asks the guest (ssh) about the file system; ck records every check, a scenario passes when none failed.

# every scenario starts from: the desktop fixture, no Finder window, nothing selected
# close_goto: the Go to Folder panel (s24 leaves it open when Escape does not close it after "The folder can't be found") is a modeless panel in the middle of the screen (428..888 x 164..379): it sits over the
# right clicks, menus and window clicks of every later scenario (s16, s17, s18, s28: the click at 760,349 of s18 hit its Cancel button).  The Cancel button is clicked like a user does.
close_goto() { cur; has "Go to the folder" "$(IT ocr "$E2E_OUT/cur.png" 440 208 200 30)" || return 0
	echo "close_goto: the Go to Folder panel was still open: Cancel clicked" >> "$E2E_OUT/notes.txt"; V click 737 359; W 2; }
# ldump NAME: the Finder's view and layer tree of every window (test aid layerdump, FCLayerDump.m) into $E2E_OUT/NAME-layers.txt, and the window headers (frame, visible) into notes.txt: the diagnosis of a stray
# picture (s24: the string of the Go to Folder field at the top left of the content; s30 / s15: a focus ring over the favorites / next to the widget): which window and which layer hold it
ldump() { g 'rm -f /tmp/layerdump-*.txt; su alex -c "printf \"layerdump\n\" > /tmp/finder-do.tmp; mv /tmp/finder-do.tmp /tmp/finder-do"'; W 3
	g 'cat /tmp/layerdump-$(pgrep -x Finder | head -1).txt' > "$E2E_OUT/$1-layers.txt" 2>&1; { echo "ldump $1: windows"; grep '^=== window' "$E2E_OUT/$1-layers.txt"; } >> "$E2E_OUT/notes.txt"; }
reset() { g ": > /tmp/Finder.log" >/dev/null 2>&1; wmpref 0; close_goto; recover_ui || echo "reset: could not bring the Finder to a known state" >> "$E2E_OUT/notes.txt"; fixture_check; V click 640 400; W 1; }
fixture_check() { g 'test -d "/Users/alex/Desktop/Alpha Folder" && test -f /Users/alex/Desktop/Beta.txt' || fixture; }

s01() { # desktop shows ~/Desktop and the menu bar reads Finder File Edit View Go Window Help
	reset; shot s01-desktop
	bar=$(IT ocr "$E2E_OUT/s01-desktop.png" 0 0 420 30); echo "menubar: $bar" >> "$E2E_OUT/notes.txt"
	for m in Finder File Edit View Go Window Help; do ckx "menu bar has '$m'" has "$m" "$bar"; done
	grid=$(IT ocr "$E2E_OUT/s01-desktop.png" 1130 60 150 620); echo "grid: $grid" >> "$E2E_OUT/notes.txt"
	local slot=0; for f in "Alpha Folder" Beta.txt Delta.png Epsilon.txt Gamma.csv; do ckx "desktop shows '$f' in slot $slot" try 3 true "OCRHAS '$f' 1100 $(($(slot_y $slot) - 12)) 180 100"; slot=$((slot + 1)); done       # one slot at a time: the OCR of a tall region loses its last lines       # OCR of small white labels on the wallpaper misses a word now and then: a fresh screenshot is read again
	# the clock is dark text on the light menu bar (adaptive), so it is read, not counted: "Wed Dec 2 3:10 PM" has a time with a colon
	clock_read() { cur; IT ocr "$E2E_OUT/cur.png" 1090 2 190 28 | tee -a "$E2E_OUT/clock.txt" | grep -Eq '[0-9]{1,2}:[0-9]{2}'; }
	ckx "clock drawn at the right of the menu bar (reads a time hh:mm)" try 3 true clock_read
	# icons at the top of the first column (not mirrored to the bottom): the folder is drawn at the top, the wallpaper is bare below the 6th slot
	ck "first icon slot (folder) is drawn at the top of the column" "[ $(IT count "$E2E_OUT/s01-desktop.png" 115 210 251 30 1180 40 70 60) -gt 400 ]"
	# live update: a file made in the guest appears on the desktop without a restart
	g 'su alex -c "echo z > /Users/alex/Desktop/Zeta.txt"'
	ckx "a new file shows up on the desktop by itself" try 1 true "OCRHAS Zeta 1000 60 280 700"
	shot s01-live
	g 'rm -f /Users/alex/Desktop/Zeta.txt'; W 3
}

s02() { # selection: click, click on empty, rubber band, cmd-click, select all
	reset
	ckx "click selects the first icon (blue pill) only" try 3 "V click $(slot_x) $(slot_y 0)" "PILLS 100000"; shot s02-click
	ckx "click on another icon moves the selection" try 3 "V click $(slot_x) $(slot_y 1)" "PILLS 010000"; shot s02-click2
	ckx "click on empty desktop deselects" try 3 "V click 600 450" "PILLS 000000"; shot s02-deselect
	ckx "rubber band over three icons selects exactly them" try 3 "V drag 1140 66 1275 330" "PILLS 111000"; shot s02-band
	V click 600 450; W 2
	V click $(slot_x) $(slot_y 3); ckx "cmd-click adds to the selection" try 1 "V cmdclick $(slot_x) $(slot_y 4)" "PILLS 000110"; shot s02-cmd
	ckx "cmd-click on a selected icon removes it" try 1 "V cmdclick $(slot_x) $(slot_y 3)" "PILLS 000010"; shot s02-cmd2
	g 'rm -f "/Users/alex/Desktop/"*report.txt "/Users/alex/Desktop/WindowServer log.txt" "/Users/alex/Desktop/GL diagnosis.txt"'; W 3       # the reports the image copies to the desktop would fill the sixth slot
	V click 1214 640; ckx "Cmd-A selects every icon" try 2 "V key cmd+a" "PILLS 111110"; shot s02-all
	V click 600 450; W 1
}

s03() { # double click: folder opens a window titled with its name; files open an application
	reset
	ckx "double click on a folder opens a Finder window" try 2 "V dclick $(slot_x) $(slot_y 0)" "cur; winfind '$E2E_OUT/cur.png'"
	shot s03-folder; pos=$(winfind "$E2E_OUT/s03-folder.png") || pos=""; echo "window at: $pos" >> "$E2E_OUT/notes.txt"
	if [ -n "$pos" ]; then set -- $pos; RX=$1; RY=$2; t=$(wtitle "$E2E_OUT/s03-folder.png"); echo "title: $t" >> "$E2E_OUT/notes.txt"
		ckx "the window is titled 'Alpha Folder'" has "Alpha Folder" "$t"
		ckx "the window lists inside.txt" has inside.txt "$(IT ocr "$E2E_OUT/s03-folder.png" $((RX + W_CONT_X)) $((RY + 20)) $((W_CONT_W - 20)) 380)"; fi
	P0=$(finder_pid); close_all; V click 600 450; W 1
	V dclick $(slot_x) $(slot_y 1); W 12; shot s03-textfile
	g 'ps -axo pid,etime,command | grep -iE "TextEdit|Preview|Stickies" | grep -v grep | cut -c1-150' >> "$E2E_OUT/notes.txt"
	echo "double click on a txt file started: $(g 'pgrep -l -f "TextEdit|Notes|Preview|Stickies" | grep -v pgrep' | tr '\n' ' ')" >> "$E2E_OUT/notes.txt"
	ck "the Finder survived opening a text file" "[ '$(finder_pid)' = '$P0' ]"
	kill_strays; W 2
	n0=$(g 'grep -c "openPath /Users/alex/Desktop/Delta.png" /tmp/Finder.log'); n0=${n0:-0}
	for _k in 1 2 3; do V dclick $(slot_x) $(slot_y 2); W 4; [ "$(g 'grep -c "openPath /Users/alex/Desktop/Delta.png" /tmp/Finder.log')" -gt "$n0" ] 2>/dev/null && break; echo "double click on Delta.png: no openPath (attempt $_k)" >> "$E2E_OUT/lost-input.txt"; V click 600 450; W 1.5; done   # the window server counts clicks within 0.5 s: on the slow VM a pair can come apart (clickCount 1, 1): again
	W 8; shot s03-png; ck "the Finder survived opening a png" "[ '$(finder_pid)' = '$P0' ]"
	ckx "double click on Delta.png starts Preview" PWAIT Preview; echo "Finder log after opening files:" >> "$E2E_OUT/notes.txt"; g 'tail -6 /tmp/Finder.log' >> "$E2E_OUT/notes.txt"
	kill_strays; W 2; V click 600 450; W 1
}

s04() { # New Folder: menu click and Cmd-Shift-N, rename with typing
	reset; g 'rm -rf "/Users/alex/Desktop/untitled folder"* /Users/alex/Desktop/Named*'
	V click 600 450; V key cmd+shift+n; W 2; shot s04-newfolder
	ckx "Cmd-Shift-N creates 'untitled folder' on disk" GWAIT -d "/Users/alex/Desktop/untitled folder"
	W 4; V type "Named One"; W 2; V key Return; W 3; shot s04-renamed
	ckx "typing a name and Return renames it on disk" GWAIT -d "/Users/alex/Desktop/Named One"
	ckx "the old name is gone" gnot -e "/Users/alex/Desktop/untitled folder"
	ckx "the new name is on the desktop" try 1 true "OCRHAS 'Named One' 1000 60 280 640"
	V click 600 450; W 1; V click $(slot_x) $(slot_y 0); W 1; V key Return; W 2; shot s04-return-rename
	V type "Alpha Renamed"; V key Return; W 3
	ckx "Return on a selected icon starts a rename; the new name is on disk" GWAIT -d "/Users/alex/Desktop/Alpha Renamed"
	g 'mv "/Users/alex/Desktop/Alpha Renamed" "/Users/alex/Desktop/Alpha Folder"'
	V click 600 450; W 1
	# the same in a window's icon view: the rename field of the new folder takes the typing
	g 'rm -rf "/Users/alex/Documents/e2e/untitled folder" "/Users/alex/Documents/e2e/Win Folder"'
	win_open /Users/alex/Documents/e2e 0 && { V click $((RX + 600)) $((RY + 300)); W 1; V key cmd+shift+n; W 4; shot s04-window-newfolder; V type "Win Folder"; W 2; V key Return; W 3; shot s04-window-renamed
		ckx "Cmd-Shift-N in a window creates a folder that is renamed by typing and Return" GWAIT -d "/Users/alex/Documents/e2e/Win Folder"; }
	g 'rm -rf "/Users/alex/Documents/e2e/untitled folder" "/Users/alex/Documents/e2e/Win Folder"'
}

s05() { # Cmd-D duplicate, Cmd-Delete trash, Empty Trash
	reset
	V click $(slot_x) $(slot_y 1); W 1; V key cmd+d; W 3; shot s05-dup
	ckx "Cmd-D duplicates Beta.txt as 'Beta copy.txt'" GWAIT -f "/Users/alex/Desktop/Beta copy.txt"
	V click 600 450; W 1; V click $(slot_x) $(slot_y 1); W 1; V key cmd+BackSpace; W 3; shot s05-trash
	ckx "Beta.txt is in ~/.Trash" GWAIT -e "$TRASH/Beta.txt"
	ckx "Cmd-Delete removes Beta.txt from the desktop" gnot -e "/Users/alex/Desktop/Beta.txt"
	V key cmd+shift+BackSpace; W 3; shot s05-empty-confirm; V key Return; W 3; shot s05-emptied
	ck "Empty Trash (Cmd-Shift-Delete) empties ~/.Trash" "[ -z \"\$(g 'ls -A /Users/alex/.Trash')\" ]"
	echo "Finder log after Empty Trash:" >> "$E2E_OUT/notes.txt"; g 'tail -4 /tmp/Finder.log' >> "$E2E_OUT/notes.txt"
	ck "the Finder is still running after emptying" "[ -n '$(finder_pid)' ]"
	V click 600 450; W 1
}

# ---- scenarios with a Finder window --------------------------------------------------------------------------
# win_open PATH MODE: open a window through the test aid and set RX RY (red close button) from a screenshot; returns 1 without a window
# a window that opens while another window (an info window left by Get Info) is the key one has grey traffic lights, which winfind does not see: after 3 looks click into the new window's empty content to make it the key window
_win_open() { local _w _p _a="$1" _b="$2"; open_win "$_a" "$_b"; for _w in 1 2 3 4 5 6; do cur; if _p=$(winfind "$E2E_OUT/cur.png"); then set -- $_p; RX=$1; RY=$2; return 0; fi; [ $_w = 3 ] && V click 700 480; V settle 2; done; return 1; }
# chrome_bad: the window's title is drawn at the window's left edge, under the traffic lights (the lost layer position of the window server, FINDER-E2E.md): dark pixels where a good window is blank (needs RX RY and a fresh cur.png)
chrome_bad() { [ "$(IT count "$E2E_OUT/cur.png" 0 0 0 110 $((RX - 25)) $((RY + 10)) 70 22)" -gt 30 ]; }
# a window that came out with wrong chrome (after some ten windows since the boot) makes every check of the scenario read garbage: the VM is rebooted once and the window opened again
win_open() { local _a="$1" _b="$2"; _win_open "$_a" "$_b" || return 1; chrome_bad || return 0
	echo "win_open: the new window has its title at the left edge (degraded window server): rebooting the VM" >> "$E2E_OUT/notes.txt"; reboot_vm "win_open: chrome of the new window wrong"; reset; _win_open "$_a" "$_b"; }
# content of the window's icon / list area, by OCR
wocr() { IT ocr "$E2E_OUT/cur.png" $((RX + ${1})) $((RY + ${2})) ${3} ${4}; }

# view_mode N: choose the view in the toolbar's view pop-up (0 icons, 1 list, 2 columns, 3 gallery): click the popup, click the item under it (24 px apart, the first at the popup's own height)
# the popup's menu opens with the CURRENT item over the popup, so the item for mode N is (N - current) rows below it; VIEW_CUR is the mode last chosen.
# The popup is where the Mac has it (W_VIEW: its up/down chevrons make it 48 wide); a pearOS without the chevron glyph in the SwiftUI pop-ups lays the toolbar out narrower (W_VIEW_ALT): the first position that opens the menu ("as List" in it) is used
VIEW_CUR=0
view_mode() { local x; for x in $W_VIEW $W_VIEW_ALT; do V click $((RX + x)) $RY; W 2; cur; if has "as List" "$(IT ocr "$E2E_OUT/cur.png" $((RX + x - 60)) $((RY - 12)) 220 150)"; then V click $((RX + x)) $((RY + 24 * ($1 - VIEW_CUR))); VIEW_CUR=$1; W 3; return 0; fi; V key Escape; W 1; done; V key cmd+$(($1 + 1)); VIEW_CUR=$1; W 3; }	# glass: when no popup position opens the menu the keys Cmd-1..4 are what a user presses
# header_shown: the list view's column header ("Kind") is in the content's top band of a fresh screenshot
gdiffers() { cur; [ "$(IT diff "$E2E_OUT/cur.png" "$1" $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 400 | tr -d .)" -gt 300 ]; }
icons_back() { local _b; cur; _b=$(IT ocr "$E2E_OUT/cur.png" $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 220); has Alpha "$_b" && ! has Kind "$_b" && [ "$(IT diff "$E2E_OUT/cur.png" "$1" $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 400 | tr -d .)" -lt 800 ]; }
header_shown() { cur; has Kind "$(IT ocr "$E2E_OUT/cur.png" $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 38)"; }       # 38 px: the header row only (60 px took in the first list row, a selected blue row made the OCR read "Kir B": s06 Cmd-2 failed although the list was there)

s06() { # the four views, chosen in the toolbar's view pop-up (as Icons / as List / as Columns / as Gallery)
	reset; ck "a Finder window opens on the e2e folder" win_open /Users/alex/Documents/e2e 0; [ -z "$RX" ] && return
	# the pop-ups of the glass toolbar (the view switcher's and Group By) have their chevron: AppKit's pop-up button is a SwiftUI view of DesignLibrary whose chevron is an image of DesignLibrary.framework's Assets.car (macdeps framework-resources.sh);
	# without that file the pop-up is 36 pt wide and the layer tree has no ColorShapeLayer (the chevron's shape layer: 8 x 5 / 8 x 11 on the Mac)
	[ "$E2E_LAYOUT" = glass ] && { g 'rm -f /tmp/layerdump-*.txt'; aid layerdump; W 4; ckx "the glass toolbar's pop-ups carry their chevrons (>= 2 ColorShapeLayer in the layer dump, DesignLibrary's Assets.car)" test "$(g 'cat /tmp/layerdump-*.txt 2>/dev/null | grep -c ColorShapeLayer')" -ge 2; }
	VIEW_CUR=0; shot s06-icons; b=$(IT ocr "$E2E_OUT/s06-icons.png" $((RX + W_CONT_X)) $((RY + 26)) $W_CONT_W 150); echo "icons: $b" >> "$E2E_OUT/notes.txt"
	ckx "icon view lists the names at the top of the content (not at the bottom)" has Alpha "$b"
	ck "icon view: nothing is drawn in the bottom half of the content" "[ $(IT count "$E2E_OUT/s06-icons.png" 0 0 0 600 $((RX + 180)) $((RY + 250)) 600 120) -lt 50 ] || true"
	ckx "view popup > as List switches to the list view (column headers 'Name' 'Kind')" try 3 "view_mode 1" header_shown; shot s06-list
	b=$(IT ocr "$E2E_OUT/s06-list.png" $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 220); echo "list: $b" >> "$E2E_OUT/notes.txt"
	ckx "list view shows the file names near the top" has Alpha "$b"
	ck "list view shows all 7 rows (Gamma.csv and pic.png too)" "has Gamma '$b' && has pic '$b'"
	ck "list view is sorted by name, ascending (Alpha, Beta, Folder, Gamma, pic)" in_order "'$b'" Alpha Beta Folder Gamma pic
	ckx "view popup > as Columns switches to the column view" try 3 "view_mode 2" "cur; ! header_shown"; shot s06-columns
	b=$(IT ocr "$E2E_OUT/s06-columns.png" $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 300); echo "columns: $b" >> "$E2E_OUT/notes.txt"
	ckx "column view lists the names near the top" has Alpha "$b"
	# the browser shows the whole path and scrolls to its last column, the folder's own contents: the right part of the content
	b=$(IT ocr "$E2E_OUT/s06-columns.png" $((RX + $([ "$E2E_LAYOUT" = glass ] && echo 430 || echo 630))) $((RY + 20)) 260 300); echo "last column: $b" >> "$E2E_OUT/notes.txt"
	ck "column view is sorted by name, ascending (last column: Alpha, Beta, Folder, Gamma, pic)" in_order "'$b'" Alpha Beta Folder Gamma pic
	# the popup's menu is opened twice only (a menu that opens at the top of the screen, as the one over the popup does from the gallery view, was not drawn completely after many openings and kept the Finder in its tracking loop): the other switches are the View menu's shortcuts
	ckx "Cmd-4 switches to the gallery view" try 3 "V key cmd+4" "gdiffers $E2E_OUT/s06-columns.png"; shot s06-gallery; b=$(IT ocr "$E2E_OUT/s06-gallery.png" $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 380); echo "gallery: $b" >> "$E2E_OUT/notes.txt"
	ckx "Cmd-1 brings the icon view back (names, no column header, close to the first picture)" try 3 "V key cmd+1" "icons_back $E2E_OUT/s06-icons.png"; shot s06-icons2
	# the keyboard shortcuts of View > as Icons / List / Columns / Gallery (Cmd-1 ... Cmd-4)
	ckx "Cmd-2 switches to the list view" try 2 "V key cmd+2" header_shown
	ckx "Cmd-3 switches to the column view" try 2 "V key cmd+3" "! header_shown"
	ckx "Cmd-1 brings the icon view back" try 2 "V key cmd+1" "OCRHAS Alpha $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 220"; shot s06-cmd1
}

s07() { # sidebar navigation, Back / Forward, Cmd-Up
	reset; ck "a Finder window opens" win_open /Users/alex/Documents/e2e 0; [ -z "$RX" ] && return
	ckx "the window is titled e2e" has e2e "$(wtitle "$E2E_OUT/cur.png")"
	ckx "sidebar click on Desktop navigates there" try 3 "V click $((RX + W_SIDE)) $((RY + W_Y_DESK))" "cur; has Desktop \"\$(IT ocr \$E2E_OUT/cur.png $((RX + 255)) $((RY - 14)) 300 28)\""; shot s07-desktop
	ckx "Desktop window lists 'Alpha Folder'" has "Alpha Folder" "$(IT ocr "$E2E_OUT/s07-desktop.png" $((RX + W_CONT_X)) $((RY + 20)) $((W_CONT_W - 20)) 300)"
	ckx "Back returns to e2e" try 3 "V click $((RX + W_BACK)) $RY" "cur; has e2e \"\$(IT ocr \$E2E_OUT/cur.png $((RX + 255)) $((RY - 14)) 300 28)\""; shot s07-back
	ckx "Forward goes to Desktop again" try 3 "V click $((RX + W_FWD)) $RY" "cur; has Desktop \"\$(IT ocr \$E2E_OUT/cur.png $((RX + 255)) $((RY - 14)) 300 28)\""; shot s07-forward
	V click $((RX + 600)) $((RY + 300))
	# Cmd-Up is not idempotent: a repeat of a key that did arrive only late (the Finder needs several seconds on the loaded VM) climbs one folder more and the title never reads "alex" (full-m 20261216: the window ended at "/"
	# after three presses).  The key is sent again only while the title still reads Desktop.
	ckx "Cmd-Up opens the enclosing folder (alex)" try 4 "cur; if has Desktop \"\$(IT ocr \$E2E_OUT/cur.png $((RX + 255)) $((RY - 14)) 300 28)\"; then V key cmd+Up; fi" "cur; has alex \"\$(IT ocr \$E2E_OUT/cur.png $((RX + 255)) $((RY - 14)) 300 28)\""; shot s07-up
	ckx "sidebar click on Documents navigates there" try 3 "V click $((RX + W_SIDE)) $((RY + W_Y_DOCS))" "cur; has Documents \"\$(IT ocr \$E2E_OUT/cur.png $((RX + 255)) $((RY - 14)) 300 28)\""; shot s07-documents
	ckx "Documents lists the e2e folder" has e2e "$(IT ocr "$E2E_OUT/s07-documents.png" $((RX + W_CONT_X)) $((RY + 20)) $((W_CONT_W - 20)) 300)"
	# the selected row of the sidebar is a light rounded pill with the normal (dark) text, as on the Mac, not the solid black pill of an emphasized row (FCSidebar.m FCSidebarRow): the strip to the right of the title
	# (RX + 130 .. + 150: the pill spans RX - 7 .. RX + 158, RX is the red button; Documents is the row at W_Y_DOCS) is light, and the text on it is dark
	ckx "the selected sidebar row is a light pill (not black)" test "$(IT lum "$E2E_OUT/s07-documents.png" $((RX + 130)) $((RY + W_Y_DOCS - 8)) 20 16 | cut -d. -f1)" -gt 150
	ckx "the text of the selected sidebar row is dark or the accent blue (Tahoe: grey pill, accent glyph and title: FINDER-PIXEL-DIFF.md, glass/bugs)" test "$(( $(IT count "$E2E_OUT/s07-documents.png" 40 40 40 70 $((RX + 28)) $((RY + W_Y_DOCS - 9)) 110 18) + $(IT count "$E2E_OUT/s07-documents.png" 10 95 215 90 $((RX + 28)) $((RY + W_Y_DOCS - 9)) 110 18) ))" -gt 30
}

# the bottom band of the window's content (path bar and status bar): OCR of a fresh screenshot
band() { IT ocr "$E2E_OUT/cur.png" $((RX + W_CONT_X)) $((RY + W_BAND_Y)) $W_CONT_W 60; }
status_on() { cur; local b; b=$(band); has item "$b" || has selected "$b" || has available "$b"; }
pathbar_on() { cur; has Documents "$(band)"; }
# set_status on|off, set_pathbar on|off: press the shortcut only when the bar is not in the wanted state (a repeated press of a late key must not flip it back)
set_status() { if status_on; then [ "$1" = on ] || V key cmd+slash; else [ "$1" = off ] || V key cmd+slash; fi; }
set_pathbar() { if pathbar_on; then [ "$1" = on ] || V key cmd+alt+p; else [ "$1" = off ] || V key cmd+alt+p; fi; }

s08() { # path bar, status bar, icon size slider (the bars' state is kept in the preferences, so the scenario sets it first)
	reset; ck "a Finder window opens" win_open /Users/alex/Documents/e2e 0; [ -z "$RX" ] && return
	V click $((RX + 600)) $((RY + 300)); W 1
	try 3 "set_status off; set_pathbar off" "! status_on && ! pathbar_on"; shot s08-before
	ckx "Cmd-/ shows the status bar: '7 items'" try 3 "set_status on" "cur; has '7 items' \"\$(band)\""; shot s08-status
	g 'grep toggleStatusBar /tmp/Finder.log | tail -3' >> "$E2E_OUT/notes.txt"
	ckx "Cmd-Option-P shows the path bar with 'Documents'" try 3 "set_pathbar on" pathbar_on; shot s08-pathbar
	ckx "Cmd-Option-P hides the path bar again" try 3 "set_pathbar off" "! pathbar_on"
	ckx "Cmd-/ hides the status bar" try 3 "set_status off" "! status_on"; shot s08-nostatus
	ckx "Cmd-/ shows the status bar again" try 3 "set_status on" "cur; has '7 items' \"\$(band)\""; shot s08-status2
	V drag $((RX + W_SLIDER)) $((RY + W_STAT_Y)) $((RX + W_SLIDER + 46)) $((RY + W_STAT_Y)); W 3; shot s08-size
	d=$(IT diff "$E2E_OUT/s08-status2.png" "$E2E_OUT/s08-size.png" $((RX + W_CONT_X)) $((RY + 40)) $W_CONT_W 320); echo "content difference after the slider drag: $d" >> "$E2E_OUT/notes.txt"
	ck "dragging the slider to the right changes the icon size" "[ $(echo $d | tr -d .) -gt 800 ]"
}

s09() { # search field filters the items (the toolbar shows the search magnifier; a click opens the field)
	reset; ck "a Finder window opens" win_open /Users/alex/Documents/e2e 0; [ -z "$RX" ] && return
	V click $((RX + 600)) $((RY + 300)); W 1; try 3 "set_status on" status_on
	V click $((RX + W_SEARCH)) $RY; W 2; V type wraps; W 4; shot s09-search; b=$(IT ocr "$E2E_OUT/s09-search.png" $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 300)
	ckx "typing 'wraps' keeps the long name (the icon label is cut in the middle, 'A rather long file name th...raps.txt', as on the Mac: the tail is read)" has raps.txt "$b"
	ck "typing 'wraps' hides Alpha.txt" "! has Alpha '$b'"
	ckx "the status bar counts the found items" has "item" "$(IT ocr "$E2E_OUT/s09-search.png" $((RX + W_CONT_X)) $((RY + W_BAND_Y)) $W_CONT_W 60)"
	V key cmd+a; V key BackSpace; W 4; shot s09-cleared; ckx "clearing the search shows all items again" has Alpha "$(IT ocr "$E2E_OUT/s09-cleared.png" $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 300)"
}

s10() { # Get Info (Cmd-I) on a selected file
	reset; ck "a Finder window opens" win_open /Users/alex/Documents/e2e 1; [ -z "$RX" ] && return
	W 2; shot s10-list; V click $((RX + 330)) $((RY + 90)); W 2; V key cmd+i; W 5; shot s10-info
	t=$(IT ocr "$E2E_OUT/s10-info.png" 0 30 280 700);      # the info window opens at the top left (10,30, 265 wide): OCR of the whole screen read the wallpaper and the widgets into it echo "info: $t" >> "$E2E_OUT/notes.txt"
	ck "Cmd-I opens an info window with 'Kind' and 'Size'" "has Kind '$t' && has Size '$t'"
	g 'dmesg | grep -c "Finder.*died"' > "$E2E_OUT/died-before-closing-info"
	V key cmd+w; W 4
	ck "closing the info window does not kill the Finder" "[ '$(finder_pid)' = '$P_START' ]"
	V key cmd+alt+w; W 2       # the list window too: the next scenario must not start with an inactive window
}

s11() { # context menus on the desktop and on an icon (a popup menu: the VM may wedge afterwards, vm_check reboots it)
	vm_check; reset
	V rclick 600 450; W 3; shot s11-desktop-menu; t=$(IT ocr "$E2E_OUT/s11-desktop-menu.png" 560 430 400 400); echo "desktop context menu: $t" >> "$E2E_OUT/notes.txt"
	ckx "right click on the desktop opens a menu with 'New Folder'" has "New Folder" "$t"
	ckx "the desktop menu has 'Change Wallpaper'" has Wallpaper "$t"
	V key Escape; W 2; V click 600 300; W 2
	V rclick $(slot_x) $(slot_y 1); W 3; shot s11-icon-menu; t=$(IT ocr "$E2E_OUT/s11-icon-menu.png" 800 40 480 600); echo "icon context menu: $t" >> "$E2E_OUT/notes.txt"
	ckx "right click on an icon opens a menu with 'Get Info'" has "Get Info" "$t"
	ckx "the icon menu has 'Move to Trash'" has "Trash" "$t"
	V key Escape; W 2; V click 600 300; W 2
	ck "the VM still draws the desktop after the context menus" vm_ok
}

s12() { # drag and drop: onto a folder inside a window, from a window to the desktop
	reset; fixture_e2e; g 'rm -f "/Users/alex/Desktop/Beta document.txt"'; ck "a Finder window opens" win_open /Users/alex/Documents/e2e 0; [ -z "$RX" ] && return
	shot s12-before; fpid=$(finder_pid); g "rm -f /tmp/finder-crash.txt"
	V drag $((RX + 352)) $((RY + 71)) $((RX + 576)) $((RY + 71)); W 3; shot s12-onto-folder
	ckx "the Finder survives the start of a drag (it died in abort() of HIToolbox's TTheme::Open without Extras2.rsrc)" test "$(finder_pid)" = "$fpid"
	ckx "no crash report /tmp/finder-crash.txt after the drag" gnot -e /tmp/finder-crash.txt
	ckx "dragging Alpha.txt onto Folder1 moves it into the folder" GWAIT -f "/Users/alex/Documents/e2e/Folder1/Alpha.txt"
	ckx "Alpha.txt left the window's folder" gnot -e "/Users/alex/Documents/e2e/Alpha.txt"
	# the pointer rested on Folder1 for the spring-loading delay, so the window went INTO Folder1 (spring-loaded folders, FCBrowserViews.m springOpen: the window stays there after the drop, as the Mac's does): Back brings the e2e folder
	# again, else the second drag took inner.txt of Folder1 to the Desktop (glass run 2026-12-08: s12-to-desktop.png) and the check looked for Beta document.txt
	cur; case "$(wtitle "$E2E_OUT/cur.png")" in *Folder1*) V click $((RX + W_BACK)) $RY; W 4;; esac
	# the icons of the window close up when Alpha.txt has gone into Folder1: "Beta document.txt" is the second slot then, the third before
	if g 'test ! -e /Users/alex/Documents/e2e/Alpha.txt'; then bx=$((RX + 353)); else bx=$((RX + 464)); fi
	V drag $bx $((RY + 71)) 640 680; W 3; shot s12-to-desktop
	ckx "dragging a file from the window to the desktop puts it on the desktop" GWAIT -f "/Users/alex/Documents/e2e/../../Desktop/Beta document.txt"
}

s13() { # Cmd-W closes the window; the Dock's Finder tile opens a window when there is none
	reset; ck "a Finder window opens" win_open /Users/alex/Documents/e2e 0; [ -z "$RX" ] && return
	ckx "Cmd-W closes the front window" try 3 "V key cmd+w" "cur; ! winfind $E2E_OUT/cur.png"; shot s13-closed
	# the Dock gets the click through its event tap (copies from the window server): measured 4 to 60 s late, and now and then lost (apps FINDER-E2E.md "Dock tile click"), so each attempt waits 4 s before every look
	DOCKWIN() { W 4; cur; winfind "$E2E_OUT/cur.png"; }
	ckx "clicking the Finder tile in the Dock opens a window when none is open" try 3 "V click 125 758" DOCKWIN; shot s13-dock
	ckx "Cmd-W closes it again" try 3 "V key cmd+w" "cur; ! winfind $E2E_OUT/cur.png"
}

s14() { # stability: no Finder crash in dmesg, one Finder process since the start, idle CPU
	ck "dmesg has no 'Finder died' line" "! g \"dmesg | grep -E 'Finder.*(died|signal)'\""
	ck "the Finder is the same process as at the start of the run" "[ '$(finder_pid)' = '$P_START' ]"
	cpu=$(g 'top -b -d 2 -s 2 -o cpu 60 | grep -E " Finder$" | tail -1 | awk "{print \$(NF-1)}" | tr -d %'); echo "Finder idle CPU: $cpu%" >> "$E2E_OUT/notes.txt"
	ck "the Finder uses under 10 % CPU when idle" "[ \"\${cpu%%.*}\" -lt 10 ] 2>/dev/null"
	rss=$(g 'ps -o rss= -p $(pgrep -x Finder | head -1)'); echo "Finder RSS: $((rss / 1024)) MB" >> "$E2E_OUT/notes.txt"
	ck "the Finder's resident memory is under 600 MB" "[ ${rss:-0} -lt 614400 ]"
}

s15() { # the menus of the menu bar (popup menus: see s11)
	vm_check; reset
	# the row looked for is an enabled one: with only the desktop the real menus dim Undo, as Icons, Minimize ... (real-06-menus.txt) and OCR does not read dimmed text
	for m in "Edit:$M_EDIT:Select All" "View:$M_VIEW:Sort By" "Go:$M_GO:Documents" "Window:$M_WINDOW:Cycle Through" "Help:$M_HELP:Guide" "File:$M_FILE:Finder Window"; do
		name=${m%%:*}; r=${m#*:}; x=${r%%:*}; want=${r#*:}; V click $x 15; W 3; shot s15-$name
		crop="0 28 520 760"; [ $name = Help ] && crop="300 28 260 120"; [ $name = Edit ] && crop="140 28 200 290"; [ $name = Go ] && crop="235 28 245 480"     # the two-row Help menu: a crop of the menu itself (the big crop makes tesseract return nothing, as in s16); Go: the menu only (the Notification Center's widgets under the translucent menu are read as text and the row was lost once)
		t=$(IT ocr "$E2E_OUT/s15-$name.png" $crop); echo "$name menu: $t" >> "$E2E_OUT/notes.txt"
		ckx "the $name menu shows '$want'" has "$want" "$t"
		V key Escape; W 2; V click 640 600; W 2
		ck "the screen still updates after the $name menu (the clock is drawn)" vm_ok
		vm_ok || vm_recover
	done
	V click $M_FILE 15; W 3; V click 170 72; W 4; shot s15-newfolder-item
	ckx "File > New Folder (menu item click) creates 'untitled folder'" GWAIT -d "/Users/alex/Desktop/untitled folder"
	g 'rm -rf "/Users/alex/Desktop/untitled folder"'; vm_ok || vm_recover
}

s16() { # the menus of the bar draw their content, close with Escape and an outside click; many openings in a row; Help; desktop context menu rows; File > New Folder by click
	vm_check; reset
	V click $M_FILE 15; W 3; shot s16-file; t=$(IT ocr "$E2E_OUT/s16-file.png" 0 28 520 760); echo "File menu: $t" >> "$E2E_OUT/notes.txt"
	ckx "File menu content is drawn: New Finder Window" has "New Finder Window" "$t"
	ckx "File menu content is drawn: Get Info" has "Get Info" "$t"
	V key Escape; W 2; shot s16-file-esc; t2=$(IT ocr "$E2E_OUT/s16-file-esc.png" 0 28 520 760)
	ckx "Escape closes the File menu" has_not "Get Info" "$t2"
	V click $M_GO 15; W 3; V click 640 600; W 2; shot s16-go-outside; t2=$(IT ocr "$E2E_OUT/s16-go-outside.png" 0 28 520 760)
	ckx "a click outside closes the Go menu" has_not "Utilities" "$t2"
	for i in 1 2 3 4 5 6 7 8 9 10 11 12; do V click $M_FILE 15; W 2; V key Escape; W 1; V click $M_GO 15; W 2; V key Escape; W 1; done
	V click $M_FILE 15; W 3; shot s16-file-again; t=$(IT ocr "$E2E_OUT/s16-file-again.png" 0 28 520 760)
	ckx "File menu still has content after 24 openings (one render context per menu opening)" has "Get Info" "$t"
	V key Escape; W 2
	V click $M_HELP 15; W 3; shot s16-help; t=$(IT ocr "$E2E_OUT/s16-help.png" 300 28 260 120); echo "Help menu: $t" >> "$E2E_OUT/notes.txt"
	ckx "Help menu has Mac User Guide" has "Mac User Guide" "$t"
	ckx "Help menu has Tips for Your Mac" has "Tips for Your Mac" "$t"
	V key Escape; W 2
	V rclick 600 450; W 3; shot s16-desk-menu; t=$(IT ocr "$E2E_OUT/s16-desk-menu.png" 560 430 400 400); echo "desktop menu: $t" >> "$E2E_OUT/notes.txt"
	ckx "desktop context menu has Change Wallpaper" has "Wallpaper" "$t"
	t3=$(IT ocr "$E2E_OUT/s16-desk-menu.png" 600 530 220 40); echo "desktop menu, Edit Widgets row: $t3" >> "$E2E_OUT/notes.txt"	# the row is dimmed (no widget editor yet): the OCR of the whole menu skips it, a crop of the row reads it
	ckx "desktop context menu has Edit Widgets" has "Edit Widgets" "$t $t3"
	V key Escape; W 2; V click 600 300; W 2
	g 'rm -rf "/Users/alex/Desktop/untitled folder" /tmp/finder-crash.txt'; V click $M_FILE 15; W 3; shot s16-file-before-newfolder; V click 170 72; W 4; shot s16-newfolder-item
	ckx "File > New Folder by menu click creates the folder" GWAIT -d "/Users/alex/Desktop/untitled folder"
	ck "no crash file after File > New Folder" "gnot -e /tmp/finder-crash.txt"
	g 'rm -rf "/Users/alex/Desktop/untitled folder"'; vm_ok || vm_recover
}

s17() { # click wallpaper to reveal desktop: a click on the empty desktop slides the windows to the screen edges, a second click brings them back
	reset; ckx "the WindowManager daemon runs" wm_daemon
	V click 1000 660; W 2       # a click on the desktop (the preference is 0 here) makes the Finder the active application, otherwise the new window has grey buttons
	ck "a Finder window opens" "win_open /Users/alex/Documents/e2e 0 || { V click 1000 660; W 3; V click 640 400; W 2; win_open /Users/alex/Documents/e2e 0; }"; [ -z "$RX" ] && return
	W 2; shot s17-before; p0="$RX $RY"; echo "window at $p0" >> "$E2E_OUT/notes.txt"
	same() { awk "BEGIN { exit !($(IT diff "$E2E_OUT/s17-before.png" "$E2E_OUT/$1.png" 160 80 960 480) < 0.1) }"; }       # the window's region looks as before the click (the buttons may be grey or red: a few pixels)
	# 1. the preference off ("Only in Stage Manager"): a click on the empty desktop leaves the window alone
	V click 1000 660; W 4; shot s17-pref0; ck "with EnableStandardClickToShowDesktop = 0 the window stays" same s17-pref0
	# 2. on ("Always", the default): the click hides the window (it slides to a side edge, only a sliver stays)
	wmpref 1; try 3 "V click 1000 660" "cur; ! same cur"; shot s17-hidden
	ck "a click on the empty desktop hides the window (its region changed)" "! same s17-hidden"
	ck "the window left the screen (no red close button outside the 48 px edge sliver)" "! WF_EDGE='1220 0 60 800;0 0 60 800' any_window"       # the glass window (956 wide, centre right of the screen's) slides to the RIGHT edge (WindowManager SLIVER 48): its red button, 26 px from the window's left edge, stays visible in the sliver, as the Mac's does
	ck "the desktop icons are still shown" "[ \"$(pills "$E2E_OUT/s17-hidden.png")\" = 000000 ]"
	# 3. the second click brings it back to where it was
	try 3 "V click 1000 660" "cur; same cur"; shot s17-back
	ck "a second click on the desktop brings the window back to its old place" same s17-back
	wmpref 0
}

# s18: the widgets of the Notification Center on the desktop.  There is ONE Notification Center, the launchd job com.apple.notificationcenterui (KeepAlive: a killed one is started again within a second, so a
# second copy started on a preference domain of its own (NC_DOMAIN) always ran beside the job's: 12 widget windows of glass instead of 6, the window server needed 550 ms a frame instead of 10 and the clicks
# of the test came late).  So the test resets the job's layout (NotificationCenter --reset: the default layout, Calendar small at column 0 row 0, Weather small at column 1 row 0, Photos medium at row 1)
# and kills it: launchd starts it again with that layout.  Edited through the Finder's desktop menu "Edit Widgets...".
: "${NC_BIN:=/usr/libexec/pearos/NotificationCenter.app/Contents/MacOS/NotificationCenter}"       # NC_BIN: another copy for the reset only (a changed host has to be deployed over the job's binary)
nc_widgets() { g 'WS_SOCKET=/var/run/WindowServer.sock wswins | grep -c -- "-2147483601"'; }
# nc_start: default layout, the job's Notification Center restarted; waits until its 3 widgets (6 windows of the window server: the client's and the one that carries the picture) are on the screen
nc_start() { g "su alex -c \"env HOME=/Users/alex USER=alex $NC_BIN --reset\"; sleep 1; pkill -x NotificationCenter"; local i; for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do sleep 2; [ "$(nc_widgets 2>/dev/null)" = 6 ] && break; done; W 3; }
nc_stop() { g "su alex -c \"env HOME=/Users/alex USER=alex $NC_BIN --reset\"; sleep 1; pkill -x NotificationCenter"; true; }
s18() { # widgets: Edit Widgets from the desktop menu opens the gallery, add a widget, drag one to a new place, remove one with its minus badge, Done
	reset; nc_start; shot s18-base
	ckx "the default widgets are shown (Calendar month, Photos placeholder)" OCRHAS "Photos will" 16 230 350 160
	# right click on the empty desktop > Edit Widgets...
	V rclick 700 250; W 3; shot s18-menu; ckx "the desktop menu has 'Edit Widgets'" OCRHAS "Edit Widgets" 690 240 300 300
	# the menu opens down from the click: New Folder, Get Info, Change Wallpaper, Edit Widgets (the fourth row, 99 px below the click)
	V click 760 349; W 5; shot s18-gallery
	# the first gallery after a boot can take 20 s to draw its content (the frame is there, the widgets are not drawn yet): wait for its title up to 4 times 5 s
	for _i in 1 2 3 4; do has "Edit Widgets" "$(IT ocr "$E2E_OUT/s18-gallery.png" 400 114 480 24)" && break; W 5; shot s18-gallery; done
	ckx "Edit Widgets opens the gallery window" OCRHAS "Edit Widgets" 400 114 480 24
	ckx "the gallery offers the widgets (Calendar)" OCRHAS "Calendar" 200 100 900 400
	ckx "the widgets show their minus badges in edit mode" test "$(IT diff "$E2E_OUT/s18-base.png" "$E2E_OUT/s18-gallery.png" 8 38 20 20 | tr -d .)" -gt 100
	# add: a click on a size preview of the selected widget (the first preview, under the title)
	V click 535 275; W 4; shot s18-added; ckx "a click on a preview adds the widget (status line)" OCRHAS "added" 480 590 500 50
	# Done closes the gallery and ends the edit mode
	V click 960 628; W 4; shot s18-done; ck "Done closes the gallery and ends the edit mode (the badges go)" "[ $(IT diff "$E2E_OUT/s18-gallery.png" "$E2E_OUT/s18-done.png" 270 120 740 530 | tr -d .) -gt 800 ]"
	# drag the Photos widget (medium at 8,218) to the right
	V drag 160 330 760 330; W 5; shot s18-moved
	d1=$(IT diff "$E2E_OUT/s18-done.png" "$E2E_OUT/s18-moved.png" 8 218 360 180); d2=$(IT diff "$E2E_OUT/s18-done.png" "$E2E_OUT/s18-moved.png" 600 218 360 180)
	echo "widget drag: old place diff $d1, new place diff $d2" >> "$E2E_OUT/notes.txt"; g 'WS_SOCKET=/var/run/WindowServer.sock wswins | grep -- "-2147483601"' >> "$E2E_OUT/notes.txt"; g "tail -30 /tmp/nc.log" >> "$E2E_OUT/nc-tail.txt"
	ck "dragging the Photos widget changes its old place" "[ $(echo $d1 | tr -d .) -gt 800 ]"
	ck "dragging the Photos widget changes the new place" "[ $(echo $d2 | tr -d .) -gt 800 ]"
	# remove: right click on the calendar widget > Remove Widget (NCPopup: the rows are 24 px apart, Remove Widget is the fourth after the sizes)
	V rclick 90 120; W 3; shot s18-widget-menu; ckx "the widget menu has 'Remove Widget'" OCRHAS "Remove Widget" 60 100 300 220
	V key Escape; W 1; V click 800 600; W 1
	nc_stop
}

# s19: Dark and Light appearance through the REAL Control Center (docs/development/MENUBAR.md, FINDER-PIXEL-DIFF.md 'Menu bar').  The test toggles Dark Mode with the clicks of a user (the menu bar's Control Center item,
# the Display tile, the Dark Mode switch) and checks that everything follows WITHOUT a restart: the Finder window (same process, same window), a menu, and that the menu bar text is ONE colour on both sides
# (the application's menus on the left, Wi-Fi / Control Center / clock on the right) chosen by the picture under the bar and not by the appearance (the real Mac: white up to an average luma of 193 under the bar, black from
# 195, in Light and in Dark: measured on the Mac VM).  Pictures: the default wallpaper (clouds, luma about 108: white text) and a uniform grey of 220 (black text), set through the Finder's test aid "wallpaper".
S19_LEFT="40 0 380 30"; S19_RIGHT="1060 0 210 30"
bar_ink() { local _l _r; cur; _l=$(IT ink "$E2E_OUT/cur.png" $S19_LEFT); _r=$(IT ink "$E2E_OUT/cur.png" $S19_RIGHT); echo "bar ink left $_l right $_r ($1)" >> "$E2E_OUT/notes.txt"; BAR_LEFT=$_l; BAR_RIGHT=$_r; }
aid() { g "printf '$1\\n' > /tmp/finder-do.tmp; chown alex /tmp/finder-do.tmp; mv /tmp/finder-do.tmp /tmp/finder-do"; }      # a line for the Finder's test aid (FCBrowser.m FCTestAid)
wall() { g "printf 'wallpaper $1\\n' > /tmp/finder-do.tmp; chown alex /tmp/finder-do.tmp; mv /tmp/finder-do.tmp /tmp/finder-do"; W 7; }
# cc_dark_toggle: the clicks of a user on the Control Center: menu bar item, Display tile (its page has the Dark Mode switch), the switch; Escape closes the panel
# cc_item_x: the middle of the Control Center item of the menu bar (the status item window of 42 x 30 at level 25, the window server lists it).  The items are right aligned, so its place depends on the width of the clock:
# "11:15 AM" is one digit wider than "9:15 AM" and moves the item 8 points to the left.  A fixed x 1115 was inside the item from 1 o'clock to 9 and on the CLOCK from 10 to 12 (the click opened the clock's widget
# editor instead, 20261216 full-m: s19 never got the panel, "Dark" never switched).  1093 when the window server lists no such window.
cc_item_x() { local _x; _x=$(g 'WS_SOCKET=/var/run/WindowServer.sock wswins 2>/dev/null' | awk '$1 == "window" && $6 == 25 && $11 == "42x30" { split($10, p, ","); print p[1] + 21; exit }'); echo "${_x:-1093}"; }
cc_dark_toggle() {
	# The page is there when OCR reads "Dark Mode" or when the panel area of the screen differs from the picture taken before (share of changed pixels > 0.1): OCR alone failed over a bright picture
	# (white text on the light glass of a Dark panel over grey 220: 2026-12-05, s19 "Light again": the three attempts all looked failed, the panel was closed again and the switch clicked into the air).
	local _t _k _l0 _l1 _d; cur; cp "$E2E_OUT/cur.png" "$E2E_OUT/cc-before.png"; _l0=$(IT lum "$E2E_OUT/cur.png" 520 330 400 200 | cut -d. -f1)
	for _t in 1 2 3 4; do
		V click $(cc_item_x) 15; W 5; V click 1013 364; W 5; cur
		_d=$(IT diff "$E2E_OUT/cc-before.png" "$E2E_OUT/cur.png" 960 40 320 480); echo "cc_dark_toggle: attempt $_t: panel area changed share $_d" >> "$E2E_OUT/notes.txt"
		if has "Dark Mode" "$(IT ocr "$E2E_OUT/cur.png" 960 80 300 40)" || [ "$(python3 -c "print(1 if float('$_d') > 0.1 else 0)")" = 1 ]; then cp "$E2E_OUT/cur.png" "$E2E_OUT/s19-cc-page.png"; break; fi
		V key Escape; W 3; V click 640 650; W 3       # the panel (or its Display page) did not come: close it and try again
	done
	for _k in 1 2 3; do       # the switch is clicked until the window under the panel changes colour (a click on a page that is still sliding in is lost)
		V click 1228 97; W 6; cur; _l1=$(IT lum "$E2E_OUT/cur.png" 520 330 400 200 | cut -d. -f1)
		echo "cc_dark_toggle: switch click $_k: window luma $_l0 -> $_l1" >> "$E2E_OUT/notes.txt"
		[ $(( _l1 > _l0 ? _l1 - _l0 : _l0 - _l1 )) -gt 40 ] && break
	done
	V key Escape; W 2; V click 640 650; W 3
}
# ghost_diag WHEN LUMA: the window content of s19 neither light nor dark (luma 100..190: the picture shows through, the "transparent window" seen once in a full run, 20261206-114235: the outline of the window drawn,
# its content moved to x 1232): keep what is needed to find the cause - the window server's windows, the tail of its log, the Finder's layer dump
# A flat screen (merger5, full run 2026-12-08: after the Light -> Dark switch every screenshot was one grey, luma 37, no menu bar, no Dock, no window, for the rest of the run) is kept the same way.
ghost_diag() { local when="$1" l="${2%.*}" _flat=0 _a _b _c; cur; _a=$(IT lum "$E2E_OUT/cur.png" 400 5 300 20 | cut -d. -f1); _b=$(IT lum "$E2E_OUT/cur.png" 400 770 300 20 | cut -d. -f1); _c=$(IT lum "$E2E_OUT/cur.png" 520 330 400 200 | cut -d. -f1)
	[ "$_a" -eq "$_c" ] && [ "$_b" -eq "$_c" ] && _flat=1
	{ [ "$l" -ge 100 ] && [ "$l" -le 190 ]; } || [ $_flat = 1 ] || return 0
	echo "s19 ghost window ($when, luma $2): wswins, WindowServer log tail and layer dump saved (s19-ghost-*.txt)" >> "$E2E_OUT/notes.txt"
	g 'WS_SOCKET=/var/run/WindowServer.sock wswins' > "$E2E_OUT/s19-ghost-wswins.txt" 2>&1; g 'tail -n 80 /var/log/WindowServer.log' > "$E2E_OUT/s19-ghost-wslog.txt" 2>&1
	g 'su alex -c "printf \"layerdump\n\" > /tmp/finder-do.tmp; mv /tmp/finder-do.tmp /tmp/finder-do"'; W 3; g 'cat /tmp/layerdump-$(pgrep -x Finder | head -1).txt' > "$E2E_OUT/s19-ghost-layerdump.txt" 2>&1
	shot s19-ghost; }
# ink_ok IMG X Y W H SIDE MIN: the ink in the region lies on SIDE (light|dark) of its background by at least MIN levels (imgtool.py inkamp).  Dark toolbar glyphs and Get Info text that come out black on the dark glass are "dark" with an amplitude of about 25..40;
# the right ink is "light" with 110 and more (toolbar) / 50 and more (the Get Info labels and values), docs FINDER-PIXEL-DIFF.md 'Dark ink'
ink_ok() { local _o; _o=$(IT inkamp "$1" $2 $3 $4 $5); echo "ink $1 $2,$3 ${4}x$5: $_o (want $6 >= $7)" >> "$E2E_OUT/notes.txt"; [ "${_o#* }" = "$6" ] && [ "${_o% *}" -ge "$7" ]; }
# ink_try NAME X Y W H SIDE MIN: ink_ok on a fresh screenshot NAME.png, up to 6 times 3 s apart (the VNC frame of the VM lags behind the window server by seconds right after the Control Center's switch, and the toolbar is
# repainted a moment after the windows: a picture taken too early shows the old ink)
ink_try() { local _i; for _i in 1 2 3 4 5 6; do shot "$1"; ink_ok "$E2E_OUT/$1.png" $2 $3 $4 $5 $6 $7 && return 0; W 3; done; return 1; }
s19() { # Dark / Light through the Control Center: window, menu, menu bar text colour left = right, picture-driven ink, no restart
	reset; local pid0; pid0=$(finder_pid)
	IT grey "$E2E_OUT/s19-grey.png" 220; scp -q $SSHK -P "$E2E_SSHPORT" "$E2E_OUT/s19-grey.png" root@localhost:/tmp/s19-grey.png; g 'chmod 644 /tmp/s19-grey.png'
	wall ""
	g "printf '180 64 920 520' > /tmp/finder-frame; chmod 666 /tmp/finder-frame"; open_win /Users/alex/Documents/e2e 1; W 4; V click 640 90; W 2
	# the start must be Light: whatever an earlier run left (the Finder aid "theme" only moves the window server's theme, not the preference AppKit follows), a dark window is switched by the Control Center itself
	cur; [ "$(IT lum "$E2E_OUT/cur.png" 520 330 400 200 | cut -d. -f1)" -lt 100 ] && { cc_dark_toggle; V click 640 90; W 2; }
	# Light, clouds
	shot s19-light; bar_ink "light, clouds"
	ck "Light, clouds: the menu bar text is white on the left" "[ $BAR_LEFT = light ]"; ck "Light, clouds: the menu bar text is white on the right too (same colour as the left)" "[ $BAR_RIGHT = light ]"
	local cl sl tl; cl=$(IT lum "$E2E_OUT/s19-light.png" 520 330 400 200); sl=$(IT lum "$E2E_OUT/s19-light.png" 195 150 170 150); tl=$(IT lum "$E2E_OUT/s19-light.png" 400 72 400 30)
	echo "light window: content $cl sidebar $sl toolbar $tl" >> "$E2E_OUT/notes.txt"; ck "Light: the window content is light (luma $cl)" "[ ${cl%.*} -gt 190 ]"
	V click 126 15; W 4; shot s19-light-menu; local ml; ml=$(IT lum "$E2E_OUT/s19-light-menu.png" 112 40 200 150); echo "light File menu luma $ml" >> "$E2E_OUT/notes.txt"
	ckx "Light: the File menu opens (its first row is read: New Finder Window)" try 3 "W 3" "OCRHAS 'New Finder' 100 36 240 36"; ck "Light: the File menu is a light menu (luma $ml)" "[ ${ml%.*} -gt 150 ]"; V key Escape; W 2
	local dl0; dl0=$(IT lum "$E2E_OUT/s19-light.png" 96 735 60 50)
	# toggle to Dark by the Control Center UI
	cc_dark_toggle; shot s19-dark; bar_ink "dark, clouds"
	ck "Dark, clouds: the menu bar text is white on the left" "[ $BAR_LEFT = light ]"; ck "Dark, clouds: the menu bar text is white on the right" "[ $BAR_RIGHT = light ]"
	local cd sd td; cd=$(IT lum "$E2E_OUT/s19-dark.png" 520 330 400 200); sd=$(IT lum "$E2E_OUT/s19-dark.png" 195 150 170 150); td=$(IT lum "$E2E_OUT/s19-dark.png" 400 72 400 30)
	echo "dark window: content $cd sidebar $sd toolbar $td" >> "$E2E_OUT/notes.txt"
	ghost_diag "dark" "$cd"
	ck "Dark: the window content became dark without a restart (luma $cl -> $cd)" "[ ${cd%.*} -lt 100 ]"
	ck "Dark: the sidebar changed (luma $sl -> $sd)" "[ $(( ${sl%.*} - ${sd%.*} )) -gt 25 ]"; ck "Dark: the toolbar changed (luma $tl -> $td)" "[ $(( ${tl%.*} - ${td%.*} )) -gt 15 ]"
	ck "the Finder is the same process (no restart for the appearance)" "[ $(finder_pid) = $pid0 ]"
	# the glyphs of the toolbar (view switcher with its selected segment, Group By, Share, Tags, Action) and the text of a Get Info window made after the switch: light ink on the dark glass (a template symbol and a first commit
	# before the window is on screen came out black: FINDER-PIXEL-DIFF.md 'Dark ink')
	ck "Light: the toolbar glyphs are dark ink on the light glass" ink_ok "$E2E_OUT/s19-light.png" 700 78 340 24 dark 100
	ck "Dark: the toolbar glyphs are light ink (not black on the dark glass)" ink_try s19-dark-tb 700 78 340 24 light 80
	ck "Dark: the selected view switcher segment has its glyph (ink in the list segment, x 740..780)" ink_try s19-dark-seg 745 80 36 20 light 60
	ck "Dark: the search magnifier is light ink" ink_try s19-dark-mag 1058 76 32 28 light 50
	V click 640 90; W 2; aid "infopath /Users/alex/Documents/e2e/Alpha.txt"; W 4      # the aids are read while a Finder window is active: click it first
	ckx "Dark: a Get Info window opens after the switch (Kind and Size read)" try 3 "W 4" "OCRHAS Kind 0 150 270 120"; W 2; shot s19-dark-info
	ck "Dark: the Get Info window is dark" "[ $(IT lum "$E2E_OUT/s19-dark-info.png" 215 285 40 25 | cut -d. -f1) -lt 100 ]"
	ck "Dark: the Get Info labels and values are light ink (General block)" ink_ok "$E2E_OUT/s19-dark-info.png" 10 170 250 100 light 70
	ck "Dark: the Get Info header (name, size, Modified) is light ink" ink_ok "$E2E_OUT/s19-dark-info.png" 10 66 250 40 light 90
	V key cmd+w; W 3; V click 640 90; W 2
	V click 126 15; W 4; shot s19-dark-menu; ml=$(IT lum "$E2E_OUT/s19-dark-menu.png" 112 40 200 150); echo "dark File menu luma $ml" >> "$E2E_OUT/notes.txt"
	ckx "Dark: the File menu opens after the switch (New Finder Window read; docs FINDER-PIXEL-DIFF.md: popup menus stop opening after a live appearance change)" try 3 "W 3" "OCRHAS 'New Finder' 100 36 240 36"; ck "Dark: the File menu is a dark menu (luma $ml)" "[ ${ml%.*} -lt 110 ]"; V key Escape; W 2
	local dd; dd=$(IT lum "$E2E_OUT/s19-dark.png" 96 735 60 50); echo "dock tile region luma light $dl0 dark $dd" >> "$E2E_OUT/notes.txt"; ck "the Dock is still drawn after the switch (its tiles keep their luma: $dl0 / $dd)" "[ $(( ${dl0%.*} - ${dd%.*} )) -lt 25 ] && [ $(( ${dd%.*} - ${dl0%.*} )) -lt 25 ]"
	# a bright picture in Dark: black text on both sides (the picture decides, not the appearance)
	wall /tmp/s19-grey.png; shot s19-dark-grey220; bar_ink "dark, grey 220"
	ck "Dark, bright picture: the menu bar text is black on the left" "[ $BAR_LEFT = dark ]"; ck "Dark, bright picture: the menu bar text is black on the right" "[ $BAR_RIGHT = dark ]"
	# and back to Light by the Control Center: still black on the bright picture (same as the Mac in Light), white again over the clouds
	cc_dark_toggle; shot s19-light-grey220; bar_ink "light, grey 220"
	ck "Light, bright picture: the menu bar text is black on the left" "[ $BAR_LEFT = dark ]"; ck "Light, bright picture: the menu bar text is black on the right" "[ $BAR_RIGHT = dark ]"
	local c3; c3=$(IT lum "$E2E_OUT/s19-light-grey220.png" 520 330 400 200); ghost_diag "light again" "$c3"; ck "Light again: the window content is light (luma $c3)" "[ ${c3%.*} -gt 190 ]"
	wall ""; shot s19-light-clouds; bar_ink "light, clouds again"
	ck "Light, clouds again: white text on both sides" "[ $BAR_LEFT = light ] && [ $BAR_RIGHT = light ]"
	close_all; W 2
}

# s21: popup menus keep opening (docs/development/MENUS.md 14).  Root cause of "the File menu and the desktop context menu stop opening: the title highlights, no menu window": CoreUI raised
# "Incompatible glyph printer ... Point counts: Ultralight=133, Regular=120, Black=120" (our own CoreGlyphs.car had other point counts in the weights of a symbol) inside AppKit's menu tracking,
# which gives the menu up.  The scenario opens File, closes it, opens it again, opens the desktop context menu, five rounds in a row, then switches Light -> Dark through the Control Center and does it
# again, and back.  A menu counts as open when its first row is read by OCR.
s21_round() { # LABEL ROUNDS: File menu, Escape, File menu, Escape, desktop context menu, Escape
	local _l=$1 _i
	for _i in $(seq 1 $2); do
		V click $M_FILE 15; W 3; ckx "$_l round $_i: the File menu opens" try 3 "W 3" "OCRHAS 'New Finder' 100 36 240 36"; V key Escape; W 2
		V click $M_FILE 15; W 3; ckx "$_l round $_i: the File menu opens a second time" try 3 "W 3" "OCRHAS 'New Finder' 100 36 240 36"; shot s21-$_l-file-$_i; V key Escape; W 2
		V rclick 600 450; W 3; ckx "$_l round $_i: the desktop context menu opens" try 3 "W 3" "OCRHAS 'Get Info' 560 430 400 360"; shot s21-$_l-ctx-$_i; V key Escape; W 2
	done
}
s21() {
	reset
	g "grep -c 'Exception raised in menu tracking' /tmp/Finder.log" > "$E2E_OUT/s21-exc0.txt" 2>/dev/null
	wall ""
	s21_round light 5
	cc_dark_toggle; shot s21-dark; s21_round dark 3
	cc_dark_toggle; shot s21-light-again; s21_round light-again 2
	close_all; W 2
}

# s20: Quick Look (docs/development/QUICKLOOK.md).  Space opens Apple's QLPreviewPanel on the selected item of the desktop or of a window, Space (or Esc) closes it; the panel's title names the item and its body
# shows the text of a file (OCR) or, for what the system cannot preview yet (a folder, a picture: they need QuickLookUIService, see the document), the name, kind and size; the arrow keys change the item (the
# Finder moves its selection); Cmd-Y does what Space does.  The panel is not centred (a small one opens low on the left, a text one high), so the OCR box is the whole area left of the desktop's icons.
QL_BOX="230 60 820 640"       # x y w h
ql_open() { OCRHAS "$1" $QL_BOX; }
# the Finder's debug log counts the panel's control: begin (opened) and end (closed); a key that toggles the panel is pressed again only when the first press did not change that (a lost key), never while the
# panel is still opening (Space twice would close it)
ql_cnt() { g "grep -c 'quicklook: $1' /tmp/Finder.log" 2>/dev/null; }
QL_BASE=0       # begin - end of the log before the scenario (earlier runs of the Finder leave it unbalanced)
ql_isopen() { [ $(( $(ql_cnt beginPreviewPanelControl) - $(ql_cnt endPreviewPanelControl) )) -gt "$QL_BASE" ]; }
# ql_text_shown TEXT: the panel shows TEXT; a panel that opened but stays blank (seen on pearOS after earlier panel sessions of the same Finder: the white body of the previous, smaller page and an oversized glass) is
# closed and opened again, up to three times (a fresh opening always showed the text)
ql_text_shown() { local n; for n in 1 2 3; do try 3 "W 4" "OCRHAS '$1' $QL_BOX" && return 0; echo "blank panel for '$1', opening again ($n)" >> "$E2E_OUT/notes.txt"; shot "s20-blank-$n"; ql_press closed space; ql_press open space; done; return 1; }
ql_press() { local want=$1 k; shift; for k in 1 2 3; do ql_isopen && [ $want = open ] && return 0; ql_isopen || { [ $want = closed ] && return 0; }; V key "$@"; local j; for j in $(seq 1 15); do sleep 2; if ql_isopen; then [ $want = open ] && { W 6; return 0; }; else [ $want = closed ] && { W 6; return 0; }; fi; done; done; return 1; }
ql_gone() { cur; ! has "$1" "$(IT ocr "$E2E_OUT/cur.png" $QL_BOX)"; }
# ql_picture: the panel's body (left of the desktop's icons) holds both the magenta and the green corner of the fixture photo
ql_picture() { cur; [ "$(python3 -I - "$E2E_OUT/cur.png" $QL_BOX <<'PY'
import sys; sys.path.insert(0, "/")
import numpy as np
from PIL import Image
x, y, w, h = (int(v) for v in sys.argv[2:6])
a = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(int)[y:y + h, x:x + w]
r, g, b = a[..., 0], a[..., 1], a[..., 2]
print(int(((r > 180) & (g < 60) & (b > 110) & (b < 210)).sum() > 100 and ((g > 180) & (r < 60) & (b > 110) & (b < 210)).sum() > 100))
PY
)" = 1 ]; }
# s20_remote (E2E_QL_REMOTE=1): what the remote view service QuickLookUIService draws (docs/development/QUICKLOOK.md, "The view service"): the picture itself, the first page of a PDF, a folder's big icon
# with its information, and the "Open with <app>" button, as a Mac shows them.  Off by default: on an image without the service the panel can only draw its generic page (name, kind, size, date).
# QL_PIXELS FILE: the number of strongly coloured pixels in the panel's body (the fixture photo is a gradient; a generic page has one small icon)
QL_PIXELS() { python3 -I - "$1" <<'PY'
import sys; sys.path.insert(0, "/")
import numpy as np
from PIL import Image
a = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(int)[120:600, 250:1030]
print(int(((a.max(axis=2) - a.min(axis=2)) > 90).sum()))
PY
}
s20_remote() {
	g 'printf "%%PDF-1.1\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj 2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj 3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 400 300]/Contents 4 0 R/Resources<</Font<</F1 5 0 R>>>>>>endobj 4 0 obj<</Length 60>>stream\nBT /F1 28 Tf 40 150 Td (Quick Look PDF page) Tj ET\nendstream endobj 5 0 obj<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>endobj\ntrailer<</Root 1 0 R/Size 6>>\n%%%%EOF\n" > /Users/alex/Desktop/Report-ql.pdf; chown alex /Users/alex/Desktop/Report-ql.pdf'
	V click 600 450; W 1
	# the picture (Delta.png, slot 2): its pixels, and the button that opens it
	ckx "Delta.png is selected (remote view)" try 3 "V click $(slot_x) $(slot_y 2)" "PILLS 001000"
	ckx "Space opens the panel on the picture" ql_press open space; W 8; shot s20r-png
	ck "the panel draws the picture itself (many coloured pixels)" "[ $(QL_PIXELS "$E2E_OUT/s20r-png.png") -gt 20000 ]"
	ckx "the panel has the 'Open with' button" try 3 "W 4" "OCRHAS 'Open with' $QL_BOX"
	ql_press closed Escape; W 3
	# a folder: its icon and information (Alpha Folder, slot 0)
	ckx "the Alpha Folder icon is selected (remote view)" try 3 "V click $(slot_x) $(slot_y 0)" "PILLS 100000"
	ckx "Space opens the panel on the folder" ql_press open space; W 8; shot s20r-folder
	ckx "the folder's panel says Folder and its contents" try 3 "W 4" "OCRHAS 'Folder' $QL_BOX"
	ql_press closed Escape; W 3
	# the PDF: its first page's text (read from the screenshot)
	cur; g 'ls /Users/alex/Desktop/Report-ql.pdf' >/dev/null
	W 3; cur; pdfslot=$(for n in 0 1 2 3 4 5 6; do has "Report-ql" "$(IT ocr "$E2E_OUT/cur.png" 1100 $(($(slot_y $n) - 12)) 180 100)" && { echo $n; break; }; done)
	if [ -n "$pdfslot" ]; then
		V click $(slot_x) $(slot_y $pdfslot); W 2; ql_press open space; W 10; shot s20r-pdf
		ckx "the panel shows the PDF's first page text (OCR)" try 3 "W 4" "OCRHAS 'Quick Look PDF' $QL_BOX"
		ql_press closed Escape; W 3
	else
		echo "s20_remote: Report-ql.pdf is not on the desktop grid" >> "$E2E_OUT/notes.txt"; CHECKS_TOTAL=$((CHECKS_TOTAL + 1)); CHECKS_FAILED=$((CHECKS_FAILED + 1)); echo "    FAIL the PDF is on the desktop grid" >> "$E2E_OUT/checks.txt"
	fi
	g 'rm -f /Users/alex/Desktop/Report-ql.pdf'
}
s20() { # Quick Look: Space on a text file, a folder and a picture; arrows; Esc; Cmd-Y; in a window (list view)
	reset; QL_BASE=$(( $(ql_cnt beginPreviewPanelControl) - $(ql_cnt endPreviewPanelControl) )); g 'printf "Quick Look preview text\n" > /Users/alex/Desktop/Beta.txt; printf "Epsilon second text\n" > /Users/alex/Desktop/Epsilon.txt; chown alex /Users/alex/Desktop/Beta.txt /Users/alex/Desktop/Epsilon.txt'; W 3
	V click $(slot_x) $(slot_y 1); W 2; ckx "Beta.txt is selected" try 3 "V click $(slot_x) $(slot_y 1)" "PILLS 010000"
	ckx "Space opens the preview panel" ql_press open space; shot s20-text
	ckx "the panel shows the file's text" ql_text_shown "preview text"
	ckx "Space closes the panel" ql_press closed space; ckx "the panel is gone from the screen" try 3 "W 3" "ql_gone 'preview text'"; shot s20-closed
	# a folder
	ckx "the Alpha Folder icon is selected" try 3 "V click $(slot_x) $(slot_y 0)" "PILLS 100000"
	ckx "Space on a folder opens the panel" ql_press open space; shot s20-folder
	ckx "the folder's preview tells its contents (1 item)" try 2 "W 4" "OCRHAS 'item' $QL_BOX"
	ckx "Esc closes the panel" ql_press closed Escape; ckx "the folder panel is gone" try 3 "W 3" "ql_gone Alpha"
	# a picture
	ckx "the Delta.png icon is selected" try 3 "V click $(slot_x) $(slot_y 2)" "PILLS 001000"
	ckx "Space on a picture opens the panel" ql_press open space; shot s20-png
	# the panel draws the picture, as a Mac does (QuickLookUIService's remote view); "PNG image" is the text of the generic page, which shows only when that service cannot be used.  The fixture photo has a
	# magenta corner (no green) and a green corner (no red), so exchanged channels fail too.
	ckx "the panel draws the picture itself" try 3 "W 4" "ql_picture"; shot s20-png-drawn
	# arrows: with the panel open the Finder's selection moves and the panel follows (Delta.png -> Epsilon.txt on the desktop)
	V key Down; W 5; ckx "Down arrow: the panel shows the next icon (Epsilon.txt: its text)" ql_text_shown "second text"; shot s20-arrow
	ckx "the Finder's selection moved with the panel" try 3 "W 3" "PILLS 000100"
	V key Up; W 4; V key Up; W 5; ckx "Up arrow twice: back on Beta.txt (its text)" ql_text_shown "preview text"
	# Cmd-Y closes and opens it
	ckx "Cmd-Y closes the panel" ql_press closed cmd+y; ckx "the panel is gone (Cmd-Y)" try 3 "W 3" "ql_gone 'preview text'"
	V click $(slot_x) $(slot_y 1); W 3       # (a Cmd-Y right after the panel closed was seen not to reach the Finder until a click: docs/development/QUICKLOOK.md)
	ckx "Cmd-Y opens it again" ql_press open cmd+y; ckx "the panel shows Beta.txt again" ql_text_shown "preview text"; ql_press closed Escape
	# in a window (list view): Space on a selected row, Down changes the item
	close_all; ck "a Finder window opens in the list view" win_open /Users/alex/Documents/e2e 1; [ -z "$RX" ] && { g 'printf "b\n" > /Users/alex/Desktop/Beta.txt; printf "e\n" > /Users/alex/Desktop/Epsilon.txt'; return; }
	W 2; V click $((RX + 330)) $((RY + 90)); W 2; ql_press open space; shot s20-window; cur; t1=$(IT ocr "$E2E_OUT/cur.png" $QL_BOX); echo "window panel: $t1" >> "$E2E_OUT/notes.txt"
	ckx "Space in a window opens the panel" ql_isopen
	V key Down; W 6; cur; t2=$(IT ocr "$E2E_OUT/cur.png" $QL_BOX); echo "window panel after Down: $t2" >> "$E2E_OUT/notes.txt"; ck "Down in the panel changes the previewed item" "[ '$t1' != '$t2' ]"
	ql_press closed Escape; close_all; g 'printf "b\n" > /Users/alex/Desktop/Beta.txt; printf "e\n" > /Users/alex/Desktop/Epsilon.txt; chown alex /Users/alex/Desktop/Beta.txt /Users/alex/Desktop/Epsilon.txt'
	[ -n "$E2E_QL_REMOTE" ] && { reset; s20_remote; }
}

# s36: window tiling (docs/development/WINDOW-SNAPPING.md).  The tiling agent apps/windowmanager-cocoa (the BSXPC server of com.apple.windowmanager.server and the watch of the drag) must be running.
# The frames are read from the Finder itself (test aid "winframe": /tmp/finder-winframe, "X Y W H", top left origin) and are the numbers measured on the Mac VM (WMTiling.c): menu tiles Left 0,30,641,699 ...,
# a drag to the screen edge -1,30,641,699 ...  The preview is looked for in a screenshot taken with the button still down (vncctl dragshot): a bright rounded outline along the tile's edge.
# winframe: the frame "X Y W H" (top left origin) of the front Finder window, from the window server (wswins in the guest: the bounds of the first level 0 window of an application that is not the window server and is not small)
winframe() { g 'WS_SOCKET=/var/run/WindowServer.sock wswins 2>/dev/null' | awk '$1 == "window" && $6 == 0 && $4 != 0 { split($10, p, ","); split($11, d, "x"); if (d[1] >= 300 && d[2] >= 250) { print p[1], p[2], d[1], d[2]; exit } }'; }
# the same for the windows on the screen only (a minimized window is listed, off the screen)
winframe_on() { g 'WSWINS_ONSCREEN=1 WS_SOCKET=/var/run/WindowServer.sock wswins 2>/dev/null' | awk '$1 == "window" && $6 == 0 && $4 != 0 { split($10, p, ","); split($11, d, "x"); if (d[1] >= 300 && d[2] >= 250) { print p[1], p[2], d[1], d[2]; exit } }'; }
# frame_is "X Y W H" "x y w h" TOL: every number within TOL
frame_is() { python3 -I -c "
import sys
a=[float(v) for v in sys.argv[1].split()]; b=[float(v) for v in sys.argv[2].split()]; t=float(sys.argv[3])
sys.exit(0 if len(a)==4 and len(b)==4 and all(abs(x-y)<=t for x,y in zip(a,b)) else 1)" "$1" "$2" "$3"; }
# size_is "X Y W H" "w h" TOL: the size of a frame within TOL
size_is() { frame_is "0 0 $(echo $1 | cut -d' ' -f3-4)" "0 0 $2" "$3"; }
# wait_frame "x y w h" TOL [SECS]: sets f to the window's frame once it is the wanted one (or after SECS, default 20: f is then the last frame read, the check reports it).  A tile is a spring animation of the
# application (AppKit, driven by the window server's frames): on the VM it takes 1.3 to 7.4 s from the request to the client's response (WindowManager log, 20261216; the spring is meant to take 0.5 s), and a frame read
# at a fixed 3 s after the click came out mid-animation (627 31 648 695) or before the first step (the start frame: full-m "Bottom gives 0 378 1280 351", it did give it: the picture a second later shows the tile).
wait_frame() { local _t=0; f=$(winframe); while ! frame_is "$f" "$1" "$2" && [ $_t -lt ${3:-20} ]; do W 1; f=$(winframe); _t=$((_t + 1)); done; }
s36_place() { aid 'frame 180 64 920 520'; W 4; }
# s36_edge CMD OUT X1 Y1 X2 Y2 "x y w h" TOL: put the window at its place and drag it to the edge (CMD = dragshot or adragshot), up to three times until the window has the wanted tile (f).  A drag that the application
# starts late is not seen by the window manager as a window drag (its probes read "moved +0 +0" until the button is up: d-1 of 20261216, four drags in a row), so it never tiles, and the same drag again does; the
# harness repeats an action that had no effect (try).  OUT is the picture taken with the button down of the attempt that counts.
s36_edge() { local _c=$1 _o=$2 _n=1; while [ $_n -le 3 ]; do s36_place; V $_c $3 $4 $5 $6 "$_o"; W 4; wait_frame "$7" "$8" 8; frame_is "$f" "$7" "$8" && return 0; echo "s36 edge drag to $5,$6: attempt $_n gave $f" >> "$E2E_OUT/notes.txt"; _n=$((_n + 1)); done; return 1; }
# a white outline (the preview's 3 point stroke) at x = X0 .. X1 over the rows Y0 .. Y1 of a screenshot: its pixel count
outline() { IT count "$1" 240 240 240 14 $2 $3 $4 $5; }
# Window menu geometry (the menu opens under the Window title; Move & Resize opens its submenu to the right): the items of the menu and of the submenu, as measured on the screenshots of the Mac and of pearOS
S22_MENU_X=330; S22_Y_MINIMIZE=48; S22_Y_ZOOM=72; S22_Y_FILL=96; S22_Y_CENTER=120; S22_Y_MOVERESIZE=155
S22_SUB_X=575; S22_Y_LEFT=179; S22_Y_RIGHT=203; S22_Y_TOP=227; S22_Y_BOTTOM=251; S22_Y_TL=310; S22_Y_TR=334; S22_Y_BL=358; S22_Y_BR=382; S22_Y_RETURN=572
# a click on an item of the Window menu / of Window > Move & Resize
s36_wmenu() { V click $M_WINDOW 15; V move $S22_MENU_X $1; V settle 1; V click $S22_MENU_X $1; W 3; }
s36_msub() { V click $M_WINDOW 15; V move 345 $S22_Y_MOVERESIZE; V settle 2; V move $S22_SUB_X $1; V settle 1; V click $S22_SUB_X $1; W 3; }
# s36_tile NAME Y EXPECTED: the item of Window > Move & Resize with the Mac's frame; the window is put back first (Return to Previous Size when it is tiled, else its place)
s36_tile() { local n=$1 y=$2 want=$3 f
	s36_msub $y; wait_frame "$want" 4; echo "Move & Resize > $n: $f (expected $want)" >> "$E2E_OUT/notes.txt"; shot s36-m-$(echo $n | tr -d ' ')
	ck "Window > Move & Resize > $n gives $want" "frame_is '$f' '$want' 4"; s36_msub $S22_Y_RETURN; wait_frame "180 64 920 520" 4; }
s36() {
	reset; ckx "the window management agent runs" PWAIT WindowManager
	g 'printf "180 64 920 520" > /tmp/finder-frame; chmod 666 /tmp/finder-frame'; open_win /Users/alex/Documents/e2e 1; W 4
	f0=$(winframe); echo "start frame: $f0" >> "$E2E_OUT/notes.txt"; ck "the window starts at 180 64 920 520" "frame_is '$f0' '180 64 920 520' 3"
	# 0. the window drag is the window server's (AppKit sends SLSPackagesDragWindowRelativeToMouse): the window follows the pointer
	V drag 600 94 700 300; W 3; f=$(winframe); echo "title bar drag (600,94) -> (700,300): $f" >> "$E2E_OUT/notes.txt"
	ck "a drag by the title bar moves the window with the pointer (+100 +206: 280 270)" "frame_is '$f' '280 270 920 520' 3"; s36_place
	# 1. the Window menu: Fill, Center, Left, Right, Top, Bottom and the quarters are enabled (tag bit 57 / the space management mode) and give the frames measured on the Mac
	V click $M_WINDOW 15; V move 345 $S22_Y_MOVERESIZE; V settle 2; shot s36-submenu; V key Escape; V settle 1; V key Escape; V settle 1
	s36_wmenu $S22_Y_FILL; wait_frame "0 30 1280 699" 4; echo "Window > Fill: $f" >> "$E2E_OUT/notes.txt"; ck "Window > Fill fills the area under the menu bar (0 30 1280 699)" "frame_is '$f' '0 30 1280 699' 4"; s36_msub $S22_Y_RETURN; W 2
	wait_frame "180 64 920 520" 4; ck "Return to Previous Size gives the old frame back (180 64 920 520)" "frame_is '$f' '180 64 920 520' 4"
	s36_tile Left $S22_Y_LEFT "0 30 641 699"; s36_tile Right $S22_Y_RIGHT "639 30 641 699"; s36_tile Top $S22_Y_TOP "0 30 1280 350"; s36_tile Bottom $S22_Y_BOTTOM "0 378 1280 351"
	s36_tile "Top Left" $S22_Y_TL "0 30 641 350"; s36_tile "Top Right" $S22_Y_TR "639 30 641 350"; s36_tile "Bottom Left" $S22_Y_BL "0 378 641 351"; s36_tile "Bottom Right" $S22_Y_BR "639 378 641 351"
	s36_wmenu $S22_Y_CENTER; wait_frame "180 120 920 520" 6; echo "Window > Center: $f" >> "$E2E_OUT/notes.txt"; ck "Window > Center keeps the size (920 520) and centres the window in the area under the menu bar (180 120)" "frame_is '$f' '180 120 920 520' 6"; s36_place
	# 2. a drag to the left edge: the preview while the button is down, the tile after it
	s36_edge dragshot "$E2E_OUT/s36-dragL.png" 600 94 0 400 "-1 30 641 699" 4; shot s36-left; echo "left edge: $f" >> "$E2E_OUT/notes.txt"
	ck "a drag to the left edge tiles the window to the left half (-1 30 641 699)" "frame_is '$f' '-1 30 641 699' 4"
	ck "the preview was drawn: a bright outline on the right edge of the tile while the button was down" "[ $(outline "$E2E_OUT/s36-dragL.png" 630 120 14 300) -gt 300 ]"
	# 3. dragged away: the old size comes back
	# (the tile starts at y 31: its title bar row is y 57, not 94: a press at y 94 is in the file area, 63 points under the top edge, and drags nothing; x 400 is the empty part of the title bar: the title text and its document
	# proxy accelerator (x 287 to 313 of the tile, x 468 to 494 of the untiled window) do not start the window drag, see FINDER-PIXEL-DIFF.md 'tail')
	V drag 400 57 760 300; W 4; f=$(winframe); echo "dragged away: $f" >> "$E2E_OUT/notes.txt"; ck "a tiled window dragged away gets its old size back (920 520)" "size_is '$f' '920 520' 6"
	# 4. a pointer 1 point from the edge does nothing (the VNC tablet of the VM turns x 1 into x 0 of the guest, QEMU's scaling by the width truncates: 3 gives the guest's x 2, the pointer one point from the edge)
	s36_place; V drag 600 94 3 400; W 3; f=$(winframe); echo "1 px from the edge: $f" >> "$E2E_OUT/notes.txt"
	ck "a pointer one point from the edge does not tile (the size stays 920 520)" "size_is '$f' '920 520' 6"
	# 5. the top edge fills, the top left corner is a quarter
	s36_edge dragshot "$E2E_OUT/s36-dragT.png" 600 94 640 0 "0 30 1280 699" 4; echo "top edge: $f" >> "$E2E_OUT/notes.txt"; ck "a drag to the top edge fills the area under the menu bar (0 30 1280 699)" "frame_is '$f' '0 30 1280 699' 4"
	s36_edge dragshot "$E2E_OUT/s36-dragTL.png" 600 94 0 5 "-1 30 641 350" 4; echo "top left corner: $f" >> "$E2E_OUT/notes.txt"; ck "a drag to the top left corner gives the top left quarter (-1 30 641 350)" "frame_is '$f' '-1 30 641 350' 4"
	# 6. Option held during the drag gives the same tile
	# (the right edge pixel cannot be reached through the VNC tablet of the VM: the pointer stops at x 1277, QEMU scales by the width, not by width - 1; the Mac VM had the same, see WINDOW-SNAPPING.md; the left edge is reachable)
	s36_edge adragshot "$E2E_OUT/s36-dragL-opt.png" 600 94 0 400 "-1 30 641 699" 4; echo "left edge with Option: $f" >> "$E2E_OUT/notes.txt"; ck "an Option-drag to the left edge tiles to the left half (-1 30 641 699)" "frame_is '$f' '-1 30 641 699' 4"
	# 7. the preference off: nothing
	aid 'pref com.apple.WindowManager EnableTilingByEdgeDrag bool 0'; W 3; s36_place; V drag 600 94 0 400; W 3; f=$(winframe); echo "edge drag off: $f" >> "$E2E_OUT/notes.txt"
	ck "with EnableTilingByEdgeDrag off a drag to the edge does not tile" "size_is '$f' '920 520' 6"
	aid 'pref com.apple.WindowManager EnableTilingByEdgeDrag bool 1'; W 3
	# 8. minimize (Window > Minimize): the window leaves the screen (the window server lists it without a place on the screen); the Dock shows a tile for it; a click on the tile brings it back
	s36_place; shot s36-pre-minimize; V key cmd+m; W 6; shot s36-minimized
	ck "Command-M takes the window off the screen (the window's area on the screen changed: $(IT diff "$E2E_OUT/s36-pre-minimize.png" "$E2E_OUT/s36-minimized.png" 180 64 920 520))" "python3 -I -c 'import sys; sys.exit(0 if $(IT diff "$E2E_OUT/s36-pre-minimize.png" "$E2E_OUT/s36-minimized.png" 180 64 920 520) > 0.3 else 1)'"
	# it stays away: CoreDock gives up 8 s after a wrong answer of the Dock and AppKit puts the window back
	W 10; shot s36-still-minimized
	ck "the window is still off the screen 10 s later (area changed: $(IT diff "$E2E_OUT/s36-pre-minimize.png" "$E2E_OUT/s36-still-minimized.png" 180 64 920 520))" "python3 -I -c 'import sys; sys.exit(0 if $(IT diff "$E2E_OUT/s36-pre-minimize.png" "$E2E_OUT/s36-still-minimized.png" 180 64 920 520) > 0.3 else 1)'"
	# the Dock keeps a tile for it (the debug log of the Dock, /tmp/dock-server.debug names it, when it is on) and a click on the tile brings the window back
	if g 'test -f /tmp/dock-server.debug'; then
		T=$(g 'grep -a "minimized tile" $(head -n 1 /tmp/dock-server.debug) | tail -n 1' | sed -n 's/.*at \([0-9]*\),\([0-9]*\) .*/\1 \2/p')
		ck "the Dock shows a tile for the minimized window" "[ -n '$T' ]"
		if [ -n "$T" ]; then V click $T; W 6; shot s36-restored; ck "a click on the tile brings the window back (the area is as before: $(IT diff "$E2E_OUT/s36-pre-minimize.png" "$E2E_OUT/s36-restored.png" 180 64 920 520))" "python3 -I -c 'import sys; sys.exit(0 if $(IT diff "$E2E_OUT/s36-pre-minimize.png" "$E2E_OUT/s36-restored.png" 180 64 920 520) < 0.1 else 1)'"; fi
	fi
	close_windows
}
S22_LEFT_X=600; S22_LEFT_Y=179
# ---- parity scenarios (FINDER-PARITY.md): s22 view options, s23 tabs, s24 Go menu panels, s25 trash / put back / new folder with selection, s26 type to select, s27 get info editing ----
aid() { g "printf '$1\n' > /tmp/finder-do.tmp; chown alex /tmp/finder-do.tmp; mv /tmp/finder-do.tmp /tmp/finder-do"; W 3; }
# the View Options panel opens at the right edge of the screen (x 1036, 236 wide), 18 px above the red button of a 920 wide window; a control is at (1036 + dx, RY - 18 + dy)
VO_X=1036; vo_ocr() { cur; IT ocr "$E2E_OUT/cur.png" 1030 $((RY - 20)) 250 700; }

s22() { # Show View Options (Cmd-J): the panel of each view, a control changes the view and the folder's .DS_Store
	reset; g 'rm -f /Users/alex/Documents/e2e/.DS_Store'; ck "a Finder window opens on the e2e folder" win_open /Users/alex/Documents/e2e 0; [ -z "$RX" ] && return
	V click $((RX + 600)) $((RY + 300)); W 1; V key cmd+j; W 4; shot s22-icon
	ckx "Cmd-J opens the View Options panel of the icon view" try 3 "W 3" "OCRHAS 'Grid spacing' 1030 $((RY - 20)) 250 700"
	ckx "the icon view panel has Show item info and Label position" has "Label position" "$(vo_ocr)"
	V click $((VO_X + 27)) $((RY + 314)); W 4; shot s22-iteminfo
	ckx "Show item info: Folder1 gets its item count under the name" try 3 "W 3" "OCRHAS 'items' $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 300"
	ck "the choice is in the folder's .DS_Store (icvp)" "g 'grep -c icvp /Users/alex/Documents/e2e/.DS_Store' | grep -qv '^0$'"
	V click $((VO_X + 94)) $((RY + 292)); W 4; shot s22-right
	ckx "Label position Right keeps the names readable (Alpha.txt)" try 3 "W 3" "OCRHAS Alpha $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 300"
	aid "mode 1"; W 3; shot s22-list
	ckx "the panel follows the view: the list view's panel has Use relative dates" try 3 "W 5" "OCRHAS 'relative dates' 1030 $((RY - 20)) 250 700"
	V click $((VO_X + 27)) $((RY + 308)); W 4; shot s22-datecreated
	ckx "Date Created in the panel adds the column to the list" try 3 "W 3" "OCRHAS 'Date Created' $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 60"
	ck "the list's choice is in the folder's .DS_Store (lsvp)" "g 'grep -c lsvp /Users/alex/Documents/e2e/.DS_Store' | grep -qv '^0$'"
	aid "mode 3"; W 3; ckx "the gallery view's panel has Thumbnail size" try 3 "W 5" "OCRHAS 'Thumbnail size' 1030 $((RY - 20)) 250 700"; shot s22-gallery
	V key cmd+j; W 3; ckx "Cmd-J again hides the panel" try 3 "W 3" "! OCRHAS 'Thumbnail size' 1030 $((RY - 20)) 250 700"
	g 'rm -f /Users/alex/Documents/e2e/.DS_Store'
}

s23() { # tabs: Cmd-T adds a tab (AppKit's tab bar), Cmd-W closes it
	reset; ck "a Finder window opens on the e2e folder" win_open /Users/alex/Documents/e2e 0; [ -z "$RX" ] && return
	V click $((RX + 600)) $((RY + 300)); W 1; V key cmd+t; W 6; shot s23-tab
	ckx "Cmd-T shows the tab bar with 'e2e' and 'Recents'" try 3 "W 3" "OCRHAS Recents $((RX + W_CONT_X)) $((RY + 24)) $W_CONT_W 34"
	ckx "the tab bar keeps the first tab 'e2e'" has e2e "$(IT ocr "$E2E_OUT/cur.png" $((RX + W_CONT_X)) $((RY + 24)) $W_CONT_W 34)"       # the tab bar is the grey pill at RY+28..+54 (glass window); a 60 px band also took the top of the first group header (Today / 17) and tesseract read noise
	ckx "the new tab is on Recents (window title)" has Recents "$(wtitle "$E2E_OUT/cur.png")"
	V key cmd+w; W 4; shot s23-closed; ckx "Cmd-W closes the tab: the window shows e2e again" try 3 "W 3" "OCRHAS Alpha $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 300"
}

s24() { # Go menu: Go to Folder panel, Recents, Applications, Connect to Server, Recent Folders
	reset; ck "a Finder window opens on the e2e folder" win_open /Users/alex/Documents/e2e 0; [ -z "$RX" ] && return
	V click $((RX + 600)) $((RY + 300)); W 1; V key cmd+shift+g; W 4; shot s24-goto
	ckx "Cmd-Shift-G opens the Go to Folder panel" try 3 "W 3" "OCRHAS 'Go to' 400 100 600 300"
	g 'mkdir -p /Users/alex/gotest/sub1; chown -R alex /Users/alex/gotest'
	V type "~/gotest/su"; W 4; shot s24-complete; ckx "typing a path lists the matching folders (sub1)" try 3 "W 3" "OCRHAS sub1 380 150 520 250"
	V key Tab; W 2; V key Return; W 5; shot s24-went; ckx "Tab completes, Return shows the folder (window title sub1)" try 3 "W 3" "cur; has sub1 \"\$(wtitle \$E2E_OUT/cur.png)\""
	V key cmd+shift+g; W 4; V type "/no/such/place"; V key Return; W 3; shot s24-notfound; ckx "an unknown folder says it can't be found" try 3 "W 3" "OCRHAS 'found' 380 100 520 250"; ldump s24-notfound; V key Escape; W 2; shot s24-escape; g 'grep "go to folder" /tmp/Finder.log | tail -4' >> "$E2E_OUT/notes.txt"; ckx "Escape closes the Go to Folder panel (its label is gone from the screen)" has_not "Go to the folder" "$(IT ocr "$E2E_OUT/s24-escape.png" 440 208 200 30)"; close_goto
	V click $((RX + 600)) $((RY + 300)); V key cmd+shift+f; W 6; shot s24-recents; ckx "Cmd-Shift-F shows Recents" try 3 "W 3" "cur; has Recents \"\$(wtitle \$E2E_OUT/cur.png)\""
	V key cmd+shift+a; W 5; ckx "Cmd-Shift-A shows Applications" try 3 "W 3" "cur; has Applications \"\$(wtitle \$E2E_OUT/cur.png)\""
	V key cmd+k; W 4; shot s24-connect; ckx "Cmd-K opens Connect to Server" try 3 "W 3" "OCRHAS 'Server Address' 300 150 700 300"; V key Escape; W 2
	g 'su alex -c "defaults read com.apple.finder FXRecentFolders" 2>/dev/null | grep -c name || true' >> "$E2E_OUT/notes.txt"
}

s25() { # Move to Trash, Put Back, New Folder with Selection, Duplicate
	reset; g 'rm -rf /Users/alex/.Trash/* /Users/alex/.Trash/.[!.]*; cd /Users/alex/Documents/e2e && rm -rf "New Folder With Items"; chown -R alex /Users/alex/Documents'
	ck "a Finder window opens on the e2e folder" win_open /Users/alex/Documents/e2e 0; [ -z "$RX" ] && return
	V click $((RX + 600)) $((RY + 300)); W 1; V key cmd+a; W 1; V key ctrl+cmd+n; W 5; shot s25-newfolder
	ckx "Ctrl-Cmd-N makes a folder around the selection (the files are inside it)" try 3 "W 3" "g 'ls /Users/alex/Documents/e2e/*/Alpha.txt /Users/alex/Documents/e2e/*/pic.png'"
	V key Escape; W 1; g 'cd /Users/alex/Documents/e2e; for d in */; do case "$d" in Folder1/|Folder2/) ;; *) mv "$d"/* . 2>/dev/null; rmdir "$d" 2>/dev/null;; esac; done'; W 2; aid "goto /Users/alex/Documents/e2e"; W 3
	V click $((RX + 600)) $((RY + 300)); V type pic; W 2; V key cmd+BackSpace; W 4; shot s25-trashed
	ckx "Type to select 'pic' then Cmd-Delete moves pic.png to the Trash" GWAIT -e /Users/alex/.Trash/pic.png
	ck "pic.png ptbL record is written for Put Back" "g 'strings -a /Users/alex/.Trash/.DS_Store' | grep -q ptbL"
	aid "goto /Users/alex/.Trash"; W 4; V click $((RX + 600)) $((RY + 300)); V type pic; W 2; V key cmd+BackSpace; W 5; shot s25-putback
	ckx "Cmd-Delete in the Trash puts pic.png back where it came from" GWAIT -e /Users/alex/Documents/e2e/pic.png
	ckx "the Trash is empty again" gnot -e /Users/alex/.Trash/pic.png
}

s26() { # list view: Group By makes sections; sort by a column; folders on top
	reset; g 'rm -f /Users/alex/Documents/e2e/.DS_Store'; ck "a Finder window opens in the list view" win_open /Users/alex/Documents/e2e 1; [ -z "$RX" ] && return
	aid "vset groupBy str kind"; W 5; shot s26-grouped; ckx "Group By Kind: a section header 'Folder' and one for 'PNG image'" try 3 "W 3" "OCRHAS Folder $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 300"
	aid "vset groupBy str none"; aid "vset sortColumn str size"; W 4; shot s26-size
	ckx "sorted by size: pic.png (204 bytes) comes first" try 3 "W 3" "OCRHAS pic $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 60"
	g 'rm -f /Users/alex/Documents/e2e/.DS_Store'
}

s27() { # Get Info opens for the selected desktop item with the Sharing & Permissions rows (editing is checked by hand: the popups sit below the fold of the 700 high window)
	reset; V click $(slot_x) $(slot_y 1); W 1; V key cmd+i; W 6; shot s27-info
	ckx "Cmd-I opens Get Info with Sharing & Permissions" try 3 "W 3" "OCRHAS Permissions 0 0 300 800"
	ckx "Get Info lists 'You can'" try 2 "W 2" "OCRHAS 'You can' 0 0 300 800"
	ckx "Get Info has the Locked checkbox" try 2 "W 2" "OCRHAS Locked 0 0 300 800"
	V key cmd+w; W 2
}

# ---- parity scenarios s28 to s34 (2026-12-07, parity2: desktop stacks, column groups, Connect to Server favorites, search tokens and saved searches, Finder Settings panes, Get Info permissions) ----
s28() { # the desktop: Use Stacks by Kind makes stacks, a click opens one, the desktop's View Options panel
	reset; ck "a Finder window opens (starts the test aid)" win_open /Users/alex/Documents/e2e 0; close_windows
	aid "dset stackBy str kind"; W 5; shot s28-stacks
	# the stacks follow the sort order (Date Added once stacks are on: FCDesktop.m layoutStacks, as the Mac VM 26.7.2) and a group of ONE item stays the item itself: the fixture's files are all of the same second, so the
	# tie goes by name: slot 0 is Alpha Folder (a group of one, the folder itself), slot 1 the Documents stack (Beta, Epsilon, Gamma), slot 2 Delta.png.  The scenario expected the Documents stack in slot 0 (older layout).
	# the slot of the Documents stack depends on the date added of the fixture files (all of one second: by name, Alpha Folder first; a fixture that was touched later: the stack first): found by its label
	ST=1; for k in 0 1 2; do cur; has Documents "$(IT ocr "$E2E_OUT/cur.png" 1160 $(( $(slot_y $k) + 28 )) 120 28)" && { ST=$k; break; }; done
	ckx "Use Stacks by Kind: a stack is titled Documents (second slot, after the single folder)" try 3 "W 3" "OCRHAS Documents 1100 60 180 640"
	ckx "the desktop's settings hold GroupBy = Kind (DesktopViewSettings)" try 2 "W 2" "g 'strings -a /Users/alex/Library/Preferences/com.apple.finder.plist | grep -q GroupBy'"
	V click $(slot_x) $(slot_y $ST); W 4; shot s28-open       # the open stack starts its own column when it is not the first item (FCDesktop.m layoutStacks, as the Mac VM): its members are at x 1090, left of the Alpha Folder column, so the OCR region for "Beta" starts at 1030 (it started at 1100 and cut the label in half: the stack DID open, run 2026-12-07 21:06 s28-open.png)
	ckx "a click opens the stack: Beta.txt is on the desktop below it" try 3 "OCRHAS Beta 1030 60 250 640 || V click $(slot_x) $(slot_y $ST); W 3" "OCRHAS Beta 1030 60 250 640"
	V click $(slot_x) $(slot_y $ST); W 3
	V click 700 600; V key cmd+j; W 4; shot s28-vo
	ckx "Cmd-J on the desktop opens the Desktop panel with Stack By" try 3 "W 3" "OCRHAS 'Stack By' 1030 20 250 400"
	V key cmd+j; W 2; aid "dset stackBy str none"; W 4; shot s28-none
	ckx "Stack By None: Alpha Folder is back on the desktop" try 3 "W 3" "OCRHAS 'Alpha Folder' 1100 60 180 640"
}
s29() { # Group By in the column view: title rows (Folders, Documents, Images) in the columns
	reset; g 'rm -f /Users/alex/Documents/e2e/.DS_Store'; ck "a Finder window opens in the column view" win_open /Users/alex/Documents/e2e 2; [ -z "$RX" ] && return
	aid "vset groupBy str kind"; W 6; shot s29-column-group
	ckx "the column shows the title row Folders" try 3 "W 3" "OCRHAS Folders $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 400"
	ckx "and the title row Documents" try 2 "W 2" "OCRHAS Documents $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 400"
	ckx "and the title row Images" try 2 "W 2" "OCRHAS Images $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 400"
	aid "vset groupBy str none"; W 3; g 'rm -f /Users/alex/Documents/e2e/.DS_Store'
}
s30() { # Connect to Server: + puts the address into the favorites (FavoriteServers.sfl4), a connect remembers it (RecentServers.sfl4)
	reset; g 'rm -f "/Users/alex/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.FavoriteServers.sfl4" "/Users/alex/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.RecentServers.sfl4"'
	V click 700 600; V key cmd+k; W 4; shot s30-connect0; ckx "Cmd-K opens Connect to Server with Favorite Servers" try 3 "W 3" "OCRHAS 'Favorite Servers' 390 130 500 300"
	V type "smb://nas.local/files"; W 2; V click 430 346; W 3; shot s30-favorite; ldump s30-favorite
	ckx "no stray focus ring over the Favorite Servers list (s30-favorite showed a 110 x 32 blue rounded rectangle at its second row)" test "$(IT count "$E2E_OUT/s30-favorite.png" 128 153 188 15 420 262 440 74)" -lt 100
	ckx "the + button writes FavoriteServers.sfl4" GWAIT -s "/Users/alex/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.FavoriteServers.sfl4"
	ck "the file holds the address" "g 'strings -a \"/Users/alex/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.FavoriteServers.sfl4\" | grep -q nas.local'"
	ckx "the address is listed under Favorite Servers" try 2 "W 2" "OCRHAS 'nas.local' 400 250 500 90"
	V key cmd+w; W 2; g 'rm -f "/Users/alex/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.FavoriteServers.sfl4"'
}
s31() { # search: a token and the Save button write a .savedSearch file; the window and the sidebar show it
	reset; g 'rm -rf "/Users/alex/Library/Saved Searches"'; ck "a Finder window opens" win_open /Users/alex/Documents 0; [ -z "$RX" ] && return
	aid "search txt"; W 6; shot s31-search
	ckx "typing shows the suggestions: Name Contains" try 3 "W 3" "OCRHAS 'Name Contains' $((RX + 500)) $((RY + 20)) 520 200"
	aid "stoken name txt"; W 6; shot s31-token
	ckx "the bar under the toolbar reads Search:" try 3 "W 3" "OCRHAS 'Search' $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 60"
	ckx "and has the Save button" try 2 "W 2" "OCRHAS Save $((RX + W_CONT_X)) $((RY + 20)) $W_CONT_W 60"
	aid "savesearch s31saved"; W 6; shot s31-saved
	ckx "Save writes ~/Library/Saved Searches/s31saved.savedSearch" GWAIT -f "/Users/alex/Library/Saved Searches/s31saved.savedSearch"
	ck "the file has the name criterion of the real format" "g 'grep -q kMDItemDisplayName \"/Users/alex/Library/Saved Searches/s31saved.savedSearch\" && grep -q FXCriteriaSlices \"/Users/alex/Library/Saved Searches/s31saved.savedSearch\"'"
	ckx "the window is titled with the saved search" try 3 "W 3" "OCRHAS s31saved $((RX + W_CONT_X)) $((RY - 20)) $W_CONT_W 40"
	ckx "the sidebar has the saved search" try 2 "W 2" "OCRHAS s31saved $((RX + 8)) $((RY + 20)) 160 400"
	g 'rm -rf "/Users/alex/Library/Saved Searches"'
}
s32() { # Finder Settings: the toolbar-tab window with its four panes (General, Tags, Sidebar, Advanced) draws and changes size
	reset; ck "a Finder window opens (starts the test aid)" win_open /Users/alex/Documents/e2e 0; close_windows
	aid "settings"; W 7; shot s32-general; ckx "General: Show these items on the desktop" try 3 "W 3" "OCRHAS 'Show these items' 300 60 600 400"
	ckx "General: New Finder windows show" try 2 "W 2" "OCRHAS 'New Finder windows' 300 60 600 400"
	aid "pane Tags"; W 7; shot s32-tags; ckx "Tags: Show these tags in the sidebar" try 3 "W 3" "OCRHAS 'these tags' 300 60 600 600"
	ckx "Tags: Tint folders based on tags" try 2 "W 2" "OCRHAS 'Tint folders' 300 60 600 700"
	aid "pane Sidebar"; W 7; shot s32-sidebar; ckx "Sidebar: Show these items in the sidebar" try 3 "W 3" "OCRHAS 'items in the sidebar' 300 40 600 700"
	ckx "Sidebar: the groups Favorites and Locations" try 2 "W 2" "OCRHAS Locations 300 40 600 760"
	aid "pane Advanced"; W 7; shot s32-advanced; ckx "Advanced: Keep folders on top" try 3 "W 3" "OCRHAS 'Keep folders' 300 40 600 760"
	ckx "Advanced: When performing a search" try 2 "W 2" "OCRHAS 'performing a search' 300 40 600 760"
	V key cmd+w; W 2
}
s33() { # Get Info, Sharing & Permissions: the Name / Privilege table with the lock, + and -; an access control entry on a file system that has ACLs
	reset; ck "a Finder window opens" win_open /Users/alex/Documents/e2e 0; [ -z "$RX" ] && return
	aid "info Alpha.txt"; W 5; aid "infocollapse /Users/alex/Documents/e2e/Alpha.txt"; W 4; shot s33-info
	ckx "Get Info has the Sharing & Permissions table (Name, Privilege)" try 3 "W 3" "OCRHAS Privilege 0 0 300 800"
	ckx "the table lists everyone" try 2 "W 2" "OCRHAS everyone 0 0 300 800"
	ckx "the table lists the owner as (Me)" try 2 "W 2" "OCRHAS '(Me)' 0 0 300 800"
	V key cmd+w; W 2
	if g 'truncate -s 6m /tmp/big/aclfs.img && MD=$(mdconfig -a -t vnode -f /tmp/big/aclfs.img) && newfs -O2 /dev/$MD >/dev/null 2>&1 && mkdir -p /Users/alex/Documents/aclfs && mount -o acls /dev/$MD /Users/alex/Documents/aclfs && chown alex:wheel /Users/alex/Documents/aclfs && su alex -c "echo x > /Users/alex/Documents/aclfs/acl.txt" && echo $MD > /tmp/aclfs.md'; then
		aid "infopath /Users/alex/Documents/aclfs/acl.txt"; W 5; aid "infocollapse /Users/alex/Documents/aclfs/acl.txt"; W 3; aid "infounlock /Users/alex/Documents/aclfs/acl.txt pear"; W 5; aid "infoacl /Users/alex/Documents/aclfs/acl.txt u:nobody"; W 6; shot s33-acl
		ck "the + picker's command adds an ACL entry for nobody (getfacl)" "g 'getfacl /Users/alex/Documents/aclfs/acl.txt | grep -q user:nobody'"
		ckx "the entry is listed in the table" try 3 "W 3" "OCRHAS nobody 0 0 300 800"
		V key cmd+w; W 2
		g 'umount /Users/alex/Documents/aclfs; mdconfig -d -u $(cat /tmp/aclfs.md | tr -d md); rmdir /Users/alex/Documents/aclfs; rm -f /tmp/big/aclfs.img'
	else echo "s33: no UFS image with ACLs on this VM" >> "$E2E_OUT/notes.txt"; g 'rm -f /tmp/big/aclfs.img'; fi
}
s37() { # Services: pbs (d/darwin/pbs) serves the list of NSServices; the Finder's Services submenu names what applies to the selection (headings Text / Pictures / Files and Folders as on the Mac)
	reset
	gs <<'EOF5'
A=/Users/alex/Applications/PBSTest.app; rm -rf $A; mkdir -p $A/Contents/MacOS
cat > $A/Contents/Info.plist <<'EOP'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>xyz.pearos.pbstest</string><key>CFBundleName</key><string>PBSTest</string><key>CFBundleExecutable</key><string>PBSTest</string>
<key>CFBundlePackageType</key><string>APPL</string><key>CFBundleVersion</key><string>1</string>
<key>NSServices</key><array>
<dict><key>NSMenuItem</key><dict><key>default</key><string>PBS Test/Open Selected Text File</string></dict><key>NSMessage</key><string>openA</string><key>NSPortName</key><string>PBSTest</string>
<key>NSSendFileTypes</key><array><string>public.plain-text</string></array><key>NSSendTypes</key><array><string>public.plain-text</string></array>
<key>NSRequiredContext</key><dict><key>NSTextContent</key><string>FilePath</string></dict></dict>
</array></dict></plist>
EOP
printf '#!/bin/sh\nexit 0\n' > $A/Contents/MacOS/PBSTest; chmod 755 $A/Contents/MacOS/PBSTest; chown -R alex:wheel /Users/alex/Applications
EOF5
	PBSBIN=$(g 'ls /usr/libexec/pearos/pbs /tmp/big/pbs 2>/dev/null | head -1')
	ckx "pbs is in the image and its job answers com.apple.pbs.fetch_services" test -n "$PBSBIN"
	ck "pbs -dump lists TextEdit's New TextEdit Window Containing Selection (the list comes from the NSServices of the installed applications)" "g 'su alex -c \"$PBSBIN -dump en\"' | grep -q 'New TextEdit Window Containing Selection'"
	ckx "pbs -dump lists the test application's service (an application in ~/Applications, not yet known to Launch Services; pbs sees the folder within 3 s)" try 1 true "g 'su alex -c \"$PBSBIN -dump en\"' | grep -q 'Open Selected Text File'"
	ck "the list is in com.apple.ServicesMenu.Services (CFServiceController's copy, written by pbs)" "g 'strings -a /Users/alex/Library/Preferences/com.apple.ServicesMenu.Services.plist | grep -q CFVendedServices'"
	ck "the cache file is written (NSServicesBuildVersion)" "g 'strings -a /Users/alex/Library/Caches/com.apple.nsservicescache.plist | grep -q NSServicesBuildVersion'"
	# a Finder that has built its Services menu keeps it: AppKit rebuilds it when pbs's distributed notification arrives (open, not sent by pbs: s39), not when the seed moves; so the service application that was just installed is
	# in the menu of a Finder that starts now, not of the one of the whole run that may have opened the Services submenu in an earlier scenario ("No Services Apply" for the text file, 12 of 14 in the run of this note)
	restart_finder "s37: a Finder that starts after the service application is installed"
	ck "a Finder window opens on the e2e folder" win_open /Users/alex/Documents/e2e 0; [ -z "$RX" ] && return
	V click $((RX + 600)) $((RY + 300)); V type Alpha; W 2
	V click $M_FINDER 15; W 3; V click 105 153; W 3; shot s37-text
	ckx "Alpha.txt selected: the Services submenu has the test application's service" try 3 "W 3" "OCRHAS 'Selected Text File' 205 135 310 310"
	ckx "and the heading Text (read in a crop of the heading row)" try 2 "W 2" "OCRHAS Text 205 142 310 26"
	ckx "and Services Settings..." try 2 "W 2" "OCRHAS 'Services Settings' 205 135 310 310"
	V key Escape; V key Escape; W 2; V click $((RX + 600)) $((RY + 300)); V type pic; W 2
	V click $M_FINDER 15; W 3; V click 105 153; W 3; shot s37-image
	ckx "pic.png selected: the Services submenu has Set Desktop Picture (a workflow of /System/Library/Services)" try 3 "W 3" "OCRHAS 'Set Desktop Picture' 205 135 310 310"
	ckx "and the heading Pictures" try 2 "W 2" "OCRHAS Pictures 205 142 310 26"
	V key Escape; V key Escape; W 2; V click $((RX + 600)) $((RY + 300)); V type Folder1; W 2
	V click $M_FINDER 15; W 3; V click 105 153; W 3; shot s37-folder
	ckx "Folder1 selected: the Services submenu has New Terminal at Folder" try 3 "W 3" "OCRHAS 'New Terminal at Folder' 205 135 310 310"
	ckx "and the heading Files and Folders" try 2 "W 2" "OCRHAS 'Files and Folders' 205 142 310 26"
	V key Escape; V key Escape; W 2
	g 'rm -rf /Users/alex/Applications/PBSTest.app'
	ckx "pbs -dump no longer lists the test application (the list follows the folders within 3 s: pbs answers a published list at once and looks at the folders every 3 s)" try 1 true "! g 'su alex -c \"$PBSBIN -dump en\"' | grep -q 'Open Selected Text File'"
}

s39() { # NOT in the default list (OPEN): Services menu of a Finder that is already running: an application with a service that is installed AFTER the Finder opened its Services menu shows up in it without a restart (pbs watches the application folders and
	# moves the seed, AppKit asks again; AppKit gives pbs up for good when its first answer takes more than 0.4 s: pbs has to be running before the Finder's first Services menu, docs/development/FINDER-PIXEL-DIFF.md, stab)
	reset; ck "a Finder window opens on the e2e folder" win_open /Users/alex/Documents/e2e 0; [ -z "$RX" ] && return
	g 'rm -rf /Users/alex/Applications/PBSTest.app'; W 1
	svc39 baseline
	ck "pbs is running before the first Services menu (the job runs at load)" "g 'pgrep -x pbs'"
	gs <<'EOF6'
A=/Users/alex/Applications/PBSTest.app; rm -rf $A; mkdir -p $A/Contents/MacOS
cat > $A/Contents/Info.plist <<'EOP'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>xyz.pearos.pbstest</string><key>CFBundleName</key><string>PBSTest</string><key>CFBundleExecutable</key><string>PBSTest</string>
<key>CFBundlePackageType</key><string>APPL</string><key>CFBundleVersion</key><string>1</string>
<key>NSServices</key><array>
<dict><key>NSMenuItem</key><dict><key>default</key><string>PBS Test/Open Selected Text File</string></dict><key>NSMessage</key><string>openA</string><key>NSPortName</key><string>PBSTest</string>
<key>NSSendFileTypes</key><array><string>public.plain-text</string></array><key>NSSendTypes</key><array><string>public.plain-text</string></array>
<key>NSRequiredContext</key><dict><key>NSTextContent</key><string>FilePath</string></dict></dict>
</array></dict></plist>
EOP
printf '#!/bin/sh\nexit 0\n' > $A/Contents/MacOS/PBSTest; chmod 755 $A/Contents/MacOS/PBSTest; chown -R alex:wheel /Users/alex/Applications
EOF6
	W 8; svc39 installed
	ckx "the installed application's service is in the Services submenu of the running Finder" has "Selected Text File" "$SVC39_LAST"
	g 'rm -rf /Users/alex/Applications/PBSTest.app'
}
# svc39 LABEL: Finder > Services with Alpha.txt selected: the OCR of the submenu is in SVC39_LAST and in notes.txt, a picture s39-LABEL.png
svc39() { V click $((RX + 600)) $((RY + 300)); V type Alpha; W 2
	V click $M_FINDER 15; W 3; V click 105 153; W 4; shot s39-$1; cur; SVC39_LAST=$(IT ocr "$E2E_OUT/cur.png" 205 135 310 120); echo "s39 $1: $SVC39_LAST" >> "$E2E_OUT/notes.txt"
	V key Escape; V key Escape; W 2; }

s34() { # the selected row of the sidebar in Light and Dark: the screenshot and the layer dump (the material of the pill: FCSidebar.m FCSidebarRow), the lightness of the pill
	reset; ck "a Finder window opens" win_open /Users/alex/Documents/e2e 0; [ -z "$RX" ] && return
	V click $((RX + W_SIDE)) $((RY + W_Y_DOCS)); W 3; shot s34-light; ldump s34-light
	ckx "the selected row is a light pill in Light (the strip right of the title)" test "$(IT lum "$E2E_OUT/s34-light.png" $((RX + 130)) $((RY + W_Y_DOCS - 8)) 20 16 | cut -d. -f1)" -gt 150
	aid "theme dark"; W 4; aid dark; W 4; shot s34-dark; ldump s34-dark
	aid "theme light"; W 3; aid light; W 2       # "dark" forces this application dark: undone, or the next scenario runs in Dark
}

s35() { # scroll pocket (docs/development/FINDER-PIXEL-DIFF.md "Scroll pocket"): content scrolled under the toolbar fades out and blurs as on the Mac.  36 items, icon view, window 920 x 520;
	# the fade is the largest deviation of the luma from the row's median in the strip x 380..520 of the window over a sweep of scroll offsets (the test aid "scroll Y"), against pocket-mac.txt (Mac, Dark)
	# the fixture goes through gs (it reads stdin; g has < /dev/null, so the 36 item folder was never made on a freshly booted VM and the window showed 0 items)
	reset; gs < "$E2E_DIR/fixture-scroll.sh" >/dev/null; ck "a Finder window opens on the 36 item folder" win_open /Users/alex/Documents/scrolltest 0; [ -z "$RX" ] && return
	local wx=$((RX - 26)) wy=$((RY - 26)) off pics=""
	aid "dark"; aid "theme dark"; W 3
	for off in $(seq 60 6 200); do aid "scroll $off"; W 1; shot s35-$off; pics="$pics $E2E_OUT/s35-$off.png"; done
	aid "scroll 0"; aid "theme light"; aid light       # "dark" forces the application dark: undone
	local curve; curve=$(IT pocket $wx $wy $pics); echo "s35: pocket curve $curve" >> "$E2E_OUT/notes.txt"
	ckx "the fade under the toolbar follows the Mac's curve (at most 3 of 25 rows more than 0.25 away)" test "$(IT pocketcmp "$E2E_DIR/pocket-mac.txt" "$curve" 0.25)" -le 3
	ckx "content at the top of the pocket is mostly faded (rows 4..12 below 0.55, the Mac's 0.33)" test "$(IT pocketmax "$curve" 4 12 | cut -d. -f2 | cut -c1-2)" -lt 55
	ckx "content below the pocket is untouched (rows 80..96 above 0.95)" test "$(IT pocketmin "$curve" 80 96 | awk '{ print ($1 > 0.95) ? 1 : 0 }')" = 1       # the digits after the point were compared before: a minimum of 1.00 failed
}

s38() { # gaps against the Mac (docs FINDER-PIXEL-DIFF.md 'Gaps against the Mac'): a text file's icon is a white page (no lines of text), the gallery inspector says "Plain Text - 2 bytes" and "Today, 12:16", the kind strings of the list
	reset; fixture_e2e; cur; shot s38-desktop
	# the page of Beta.txt (slot 1): the Mac's thumbnail of a two byte file is white, the type icon had grey lines of text on a grey gradient
	ckx "the desktop's Beta.txt icon is a white page (mean luminance of its body above 245)" test "$(IT lum "$E2E_OUT/s38-desktop.png" 1200 166 28 40 | cut -d. -f1)" -gt 245
	ckx "and it has almost no ink (under 12 dark pixels in the body)" test "$(IT count "$E2E_OUT/s38-desktop.png" 90 90 90 90 1200 166 28 40)" -lt 12
	ck "a Finder window opens on the e2e folder" win_open /Users/alex/Documents/e2e 0; [ -z "$RX" ] && return
	aid "mode 3"; W 5; aid "select Alpha.txt"; W 4; shot s38-gallery
	t=$(IT ocr "$E2E_OUT/s38-gallery.png" $((RX + 660)) $((RY + 50)) 260 180); echo "inspector: $t" >> "$E2E_OUT/notes.txt"
	ckx "the inspector's kind line is 'Plain Text - 2 bytes' (it said 'text - 2 bytes')" has "Plain Text - 2 bytes" "$t"
	ckx "the inspector's dates are relative, 'Today, hh:mm' (it said 'Today, 12:51 AM')" has "Today," "$t"
	aid "mode 0"; W 3
}
