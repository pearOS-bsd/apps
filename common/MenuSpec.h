/* MenuSpec.h: builds a main menu from a text tree in the form the accessibility API reports an application's menus
 * (one `MENU "Title"` line per menu, then one line per item: `"Title" key="K" mods=N`, `null` for a separator, two spaces of
 * indent per submenu level).  `mods` are the AXMenuItemCmdModifiers bits (1 shift, 2 option, 4 control, 8 no command, 16 function).
 * The items AppKit adds itself (Start Dictation, Emoji & Symbols, AutoFill, Services Settings, Quit and Keep Windows, the tab items,
 * the Window menu's tiling items) are not in the text.  Actions come from the table below (by title) or from the app's own map.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>

static NSDictionary<NSString *, NSString *> *MSStandardActions(void) {
	return @{
		@"About %@": @"orderFrontStandardAboutPanel:", @"Hide %@": @"hide:", @"Hide Others": @"hideOtherApplications:", @"Show All": @"unhideAllApplications:", @"Quit %@": @"terminate:",
		@"Close": @"performClose:", @"Undo": @"undo:", @"Redo": @"redo:", @"Cut": @"cut:", @"Copy": @"copy:", @"Paste": @"paste:", @"Paste and Match Style": @"pasteAsPlainText:", @"Delete": @"delete:", @"Select All": @"selectAll:",
		@"Show Spelling and Grammar": @"showGuessPanel:", @"Check Document Now": @"checkSpelling:", @"Check Spelling While Typing": @"toggleContinuousSpellChecking:", @"Check Grammar With Spelling": @"toggleGrammarChecking:", @"Correct Spelling Automatically": @"toggleAutomaticSpellingCorrection:",
		@"Show Substitutions": @"orderFrontSubstitutionsPanel:", @"Smart Copy/Paste": @"toggleSmartInsertDelete:", @"Smart Quotes": @"toggleAutomaticQuoteSubstitution:", @"Smart Dashes": @"toggleAutomaticDashSubstitution:", @"Smart Links": @"toggleAutomaticLinkDetection:", @"Data Detectors": @"toggleAutomaticDataDetection:", @"Text Replacement": @"toggleAutomaticTextReplacement:",
		@"Make Upper Case": @"uppercaseWord:", @"Make Lower Case": @"lowercaseWord:", @"Capitalize": @"capitalizeWord:", @"Start Speaking": @"startSpeaking:", @"Stop Speaking": @"stopSpeaking:",
		@"Jump to Selection": @"centerSelectionInVisibleArea:", @"Page Setup…": @"runPageLayout:", @"Print…": @"print:",
		@"Show Fonts": @"orderFrontFontPanel:", @"Bold": @"addFontTrait:", @"Italic": @"addFontTrait:", @"Bigger": @"modifyFont:", @"Smaller": @"modifyFont:", @"Show Colors": @"orderFrontColorPanel:",
		@"Align Left": @"alignLeft:", @"Center": @"alignCenter:", @"Justify": @"alignJustified:", @"Align Right": @"alignRight:",
		@"Minimize": @"performMiniaturize:", @"Zoom": @"performZoom:", @"Bring All to Front": @"arrangeInFront:", @"Enter Full Screen": @"toggleFullScreen:",
		@"Open…": @"openDocument:", @"New": @"newDocument:", @"Save…": @"saveDocument:", @"Save As…": @"saveDocumentAs:", @"Duplicate": @"duplicateDocument:", @"Rename…": @"renameDocument:", @"Move To…": @"moveDocument:",
		@"Hide Toolbar": @"toggleToolbarShown:", @"Customize Toolbar…": @"runToolbarCustomizationPalette:", @"Close All": @"closeAll:", @"Minimize All": @"miniaturizeAll:", @"Zoom All": @"zoomAll:",
	};
}
static NSEventModifierFlags MSMods(int m) {
	NSEventModifierFlags f = (m & 8) ? 0 : NSEventModifierFlagCommand;
	if (m & 1) f |= NSEventModifierFlagShift; if (m & 2) f |= NSEventModifierFlagOption; if (m & 4) f |= NSEventModifierFlagControl; if (m & 16) f |= NSEventModifierFlagFunction;
	return f;
}
/* appName replaces %@ in titles; actions: title (or title with the app name as %@) -> selector name, or target-specific: pass `target` for them (nil = first responder) */
static NSMenu *MSBuild(const char *spec, NSString *appName, NSDictionary<NSString *, NSString *> *actions, id target, NSDictionary<NSString *, NSNumber *> *tags) {
	NSMenu *bar = [NSMenu new]; NSMutableArray<NSMenu *> *menus = [NSMutableArray array]; NSMutableArray<NSMenuItem *> *lastAt = [NSMutableArray array];
	NSDictionary *std = MSStandardActions();
	for (NSString *line in [@(spec) componentsSeparatedByString: @"\n"]) {
		if (!line.length) continue;
		if ([line hasPrefix: @"MENU "]) { NSString *t = [[line substringFromIndex: 6] stringByReplacingOccurrencesOfString: @"\"" withString: @""]; NSMenu *m = [[NSMenu alloc] initWithTitle: t]; m.autoenablesItems = YES; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; menus = [NSMutableArray arrayWithObject: m]; lastAt = [NSMutableArray array]; continue; }
		int d = 0; while (d < (int)line.length && [line characterAtIndex: d] == ' ') d++; d = d / 2 - 1;
		NSString *body = [line substringFromIndex: (d + 2) * 2 - 0 - 0]; body = [line substringFromIndex: (NSUInteger)(d + 1) * 2];
		while ((int)menus.count > d + 1) [menus removeLastObject];
		if ((int)menus.count < d + 1) { NSMenuItem *p = lastAt[d - 1]; NSMenu *sm = [[NSMenu alloc] initWithTitle: p.title]; sm.autoenablesItems = YES; p.submenu = sm; [menus addObject: sm]; }
		NSMenu *cur = menus.lastObject; while ((int)lastAt.count > d) [lastAt removeLastObject];
		if ([body hasPrefix: @"null"]) { [cur addItem: NSMenuItem.separatorItem]; [lastAt addObject: (NSMenuItem *)NSNull.null]; continue; }
		NSRange q = [body rangeOfString: @"\"" options: 0 range: NSMakeRange(1, body.length - 1)]; NSString *title = [body substringWithRange: NSMakeRange(1, q.location - 1)]; NSString *rest = [body substringFromIndex: q.location + 1];
		title = [title stringByReplacingOccurrencesOfString: @"\\t" withString: @"\t"];
		NSString *key = @""; int mods = 0; NSRange kr = [rest rangeOfString: @" key=\""];
		if (kr.location != NSNotFound) { NSString *k = [rest substringFromIndex: NSMaxRange(kr)]; NSRange e = [k rangeOfString: @"\" mods="]; key = [k substringToIndex: e.location]; mods = [[k substringFromIndex: NSMaxRange(e)] intValue]; if ([key isEqual: @"\\b"]) key = @"\x08"; else if ([key isEqual: @"\\t"]) key = @"\t"; else if ([key isEqual: @"\\\\"]) key = @"\\"; else if ([key hasPrefix: @"\\u"]) key = [NSString stringWithFormat: @"%C", (unichar)strtol(key.UTF8String + 2, NULL, 16)]; }
		BOOL generic = [title containsString: appName] ; NSString *gt = generic ? [title stringByReplacingOccurrencesOfString: appName withString: @"%@"] : title;
		NSString *an = actions[title] ?: actions[gt] ?: std[gt] ?: std[title]; SEL sel = an.length ? NSSelectorFromString(an) : NULL;
		if ([title isEqual: @"Find…"] || [title isEqual: @"Find Next"] || [title isEqual: @"Find Previous"] || [title isEqual: @"Use Selection for Find"] || [title isEqual: @"Find and Replace…"] || [title isEqual: @"Replace All"] || [title isEqual: @"Replace"] || [title isEqual: @"Replace All in Selection"] || [title isEqual: @"Replace and Find Next"] || [title isEqual: @"Hide Find Bar"]) { if (!sel) sel = @selector(performTextFinderAction:); }
		NSMenuItem *it = [[NSMenuItem alloc] initWithTitle: title action: sel keyEquivalent: key]; it.keyEquivalentModifierMask = MSMods(mods);
		if ([key length] == 1 && [key characterAtIndex: 0] >= 'A' && [key characterAtIndex: 0] <= 'Z') { it.keyEquivalent = key.lowercaseString; if (mods & 1) it.keyEquivalentModifierMask |= NSEventModifierFlagShift; }
		if (tags[title]) it.tag = tags[title].integerValue;
		if (target && (actions[title] || actions[gt])) it.target = target;
		[cur addItem: it]; [lastAt addObject: it];
	}
	return bar;
}
