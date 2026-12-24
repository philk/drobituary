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

// The front of a Drobo: three bays, each with its light. Trouble adds a coloured mark, and without news it's faint.
static NSImage *glyph(int32_t tone, NSString *says) {
    // The same order as drobo.Tone: good, busy, warning, bad, quiet.
    BOOL marked = tone >= 1 && tone <= 3;
    NSImage *image = [NSImage imageWithSize:NSMakeSize(18, 18) flipped:NO drawingHandler:^BOOL(NSRect all) {
        NSColor *ink = marked ? NSColor.labelColor : NSColor.blackColor;
        if (tone < 0 || tone > 3) ink = [ink colorWithAlphaComponent:0.45];
        NSBezierPath *box = [NSBezierPath bezierPathWithRoundedRect:NSMakeRect(1.5, 1.5, 15, 15) xRadius:4 yRadius:4];
        for (int i = 0; i < 3; i++) {
            double y = 3.75 + 4 * i;
            [box appendBezierPath:[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(4, y, 10, 2.5) xRadius:1 yRadius:1]];
            [box appendBezierPath:[NSBezierPath bezierPathWithRect:NSMakeRect(11, y + 0.5, 2, 1.5)]];
        }
        box.windingRule = NSWindingRuleEvenOdd;
        [ink setFill];
        [box fill];
        if (!marked) return YES;
        NSRect mark = NSMakeRect(9.5, 0, 8.5, 8.5);
        NSGraphicsContext.currentContext.compositingOperation = NSCompositingOperationClear;
        [[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(mark, -1.25, -1.25)] fill];
        NSGraphicsContext.currentContext.compositingOperation = NSCompositingOperationSourceOver;
        [(tone == 1 ? NSColor.systemBlueColor : tone == 2 ? NSColor.systemOrangeColor : NSColor.systemRedColor) setFill];
        [[NSBezierPath bezierPathWithOvalInRect:mark] fill];
        // Not by colour alone: dots for work, an exclamation mark for a warning, a cross for something critical.
        [NSColor.whiteColor set];
        NSBezierPath *line = [NSBezierPath new];
        line.lineWidth = 1.3;
        line.lineCapStyle = NSLineCapStyleRound;
        double x = NSMidX(mark), y = NSMidY(mark);
        if (tone == 1) {
            for (int i = -1; i <= 1; i++) [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(x + 2.1 * i - 0.7, y - 0.7, 1.4, 1.4)] fill];
        } else if (tone == 2) {
            [line moveToPoint:NSMakePoint(x, y + 2.3)];
            [line lineToPoint:NSMakePoint(x, y)];
            [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(x - 0.75, y - 2.9, 1.5, 1.5)] fill];
        } else {
            [line moveToPoint:NSMakePoint(x - 1.6, y - 1.6)];
            [line lineToPoint:NSMakePoint(x + 1.6, y + 1.6)];
            [line moveToPoint:NSMakePoint(x - 1.6, y + 1.6)];
            [line lineToPoint:NSMakePoint(x + 1.6, y - 1.6)];
        }
        [line stroke];
        return YES;
    }];
    image.template = !marked;
    image.accessibilityDescription = says;
    return image;
}

static NSMenuItem *choice(NSString *title, NSInteger tag, NSString *picture) {
    NSMenuItem *it = [[NSMenuItem alloc] initWithTitle:title action:@selector(pick:) keyEquivalent:@""];
    it.image = [NSImage imageWithSystemSymbolName:picture accessibilityDescription:nil];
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
        menu.item.button.image = glyph(tone, lines[0]);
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
        [m addItem:choice(@"Open Drobo Admin…", PickOpen, @"macwindow")];
        [m addItem:choice(@"Check Now", PickCheck, @"arrow.clockwise")];
        [m addItem:NSMenuItem.separatorItem];
        [m addItem:choice(@"Quit Drobo Admin", PickQuit, @"power")];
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
