/* FreeBSD bindings of the Control Center's actions (temporary, until pearOS has the macOS frameworks behind the real calls: DisplayServices, CoreAudio, CoreWLAN, IOBluetooth, IOPS).
 * mixer(8) for the volume, backlight(8) or the ACPI video sysctl for the brightness, hw.acpi.battery.* for the battery, the clevo_dchu sysctl for the keyboard
 * backlight; added: ifconfig(8) for Wi-Fi and ngctl(8) / service(8) for Bluetooth.  Plain C + POSIX (no Foundation): testable on the FreeBSD VM with test/platform_test.c.
 * Every function returns a negative number (or 0 for a setter) when the machine has no such device: the callers then fall back to something else or hide the control. */
#ifndef CCPLATFORM_H
#define CCPLATFORM_H
#ifdef __cplusplus
extern "C" {
#endif
int  ccp_is_freebsd(void);                       /* 1 when FreeBSD is underneath (a native program, or a Mach-O one on darwinator) */
double ccp_volume_get(void);                     /* 0..1, -1: no mixer */
int  ccp_volume_set(double v);                   /* 1 done */
double ccp_brightness_get(void);                 /* 0..1, -1: no backlight */
int  ccp_brightness_set(double v);
int  ccp_battery_percent(void);                  /* -1: no battery */
int  ccp_battery_charging(void);
double ccp_kbd_get(void);                        /* -1: no keyboard backlight */
int  ccp_kbd_set(double v);
int  ccp_wifi_interface(char *name, int size);   /* first wlan interface, 1 found */
int  ccp_wifi_power(void);                       /* 1 on (UP), 0 off, -1 no Wi-Fi */
int  ccp_wifi_set(int on);
int  ccp_bluetooth_power(void);                  /* 1 / 0, -1 no controller */
int  ccp_bluetooth_set(int on);
int  ccp_sound_list(char names[][64], int max, int *current);   /* /dev/sndstat: "pcmN: <description> ..."; count, *current = index of the default unit (-1 unknown) */
int  ccp_sound_set(int index);                   /* sysctl hw.snd.default_unit = N of that entry; 1 done */
int  ccp_wifi_scan(char names[][64], int max);   /* "ifconfig wlanN list scan": SSIDs, strongest first as printed; 0 when none or not allowed */
int  ccp_wifi_scan_ex(char names[][64], int secured[], int max);   /* the same, and 1 in secured[i] when the network needs a key (CAPS has P) */
int  ccp_wifi_join(const char *ssid, const char *passphrase, int secured);   /* wpa_cli: 1 selected, 0 failed, -2 needs a passphrase */
int  ccp_bluetooth_devices_ex(char names[][64], char addrs[][18], int max);   /* names and bdaddrs ("aa:bb:..") of hcsecd.conf */
int  ccp_bluetooth_connected(const char *addr);   /* hccontrol read_connection_list: ACL handle > 0, 0 not connected, -1 no controller */
int  ccp_bluetooth_connect(const char *addr, int on);   /* hccontrol create_connection / disconnect: 1 done */
int  ccp_bluetooth_devices(char names[][64], int max);   /* the paired devices of /etc/bluetooth/hcsecd.conf (names) */
#ifdef __cplusplus
}
#endif
#endif
