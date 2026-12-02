-- dump-menus.applescript: titles (with key equivalents) of every menu of the Finder that is running, from the accessibility tree
-- osascript dump-menus.applescript  >  menus.txt        (needs Automation + Accessibility of the caller for System Events)
tell application "System Events"
	tell process "Finder"
		set out to ""
		repeat with mb in menu bar items of menu bar 1
			set mname to name of mb
			set out to out & "## " & mname & linefeed
			try
				repeat with mi in menu items of menu 1 of mb
					set t to name of mi
					if t is missing value then set t to "-"
					set k to ""
					try
						set c to value of attribute "AXMenuItemCmdChar" of mi
						if c is not missing value and c is not "" then set k to "  [" & c & " " & (value of attribute "AXMenuItemCmdModifiers" of mi) & "]"
					end try
					set en to ""
					try
						if not (enabled of mi) then set en to "  (disabled)"
					end try
					set out to out & t & k & en & linefeed
				end repeat
			end try
		end repeat
		return out
	end tell
end tell
