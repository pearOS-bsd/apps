#!/bin/bash
# scenarios.sh: the 14 end-to-end scenarios of the Cocoa Finder.  Each sXX function does actions through VNC (vncctl.py),
# waits, takes screenshots and asks the guest (ssh) about the file system; ck records every check, a scenario passes when none failed.

# every scenario starts from: the desktop fixture, no Finder window, nothing selected
reset() { close_all; fixture_check; V click 640 400; W 1; }
fixture_check() { g 'test -d "/Users/alex/Desktop/Alpha Folder" && test -f /Users/alex/Desktop/Beta.txt' || fixture; }

s01() { # desktop shows ~/Desktop and the menu bar reads Finder File Edit View Go Window Help
	reset; shot s01-desktop
	bar=$(IT ocr "$E2E_OUT/s01-desktop.png" 0 0 420 30); echo "menubar: $bar" >> "$E2E_OUT/notes.txt"
	for m in Finder File Edit View Go Window Help; do ck "menu bar has '$m'" has "$m" "'$bar'"; done
	grid=$(IT ocr "$E2E_OUT/s01-desktop.png" 1130 60 150 620); echo "grid: $grid" >> "$E2E_OUT/notes.txt"
	for f in "Alpha Folder" Beta.txt Delta.png Epsilon.txt Gamma.csv; do ck "desktop shows '$f'" has "'$f'" "'$grid'"; done
	ck "clock shown at the right of the menu bar" has ":" "'$(IT ocr "$E2E_OUT/s01-desktop.png" 1100 0 180 30)'"
	# icons at the top of the first column (not mirrored to the bottom): the folder is drawn at the top, the wallpaper is bare below the 6th slot
	ck "first icon slot (folder) is drawn at the top of the column" "[ $(IT count "$E2E_OUT/s01-desktop.png" 115 210 251 30 1180 40 70 60) -gt 400 ]"
	# live update: a file made in the guest appears on the desktop without a restart
	g 'su alex -c "echo z > /Users/alex/Desktop/Zeta.txt"'
	ckx "a new file shows up on the desktop by itself" try 1 true "OCRHAS Zeta 1130 60 150 700"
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
	V click 1214 640; ckx "Cmd-A selects every icon" try 2 "V key cmd+a" "PILLS 111110"; shot s02-all
	V click 600 450; W 1
}

s03() { # double click: folder opens a window titled with its name; files open an application
	reset
	ckx "double click on a folder opens a Finder window" try 2 "V dclick $(slot_x) $(slot_y 0)" "cur; winfind '$E2E_OUT/cur.png'"
	shot s03-folder; pos=$(winfind "$E2E_OUT/s03-folder.png") || pos=""; echo "window at: $pos" >> "$E2E_OUT/notes.txt"
	if [ -n "$pos" ]; then set -- $pos; RX=$1; RY=$2; t=$(wtitle "$E2E_OUT/s03-folder.png"); echo "title: $t" >> "$E2E_OUT/notes.txt"
		ck "the window is titled 'Alpha Folder'" has "'Alpha Folder'" "'$t'"
		ck "the window lists inside.txt" has inside.txt "'$(IT ocr "$E2E_OUT/s03-folder.png" $((RX + 170)) $((RY + 20)) 700 380)'"; fi
	P0=$(finder_pid); close_all; V click 600 450; W 1
	g 'pkill -x TextEdit' ; V dclick $(slot_x) $(slot_y 1); W 12; shot s03-textfile
	g 'ps -axo pid,etime,command | grep -iE "TextEdit|Preview|Stickies" | grep -v grep | cut -c1-150' >> "$E2E_OUT/notes.txt"
	ck "double click on Beta.txt starts an application" "g 'pgrep -f \"TextEdit|Notes|Preview|Stickies\" | grep -v pgrep'"
	ck "the Finder survived opening a text file" "[ '$(finder_pid)' = '$P0' ]"
	g 'pkill -x TextEdit; pkill -x Preview; pkill -x Stickies'; W 2
	V dclick $(slot_x) $(slot_y 2); W 12; shot s03-png; ck "the Finder survived opening a png" "[ '$(finder_pid)' = '$P0' ]"
	g 'pkill -x Preview; pkill -x TextEdit'; W 2; V click 600 450; W 1
}

s04() { # New Folder: menu click and Cmd-Shift-N, rename with typing
	reset; g 'rm -rf "/Users/alex/Desktop/untitled folder"* /Users/alex/Desktop/Named*'
	menu_open $M_FILE; shot s04-filemenu; ck "File menu lists 'New Folder'" has "'New Folder'" "'$(IT ocr "$E2E_OUT/s04-filemenu.png" 100 30 330 120)'"
	V click 170 72; W 3; shot s04-newfolder
	ck "File > New Folder creates 'untitled folder' on disk" GWAIT -d "'/Users/alex/Desktop/untitled folder'"
	V type "Named One"; V key Return; W 3; shot s04-renamed
	ck "typing a name and Return renames it on disk" GWAIT -d "'/Users/alex/Desktop/Named One'"
	ck "the old name is gone" gnot -e "'/Users/alex/Desktop/untitled folder'"
	ckx "the new name is on the desktop" try 1 true "OCRHAS 'Named One' 1000 60 280 640"
	V click 600 450; W 1; V key cmd+shift+n; W 3; shot s04-cmdshiftn
	ck "Cmd-Shift-N creates a folder" GWAIT -d "'/Users/alex/Desktop/untitled folder'"
	V type "Named Two"; V key Return; W 3
	ck "second rename on disk" GWAIT -d "'/Users/alex/Desktop/Named Two'"
	V click 600 450; W 1
}

s05() { # Cmd-D duplicate, Cmd-Delete trash, Empty Trash
	reset
	V click $(slot_x) $(slot_y 1); W 1; V key cmd+d; W 3; shot s05-dup
	ck "Cmd-D duplicates Beta.txt as 'Beta copy.txt'" GWAIT -f "'/Users/alex/Desktop/Beta copy.txt'"
	V click 600 450; W 1; V click $(slot_x) $(slot_y 1); W 1; V key cmd+BackSpace; W 3; shot s05-trash
	ck "Beta.txt is in ~/.Trash" GWAIT -e "'$TRASH/Beta.txt'"
	ck "Cmd-Delete removes Beta.txt from the desktop" gnot -e "'/Users/alex/Desktop/Beta.txt'"
	V click 73 15; W 2; shot s05-finder-menu
	ck "Finder menu offers Empty Trash" has "Empty Trash" "'$(IT ocr "$E2E_OUT/s05-finder-menu.png" 40 30 330 330)'"
	V key Escape; W 1
	V key cmd+shift+BackSpace; W 3; shot s05-empty-confirm; V key Return; W 3; shot s05-emptied
	ck "Empty Trash (Cmd-Shift-Delete) empties ~/.Trash" "[ -z \"\$(g 'ls -A /Users/alex/.Trash')\" ]"
	ck "the Finder is still running after emptying" "[ -n '$(finder_pid)' ]"
	V click 600 450; W 1
}
