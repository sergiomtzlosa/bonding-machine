#import "BMTestSupport.h"
#import <objc/runtime.h>
#import <math.h>

#pragma mark - BMFakeEvent

@implementation BMFakeEvent

- (instancetype)init {
    self = [super init];
    if (self) {
        _fakeType = NSEventTypeLeftMouseDown;
        _fakeLocationInWindow = NSZeroPoint;
        _fakeClickCount = 1;
        _fakeModifierFlags = 0;
        _fakeCharactersIgnoringModifiers = @"";
        _fakeCharacters = @"";
    }
    return self;
}

- (NSEventType)type { return self.fakeType; }
- (NSPoint)locationInWindow { return self.fakeLocationInWindow; }
- (NSInteger)clickCount { return self.fakeClickCount; }
- (NSEventModifierFlags)modifierFlags { return self.fakeModifierFlags; }
- (CGFloat)scrollingDeltaY { return self.fakeScrollingDeltaY; }
- (BOOL)hasPreciseScrollingDeltas { return self.fakeHasPreciseScrollingDeltas; }
- (CGFloat)magnification { return self.fakeMagnification; }
- (NSString *)charactersIgnoringModifiers { return self.fakeCharactersIgnoringModifiers ?: @""; }
- (NSString *)characters { return self.fakeCharacters.length ? self.fakeCharacters : (self.fakeCharactersIgnoringModifiers ?: @""); }
- (unsigned short)keyCode { return self.fakeKeyCode; }
- (BOOL)isARepeat { return self.fakeIsARepeat; }
- (CGFloat)deltaY { return self.fakeDeltaY; }
- (NSWindow *)window { return self.fakeWindow; }
- (NSTimeInterval)timestamp { return 0.0; }

@end

BMFakeEvent *BMFakeMouse(NSEventType type, NSPoint windowPoint, NSInteger clickCount, NSEventModifierFlags flags) {
    BMFakeEvent *e = [[BMFakeEvent alloc] init];
    e.fakeType = type;
    e.fakeLocationInWindow = windowPoint;
    e.fakeClickCount = clickCount;
    e.fakeModifierFlags = flags;
    return e;
}

BMFakeEvent *BMFakeMouseInView(NSView *view, NSPoint pointInView, NSEventType type, NSInteger clickCount, NSEventModifierFlags flags) {
    NSPoint wp = [view convertPoint:pointInView toView:nil];
    BMFakeEvent *e = BMFakeMouse(type, wp, clickCount, flags);
    e.fakeWindow = view.window;
    return e;
}

BMFakeEvent *BMFakeKey(NSString *chars, unsigned short keyCode, NSEventModifierFlags flags, BOOL isRepeat) {
    BMFakeEvent *e = [[BMFakeEvent alloc] init];
    e.fakeType = NSEventTypeKeyDown;
    e.fakeCharactersIgnoringModifiers = chars ?: @"";
    e.fakeCharacters = chars ?: @"";
    e.fakeKeyCode = keyCode;
    e.fakeModifierFlags = flags;
    e.fakeIsARepeat = isRepeat;
    return e;
}

BMFakeEvent *BMFakeScroll(CGFloat dy, BOOL precise, NSEventModifierFlags flags) {
    BMFakeEvent *e = [[BMFakeEvent alloc] init];
    e.fakeType = NSEventTypeScrollWheel;
    e.fakeScrollingDeltaY = dy;
    e.fakeHasPreciseScrollingDeltas = precise;
    e.fakeModifierFlags = flags;
    return e;
}

BMFakeEvent *BMFakeMagnify(CGFloat magnification) {
    BMFakeEvent *e = [[BMFakeEvent alloc] init];
    e.fakeType = NSEventTypeMagnify;
    e.fakeMagnification = magnification;
    return e;
}

#pragma mark - Offscreen host windows

@interface BMTestWindow : NSWindow
@end
@implementation BMTestWindow
- (BOOL)canBecomeKeyWindow { return YES; }
- (BOOL)canBecomeMainWindow { return YES; }
@end

static char BMHostWindowAssociationKey;

NSWindow *BMTestHostViewSized(NSView *view, NSSize size) {
    if (view.window) return view.window;
    BMTestWindow *w = [[BMTestWindow alloc] initWithContentRect:NSMakeRect(0, 0, size.width, size.height)
                                                      styleMask:NSWindowStyleMaskTitled
                                                        backing:NSBackingStoreBuffered
                                                          defer:NO];
    w.releasedWhenClosed = NO;
    w.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    NSView *container = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, size.width, size.height)];
    w.contentView = container;
    view.frame = NSMakeRect(0, 0, size.width, size.height);
    view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [container addSubview:view];
    objc_setAssociatedObject(view, &BMHostWindowAssociationKey, w, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [w layoutIfNeeded];
    return w;
}

NSWindow *BMTestHostView(NSView *view) {
    NSSize s = view.bounds.size;
    if (s.width < 1) s.width = 1;
    if (s.height < 1) s.height = 1;
    return BMTestHostViewSized(view, s);
}

#pragma mark - Rendering helpers

static NSBitmapImageRep *BMTestBitmap(NSSize size) {
    NSInteger pw = MAX(1, (NSInteger)llround(size.width));
    NSInteger ph = MAX(1, (NSInteger)llround(size.height));
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
                                                                    pixelsWide:pw
                                                                    pixelsHigh:ph
                                                                 bitsPerSample:8
                                                               samplesPerPixel:4
                                                                      hasAlpha:YES
                                                                      isPlanar:NO
                                                                colorSpaceName:NSDeviceRGBColorSpace
                                                                   bytesPerRow:pw * 4
                                                                  bitsPerPixel:32];
    rep.size = size;
    return rep;
}

NSBitmapImageRep *BMTestRenderViewSize(NSView *view, NSSize size) {
    BMTestHostViewSized(view, size);
    [view layoutSubtreeIfNeeded];
    [view displayIfNeeded];
    NSBitmapImageRep *rep = BMTestBitmap(size);
    [view cacheDisplayInRect:view.bounds toBitmapImageRep:rep];
    return rep;
}

NSBitmapImageRep *BMTestRenderView(NSView *view) {
    NSSize size = view.bounds.size;
    if (size.width < 1) size.width = 1;
    if (size.height < 1) size.height = 1;
    return BMTestRenderViewSize(view, size);
}

NSBitmapImageRep *BMTestRenderWindowContent(NSWindow *window, NSSize size) {
    NSView *content = window.contentView;
    [window setContentSize:size];
    [content layoutSubtreeIfNeeded];
    [window displayIfNeeded];
    NSBitmapImageRep *rep = BMTestBitmap(size);
    [content cacheDisplayInRect:content.bounds toBitmapImageRep:rep];
    return rep;
}

NSString *BMTestBitmapDigest(NSBitmapImageRep *rep) {
    NSData *png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    const uint8_t *bytes = png.bytes;
    uint64_t h = 1469598103934665603ULL;
    for (NSUInteger i = 0; i < png.length; i++) {
        h ^= bytes[i];
        h *= 1099511628211ULL;
    }
    return [NSString stringWithFormat:@"%016llx", (unsigned long long)h];
}

NSInteger BMTestBitmapColorCount(NSBitmapImageRep *rep) {
    if (!rep) return 0;
    NSInteger pw = rep.pixelsWide, ph = rep.pixelsHigh;
    if (pw < 1 || ph < 1) return 0;
    NSMutableSet<NSNumber *> *seen = [NSMutableSet set];
    NSInteger stepX = MAX(1, pw / 56);
    NSInteger stepY = MAX(1, ph / 56);
    NSColorSpace *srgb = [NSColorSpace sRGBColorSpace];
    for (NSInteger y = stepY / 2; y < ph; y += stepY) {
        for (NSInteger x = stepX / 2; x < pw; x += stepX) {
            NSColor *c = [[rep colorAtX:x y:y] colorUsingColorSpace:srgb];
            if (!c) continue;
            NSInteger r = (NSInteger)lrint([c redComponent] * 15.0);
            NSInteger g = (NSInteger)lrint([c greenComponent] * 15.0);
            NSInteger b = (NSInteger)lrint([c blueComponent] * 15.0);
            NSInteger a = (NSInteger)lrint([c alphaComponent] * 3.0);
            [seen addObject:@((r << 10) | (g << 6) | (b << 2) | a)];
        }
    }
    return (NSInteger)seen.count;
}

BOOL BMTestBitmapHasVariation(NSBitmapImageRep *rep) {
    return BMTestBitmapColorCount(rep) >= 4;
}

BOOL BMTestViewHasVisibleVariation(NSView *view) {
    return BMTestBitmapHasVariation(BMTestRenderView(view));
}

#pragma mark - Engine helpers

void BMTestAdvance(BMSimulationEngine *engine, NSTimeInterval seconds) {
    NSInteger steps = (NSInteger)ceil(seconds / 0.05 - 1e-9);
    for (NSInteger i = 0; i < steps; i++) [engine advanceBy:0.05];
}

BMSimulationEngine *BMTestEngineReadyWithRecipe(NSString *identifier, BMRecipe *recipe) {
    BMSample *sample = [BMSampleLibrary sampleWithIdentifier:identifier];
    BMSession *scratch = [BMSampleLibrary newSessionWithSample:[BMSampleLibrary demoSample] recipe:[BMRecipeLibrary defaultRecipe]];
    BMSimulationEngine *e = [[BMSimulationEngine alloc] initWithSession:scratch];
    [e powerKey];
    BMTestAdvance(e, 1.3);
    [e toggleVacuum];
    BMTestAdvance(e, 5.0);
    [e loadSample:sample];
    if (recipe) [e applyRecipe:recipe];
    NSInteger guard = 0;
    while (e.state != BMMachineStateReady && e.state != BMMachineStateFault && guard++ < 800) {
        [e advanceBy:0.05];
    }
    return e;
}

BMSimulationEngine *BMTestEngineReady(NSString *identifier) {
    return BMTestEngineReadyWithRecipe(identifier, nil);
}

BOOL BMTestRunBond(BMSimulationEngine *engine) {
    if (![engine beginBond]) return NO;
    NSInteger guard = 0;
    while (engine.bonding && guard++ < 3000) [engine advanceBy:0.02];
    guard = 0;
    while (engine.state == BMMachineStateLooping && guard++ < 500) [engine advanceBy:0.02];
    return YES;
}

BOOL BMTestCloseCurrentNet(BMSimulationEngine *engine) {
    BMNet *net = [engine currentNet];
    if (!net) return NO;
    NSInteger guard = 0;
    while (!net.closed && guard++ < 8) {
        if (engine.state == BMMachineStateFault || engine.state == BMMachineStateEmergencyStop) return NO;
        if (engine.bonding) { [engine advanceBy:0.02]; continue; }
        if (![engine beginBond]) return NO;
        NSInteger g2 = 0;
        while (engine.bonding && g2++ < 3000) [engine advanceBy:0.02];
        g2 = 0;
        while (engine.state == BMMachineStateLooping && g2++ < 500) [engine advanceBy:0.02];
    }
    return net.closed;
}

BMSimulationEngine *BMTestEngineWithClosedNets(NSString *identifier, BMRecipe *recipe, NSInteger netsToClose) {
    BMSimulationEngine *e = BMTestEngineReadyWithRecipe(identifier, recipe);
    for (NSInteger i = 0; i < netsToClose; i++) {
        if (!BMTestCloseCurrentNet(e)) break;
    }
    return e;
}

@implementation BMTestEngineObserver
- (instancetype)init {
    self = [super init];
    if (self) {
        _appended = [NSMutableArray array];
    }
    return self;
}
- (void)engineDidUpdate:(BMSimulationEngine *)engine {
    self.updateCount += 1;
    if (self.onUpdate) self.onUpdate(engine);
}
- (void)engine:(BMSimulationEngine *)engine didAppendLog:(BMLogEntry *)entry {
    self.logCount += 1;
    [self.appended addObject:entry];
}
@end

#pragma mark - Persistent state

@interface BMStore (BMTestPrivate)
- (void)loadUserRecipes;
@end

@implementation BMTestStateSnapshot
@end

NSString *BMTestRecipesPath(void) {
    NSArray<NSString *> *paths = NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES);
    NSString *base = paths.firstObject ?: [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support"];
    return [[base stringByAppendingPathComponent:@"Bonding Machine"] stringByAppendingPathComponent:@"recipes.json"];
}

BMTestStateSnapshot *BMTestSnapshotState(void) {
    BMTestStateSnapshot *s = [[BMTestStateSnapshot alloc] init];
    NSString *path = BMTestRecipesPath();
    s.recipesExisted = [[NSFileManager defaultManager] fileExistsAtPath:path];
    s.recipesData = s.recipesExisted ? [NSData dataWithContentsOfFile:path] : nil;
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    BMStore *store = [BMStore shared];
    s.guidedHints = store.guidedHints;
    s.reducedMotion = store.reducedMotion;
    s.soundEnabled = store.soundEnabled;
    s.imperialUnits = store.imperialUnits;
    (void)d;
    return s;
}

void BMTestRestoreState(BMTestStateSnapshot *snap) {
    if (!snap) return;
    NSString *path = BMTestRecipesPath();
    NSFileManager *fm = [NSFileManager defaultManager];
    if (snap.recipesExisted && snap.recipesData) {
        [snap.recipesData writeToFile:path atomically:YES];
    } else {
        [fm removeItemAtPath:path error:nil];
    }
    BMStore *store = [BMStore shared];
    [store.userRecipes removeAllObjects];
    [store loadUserRecipes];

    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d removeObjectForKey:@"bm.guidedHints"];
    [d removeObjectForKey:@"bm.reducedMotion"];
    [d removeObjectForKey:@"bm.sound"];
    [d removeObjectForKey:@"bm.imperial"];
    store.guidedHints = snap.guidedHints;
    store.reducedMotion = snap.reducedMotion;
    store.soundEnabled = snap.soundEnabled;
    store.imperialUnits = snap.imperialUnits;
}

#pragma mark - Root helper

BMRootViewController *BMTestMakeRoot(BOOL screenshotMode) {
    BMRootViewController *root = [[BMRootViewController alloc] initWithScreenshotMode:screenshotMode];
    NSTimer *timer = [root valueForKey:@"timer"];
    [timer invalidate];
    [root setValue:nil forKey:@"timer"];
    return root;
}
