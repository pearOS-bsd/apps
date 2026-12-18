/* uncclient KIND [TIMEOUT]: a CFUserNotification client (Apple's CoreFoundation) for the tests of UserNotificationCenter.
 * KIND 0 caution alert with three buttons, 1 note with one button, 2 plain with progress, pop-up, two text fields (the second secure), one check box,
 * 3 stop, 4 plain with a secure second field, 5 plain with radio buttons (UseRadioButtonsFlag), 6 note with two buttons, 7 plain with two check boxes.
 * Prints the response flags and the text values. */
#include <CoreFoundation/CoreFoundation.h>
#include <stdio.h>
#include <stdlib.h>
int main(int argc, char **argv) {
	int kind = argc > 1 ? atoi(argv[1]) : 0; double to = argc > 2 ? atof(argv[2]) : 20;
	CFStringRef tf[] = { CFSTR("Name"), CFSTR("Password") }, pu[] = { CFSTR("One"), CFSTR("Two"), CFSTR("Three") }, cb[] = { CFSTR("Check A"), CFSTR("Check B") };
	CFArrayRef atf = CFArrayCreate(NULL, (const void **)tf, 2, &kCFTypeArrayCallBacks), apu = CFArrayCreate(NULL, (const void **)pu, 3, &kCFTypeArrayCallBacks), acb = CFArrayCreate(NULL, (const void **)cb, 2, &kCFTypeArrayCallBacks);
	const void *k[10], *v[10]; int n = 0; CFOptionFlags fl = kCFUserNotificationPlainAlertLevel;
	k[n] = kCFUserNotificationAlertHeaderKey; v[n++] = CFSTR("Header text of the alert");
	k[n] = kCFUserNotificationAlertMessageKey; v[n++] = CFSTR("Message text of the alert, a bit longer so that it wraps onto a second line of the window.");
	k[n] = kCFUserNotificationDefaultButtonTitleKey; v[n++] = CFSTR("Default");
	if (kind == 0) { fl = kCFUserNotificationCautionAlertLevel; k[n] = kCFUserNotificationAlternateButtonTitleKey; v[n++] = CFSTR("Alternate"); k[n] = kCFUserNotificationOtherButtonTitleKey; v[n++] = CFSTR("Other"); }
	if (kind == 1) { fl = kCFUserNotificationNoteAlertLevel; v[2] = CFSTR("OK"); }
	if (kind == 2) { k[n] = kCFUserNotificationAlternateButtonTitleKey; v[n++] = CFSTR("Cancel"); k[n] = kCFUserNotificationTextFieldTitlesKey; v[n++] = atf; k[n] = kCFUserNotificationPopUpTitlesKey; v[n++] = apu; k[n] = kCFUserNotificationCheckBoxTitlesKey; v[n++] = CFArrayCreate(NULL, (const void **)cb, 1, &kCFTypeArrayCallBacks); int z = 0; k[n] = kCFUserNotificationProgressIndicatorValueKey; v[n++] = CFNumberCreate(NULL, kCFNumberIntType, &z); fl |= CFUserNotificationSecureTextField(1); }
	if (kind == 3) { fl = kCFUserNotificationStopAlertLevel; v[2] = CFSTR("OK"); }
	if (kind == 4) { fl |= CFUserNotificationSecureTextField(1); k[n] = kCFUserNotificationTextFieldTitlesKey; v[n++] = atf; k[n] = kCFUserNotificationAlternateButtonTitleKey; v[n++] = CFSTR("Cancel"); }
	if (kind == 5) { fl |= kCFUserNotificationUseRadioButtonsFlag; k[n] = kCFUserNotificationPopUpTitlesKey; v[n++] = apu; k[n] = kCFUserNotificationCheckBoxTitlesKey; v[n++] = acb; }
	if (kind == 6) { fl = kCFUserNotificationNoteAlertLevel; k[n] = kCFUserNotificationAlternateButtonTitleKey; v[n++] = CFSTR("Second"); }
	if (kind == 7) { k[n] = kCFUserNotificationCheckBoxTitlesKey; v[n++] = acb; }
	CFDictionaryRef d = CFDictionaryCreate(NULL, k, v, n, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
	SInt32 err = 0; CFOptionFlags resp = 99;
	CFUserNotificationRef nt = CFUserNotificationCreate(NULL, to, fl, &err, d);
	printf("create err=%d\n", (int)err);
	err = CFUserNotificationReceiveResponse(nt, to + 5, &resp);
	printf("kind %d recv err=%d resp=%#lx\n", kind, (int)err, (unsigned long)resp);
	if (kind == 2 || kind == 4) for (int i = 0; i < 2; i++) { CFStringRef s = CFUserNotificationGetResponseValue(nt, kCFUserNotificationTextFieldValuesKey, i); char b[256] = ""; if (s) CFStringGetCString(s, b, sizeof b, kCFStringEncodingUTF8); printf("field %d = [%s]\n", i, b); }
	return 0;
}
