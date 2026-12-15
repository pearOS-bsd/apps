#!/bin/sh
# oracle.sh TOOL OUTDIR: runs TOOL (a screencapture) and prints what it did, one fact per line, without pictures' contents.  Run with Apple's and with ours; the outputs must be equal.
S="${1:?tool}"; D="${2:?outdir}"; rm -rf "$D"; mkdir -p "$D"; cd "$D" || exit 1
facts() {	# file
	[ -f "$1" ] || { echo "  no file $1"; return; }
	sips -g format -g pixelWidth -g pixelHeight -g dpiWidth -g dpiHeight -g hasAlpha -g space -g profile "$1" 2>/dev/null | sed 1d
	for k in $(xattr "$1" | grep kMDItem | sort); do echo "  xattr $k = $(xattr -px "$k" "$1" | xxd -r -p | plutil -convert xml1 -o - - | sed -n '/<plist/,/<\/plist>/p' | tr -d '\n\t')"; done
}
t() {	# label args...
	n="$1"; shift; echo "== $n: $*"; "$S" "$@" >o 2>e; echo "  exit $?"; sed 's/^/  out /' o; sed 's/^/  err /' e; rm -f o e
}
t full -x full.png; facts full.png
t rect -x -R10,20,200,100 rect.png; facts rect.png
t jpg -x -tjpg -R0,0,64,64 a.jpg; facts a.jpg
t tiff -x -ttiff -R0,0,64,64 a.tiff; facts a.tiff
t pdf -x -tpdf -R0,0,64,64 a.pdf; ls a.pdf 2>/dev/null; head -c 8 a.pdf; echo
t noext -x -R0,0,64,64 noext; ls noext*; facts noext
t wrongext -x -R0,0,64,64 pic.jpg; facts pic.jpg
t norprops -x -r -R0,0,64,64 r.png; facts r.png
t twofiles -x -m one.png two.png; ls one.png two.png 2>/dev/null
t nofile -x
t badrect -x -R1,2,3 b.png
t badtime -x -Tz b.png
t baddisplay -x -D9 b.png
t badopt -x -Z b.png
t baddir -x -R0,0,64,64 /nonexistent/x.png
t clipboard -x -c -R0,0,30,20; osascript -e 'clipboard info' 2>&1 | head -1 | cut -c1-200
t delay -x -T1 -R0,0,16,16 d.png; facts d.png
mkdir loc; defaults write com.apple.screencapture location "$D/loc"; : >mark; sleep 1
where() { { ls loc 2>/dev/null | sed 's/^/loc: /'; find "$HOME/Desktop" -type f -newer mark 2>/dev/null | sed 's|.*/|Desktop: |'; } | sed -E 's/[0-9]{4}-[0-9]{2}-[0-9]{2}/DATE/; s/[0-9]{1,2}\.[0-9]{2}\.[0-9]{2}/TIME/; s/^/  made /'; rm -f loc/* ; find "$HOME/Desktop" -type f -newer mark -delete 2>/dev/null; : >mark; }
t p_m -x -p -m; where
t pd -x -pd; where
defaults write com.apple.screencapture name Shot; defaults write com.apple.screencapture type jpg
t pref_name_type -x -pd; where
defaults write com.apple.screencapture include-date -bool false
t nodate -x -pd; t nodate2 -x -pd; where
defaults delete com.apple.screencapture include-date; defaults delete com.apple.screencapture name; defaults delete com.apple.screencapture type
t pref_file_arg -x explicit.png; where
defaults delete com.apple.screencapture location
t desktop -x -pd; where
