# make: builds ./ControlCenter.app (bundle like the real one: Contents/Info.plist, Contents/MacOS/ControlCenter).  Window code is shared with ../dock-cocoa (SkyLightAPI, DockWindow).
CLANG = clang
SRC = CCPlatform.c CCAudio.c CCModuleWindow.m main.m CCServices.m CCStatusBar.m CCSkyLight.m CCSkyLightStartup.m CCPrefs.m CCPanel.m CCInput.m CCBanner.m CCDraw.m CCSymbols.m CCControls.m CCBento.m CCChrono.m CCGallery.m CCExtras.m CCAppStatusItems.m ../dock-cocoa/DockWindow.m ../dock-cocoa/SkyLightAPI.m
ControlCenter.app/Contents/MacOS/ControlCenter: $(SRC) CCServices.h Info.plist en.lproj/InfoPlist.strings
	mkdir -p ControlCenter.app/Contents/MacOS
	$(CLANG) -fobjc-arc -Wall -Wno-objc-literal-conversion -O1 -o $@ $(SRC) -framework Foundation -framework CoreFoundation -framework CoreGraphics -framework QuartzCore -framework CoreServices -framework CoreText -framework IOKit -framework ImageIO -framework ApplicationServices
	cp Info.plist ControlCenter.app/Contents/Info.plist
	mkdir -p ControlCenter.app/Contents/Resources/en.lproj && cp en.lproj/InfoPlist.strings ControlCenter.app/Contents/Resources/en.lproj/
clean:
	rm -rf ControlCenter.app
# FreeBSD bindings (CCPlatform.c): run on the FreeBSD VM, also against fake devices:  make check-platform
check-platform:
	$(CC) -Wall -o platform_test test/platform_test.c CCPlatform.c -lm && ./platform_test && sh test/fake.sh /tmp/ccp-fake && CCP_FAKE=/tmp/ccp-fake ./platform_test fake; rm -f platform_test
.PHONY: check-platform
