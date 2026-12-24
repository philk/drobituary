// The menu bar item. Everything here runs on the main thread; Blood tells it what to show and asks what was
// picked.
#import <AppKit/AppKit.h>
#include <stdint.h>

enum { PickNone = 0, PickOpen = 1, PickCheck = 2, PickQuit = 3 };

@interface DroboMenu : NSObject
@property(strong) NSStatusItem *item;
@property(strong) NSString *shown;
@property(strong) NSMutableArray<NSNumber *> *picks;
@property BOOL windowed;
@end

static DroboMenu *menu;

@implementation DroboMenu
- (void)pick:(NSMenuItem *)sender { [self.picks addObject:@(sender.tag)]; }
- (void)reopened:(NSAppleEventDescriptor *)event reply:(NSAppleEventDescriptor *)reply { [self.picks addObject:@(PickOpen)]; }
@end

static NSImage *symbol(int32_t tone, NSString *says) {
    // The same order as drobo.Tone: good, busy, warning, bad, quiet.
    NSArray<NSString *> *names = @[ @"externaldrive.fill", @"externaldrive.fill.badge.timemachine", @"externaldrive.fill.badge.exclamationmark", @"externaldrive.fill.badge.xmark", @"externaldrive" ];
    NSUInteger at = tone >= 0 && tone < (int32_t)names.count ? (NSUInteger)tone : 4;
    NSImage *image = [NSImage imageWithSystemSymbolName:names[at] accessibilityDescription:says] ?: [NSImage imageWithSystemSymbolName:@"externaldrive" accessibilityDescription:says];
    if (at == 2 || at == 3) {
        NSColor *mark = at == 2 ? NSColor.systemOrangeColor : NSColor.systemRedColor;
        NSImageSymbolConfiguration *colours = [NSImageSymbolConfiguration configurationWithPaletteColors:@[ mark, NSColor.labelColor ]];
        image = [image imageWithSymbolConfiguration:colours];
        image.template = NO;
    } else {
        image.template = YES;
    }
    return image;
}

static NSMenuItem *choice(NSString *title, NSInteger tag, NSString *key) {
    NSMenuItem *it = [[NSMenuItem alloc] initWithTitle:title action:@selector(pick:) keyEquivalent:key];
    it.target = menu;
    it.tag = tag;
    return it;
}

void drobo_menu_open(void) {
    if (menu) return;
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
    menu = [DroboMenu new];
    menu.picks = [NSMutableArray new];
    menu.item = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    menu.item.autosaveName = @"DroboAdmin";
    menu.item.menu = [NSMenu new];
    // Without this, nothing outside this process can see or use the menu bar item.
    [NSApp finishLaunching];
}

// `text` is the lines at the top of the menu. The first one also names the icon.
void drobo_menu_show(int32_t tone, const uint8_t *text, uint64_t len) {
    if (!menu) return;
    @autoreleasepool {
        NSString *all = [[NSString alloc] initWithBytes:text length:len encoding:NSUTF8StringEncoding] ?: @"Drobo";
        NSString *now = [NSString stringWithFormat:@"%d %@", tone, all];
        if ([now isEqualToString:menu.shown]) return;
        menu.shown = now;
        NSArray<NSString *> *lines = [all componentsSeparatedByString:@"\n"];
        menu.item.button.image = symbol(tone, lines[0]);
        menu.item.button.toolTip = lines[0];
        NSMenu *m = menu.item.menu;
        [m removeAllItems];
        m.autoenablesItems = NO;
        for (NSString *line in lines) {
            NSMenuItem *it = [[NSMenuItem alloc] initWithTitle:line action:nil keyEquivalent:@""];
            it.enabled = NO;
            [m addItem:it];
        }
        [m addItem:NSMenuItem.separatorItem];
        [m addItem:choice(@"Open Drobo Admin…", PickOpen, @"")];
        [m addItem:choice(@"Check Now", PickCheck, @"")];
        [m addItem:NSMenuItem.separatorItem];
        [m addItem:choice(@"Quit Drobo Admin", PickQuit, @"")];
    }
}

// What was picked, oldest first, or 0.
int32_t drobo_menu_pick(void) {
    if (menu.picks.count == 0) return PickNone;
    int32_t first = menu.picks[0].intValue;
    [menu.picks removeObjectAtIndex:0];
    return first;
}

static void quit_means_quit(NSMenu *m) {
    for (NSMenuItem *it in m.itemArray) {
        if (it.submenu) quit_means_quit(it.submenu);
        // The window toolkit's own Quit only closes the window.
        if ([it.keyEquivalent isEqualToString:@"q"] && it.target != menu) {
            it.target = menu;
            it.action = @selector(pick:);
            it.tag = PickQuit;
        }
    }
}

// With a window the app is in the Dock and has a menu; without one it's only in the menu bar.
void drobo_menu_windowed(int32_t yes) {
    if (!menu || menu.windowed == (yes != 0)) return;
    menu.windowed = yes != 0;
    [NSApp setActivationPolicy:yes ? NSApplicationActivationPolicyRegular : NSApplicationActivationPolicyAccessory];
    if (!yes) return;
    quit_means_quit(NSApp.mainMenu);
    // Opening the app again while it runs, from Finder or Spotlight, shows the window.
    [NSAppleEventManager.sharedAppleEventManager setEventHandler:menu andSelector:@selector(reopened:reply:) forEventClass:kCoreEventClass andEventID:kAEReopenApplication];
    [NSApp activateIgnoringOtherApps:YES];
}

void drobo_menu_front(void) {
    [NSApp activateIgnoringOtherApps:YES];
    for (NSWindow *w in NSApp.windows) {
        if (w.canBecomeMainWindow && (w.visible || w.miniaturized)) {
            [w deminiaturize:nil];
            [w makeKeyAndOrderFront:nil];
        }
    }
}

void drobo_menu_close(void) {
    if (!menu) return;
    [NSStatusBar.systemStatusBar removeStatusItem:menu.item];
    menu = nil;
}
