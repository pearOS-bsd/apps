#!/bin/sh
# creates fake devices in $1 (a directory) for platform_test: mixer, backlight, ifconfig, ngctl, service, each writing its state to $1/state.<name>
d=$1; mkdir -p $d
cat > $d/mixer <<'X'
#!/bin/sh
D=$(dirname "$0"); case "$1" in -s) echo "vol:$(cat $D/state.vol 2>/dev/null || echo 0.50):0.50";; vol=*) echo "${1#vol=}" > $D/state.vol;; esac
X
cat > $d/backlight <<'X'
#!/bin/sh
D=$(dirname "$0"); if [ -n "$1" ]; then echo "$1" > $D/state.bl; else cat $D/state.bl 2>/dev/null || echo 80; fi
X
cat > $d/ifconfig <<'X'
#!/bin/sh
D=$(dirname "$0"); case "$1" in -l) echo "vtnet0 wlan0 lo0";; wlan0) if [ "$2" = list ]; then printf "SSID/MESH ID                      BSSID              CHAN RATE   S:N     INT CAPS\\nHome Net                          00:11:22:33:44:55    6   54M -60:-95  100 EPS\\nCafe                              aa:bb:cc:dd:ee:ff   11   54M -70:-95  100 EP\\nGuest Open                        11:22:33:44:55:66    1   54M -50:-95  100 Es\\n"; elif [ -n "$2" ]; then echo $2 > $D/state.wlan; else if [ "$(cat $D/state.wlan 2>/dev/null)" = up ]; then echo "wlan0: flags=8843<UP,BROADCAST,RUNNING,SIMPLEX,MULTICAST> metric 0 mtu 1500"; else echo "wlan0: flags=8802<BROADCAST,SIMPLEX,MULTICAST> metric 0 mtu 1500"; fi; fi;; esac
X
cat > $d/ngctl <<'X'
#!/bin/sh
D=$(dirname "$0"); echo "There are 2 total nodes:"; echo "  Name: ubt0  Type: ubt  ID: 00000003  Num hooks: 1"; [ "$(cat $D/state.bt 2>/dev/null)" = onestart ] && echo "  Name: ubt0hci  Type: hci  ID: 00000004  Num hooks: 2"; exit 0
X
cat > $d/service <<'X'
#!/bin/sh
D=$(dirname "$0"); echo "$2" > $D/state.bt
X
cat > $d/wpa_cli <<'X'
#!/bin/sh
# wpa_cli -i IF COMMAND ...: a supplicant with one known network ("Cafe", id 0); every command is logged to state.wpalog
D=$(dirname "$0"); shift; shift; echo "$*" >> $D/state.wpalog; [ -f $D/state.wpanets ] || printf '0\tCafe\tany\t[DISABLED]\n' > $D/state.wpanets
case "$1" in
list_networks) echo "network id / ssid / bssid / flags"; cat $D/state.wpanets;;
add_network) n=$(wc -l < $D/state.wpanets | tr -d ' '); printf '%s\t%s\tany\t[DISABLED]\n' $n "new$n" >> $D/state.wpanets; echo $n;;
set_network|select_network|enable_network|remove_network|save_config) echo OK;;
esac
X
cat > $d/hccontrol <<'X'
#!/bin/sh
# hccontrol -n NODE COMMAND ...: logs to state.btlog; create_connection makes an ACL link (handle 42), disconnect removes it
D=$(dirname "$0"); shift; shift; echo "$*" >> $D/state.btlog
case "$1" in
create_connection) printf '%s     42  ACL    0 MAST    NONE       0 0/12 OPEN\n' "$2" > $D/state.btlinks;;
disconnect) if [ "$2" = 42 ]; then rm -f $D/state.btlinks; fi;;
read_connection_list) echo "Remote BD_ADDR    Handle Type Mode Role Encrypt Pending Queue State"; cat $D/state.btlinks 2>/dev/null; true;;
esac
X
cat > $d/hcsecd.conf <<'X'
# paired devices
device {
	bdaddr	00:11:22:33:44:55;
	name	"Magic Keyboard";
	key	nokey;
	pin	"0000";
}
device {
	bdaddr	aa:bb:cc:dd:ee:ff;
	name	"AirPods Pro";
	key	nokey;
}
X
chmod +x $d/*
cat > $d/sndstat <<'X'
Installed devices:
pcm0: <Intel HDA Speakers> (play/rec) default
pcm1: <USB Headset> (play/rec)
pcm2: <HDMI Capture> (rec)
X
