#import "BMScreenshotExporter.h"
#import "BMRootViewController.h"
#import "BMModel.h"

@interface BMScreenshotExporter ()
@property (nonatomic, weak) BMRootViewController *root;
@property (nonatomic, weak) NSWindow *window;
@end

@implementation BMScreenshotExporter

- (instancetype)initWithRoot:(BMRootViewController *)root window:(NSWindow *)window {
    self = [super init];
    if (self) {
        _root = root;
        _window = window;
    }
    return self;
}

- (void)settleFor:(NSTimeInterval)seconds {
    NSDate *until = [NSDate dateWithTimeIntervalSinceNow:seconds];
    while ([until timeIntervalSinceNow] > 0) {
        [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
        [[NSRunLoop mainRunLoop] runMode:NSModalPanelRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    }
}

- (void)prepareBaseScene {
    BMRootViewController *root = self.root;
    if (root.focusMode) [root toggleFocusMode];
    root.logVisible = YES;
    [self.window makeFirstResponder:root.view];
}

- (void)runWithDirectory:(NSString *)directory completion:(void (^)(BOOL ok, NSArray<NSString *> *paths))completion {
    BMRootViewController *root = self.root;
    NSWindow *window = self.window;
    if (!root || !window) {
        if (completion) completion(NO, @[]);
        return;
    }
    NSError *err = nil;
    [[NSFileManager defaultManager] createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:&err];
    if (err) {
        NSLog(@"Screenshot exporter: cannot create directory %@: %@", directory, err);
        if (completion) completion(NO, @[]);
        return;
    }

    [window setContentSize:NSMakeSize(1440, 900)];
    [window setFrame:NSMakeRect(40, 40, 1440, 900) display:YES];
    [window.contentView layoutSubtreeIfNeeded];
    [window displayIfNeeded];
    [self settleFor:0.35];

    NSMutableArray<NSString *> *written = [NSMutableArray array];
    NSArray<NSString *> *names = @[@"01-machine", @"02-bonder", @"03-focus", @"04-inspection", @"05-cryostat", @"06-recipes"];
    BOOL allOK = YES;

    for (NSInteger scene = 0; scene < (NSInteger)names.count; scene++) {
        @autoreleasepool {
            BMSimulationEngine *engine = root.engine;
            [self prepareBaseScene];

            if (scene == 0) {
                // Machine workspace · SQ-01 demo lot, idle and nominal.
                [root replaceSessionForScreenshot:[BMSampleLibrary demoSession]];
                [root setSelectedTab:0 animated:NO];
                [root refreshAll];
                [window.contentView layoutSubtreeIfNeeded];
                [window displayIfNeeded];
                [self settleFor:0.15];
                [root prepareMachineSnapshotForExport];
                [window.contentView layoutSubtreeIfNeeded];
                [window displayIfNeeded];
                [self settleFor:0.45];
            } else if (scene == 1) {
                // Bonder hero · SQ-01, nine of twelve nets closed.
                [root replaceSessionForScreenshot:[BMSampleLibrary demoSession]];
                [root setSelectedTab:1 animated:NO];
                [root refreshAll];
                [self settleFor:0.3];
            } else if (scene == 2) {
                // Focus mode · second bond on net 10 frozen mid-scrub.
                [root replaceSessionForScreenshot:[BMSampleLibrary demoSession]];
                [root setSelectedTab:1 animated:NO];
                [engine prepareFocusScene];
                [root refreshAll];
                if (!root.focusMode) [root toggleFocusMode];
                [root refreshAll];
                [self settleFor:0.35];
            } else if (scene == 3) {
                // Inspection · all nets closed, bond 0 pull-tested.
                [root replaceSessionForScreenshot:[BMSampleLibrary inspectionSession]];
                [root setSelectedTab:2 animated:NO];
                [root refreshAll];
                [root inspectionSelectBondAtIndex:0];
                [root refreshAll];
                [self settleFor:0.3];
            } else if (scene == 4) {
                // Cryostat · MK-02, 100 mK, R(T) and photoresponse recorded.
                [root replaceSessionForScreenshot:[BMSampleLibrary cryostatSession]];
                [root setSelectedTab:3 animated:NO];
                [root refreshAll];
                [engine prepareCryostatDemo];
                [root refreshAll];
                [self settleFor:0.35];
            } else {
                // Recipes · SQ-01 with AL-25-SC selected.
                [root replaceSessionForScreenshot:[BMSampleLibrary demoSession]];
                [root setSelectedTab:4 animated:NO];
                [root refreshAll];
                [root recipesSelectRecipeWithIdentifier:@"AL-25-SC"];
                [root refreshAll];
                [self settleFor:0.3];
            }

            [window.contentView layoutSubtreeIfNeeded];
            [window displayIfNeeded];
            [root refreshAll];
            [self settleFor:0.12];

            NSView *content = window.contentView;
            NSRect bounds = content.bounds;
            const CGFloat scale = 2.0;
            NSInteger pw = (NSInteger)llround(NSWidth(bounds) * scale);
            NSInteger ph = (NSInteger)llround(NSHeight(bounds) * scale);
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
            rep.size = bounds.size;
            [content cacheDisplayInRect:bounds toBitmapImageRep:rep];
            NSData *png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
            NSString *path = [directory stringByAppendingPathComponent:[names[(NSUInteger)scene] stringByAppendingString:@".png"]];
            BOOL ok = png != nil && [png writeToFile:path atomically:YES];
            if (ok) {
                [written addObject:path];
                fprintf(stdout, "wrote %s (%ld×%ld)\n", path.UTF8String, (long)pw, (long)ph);
            } else {
                allOK = NO;
                fprintf(stderr, "failed to write %s\n", path.UTF8String);
            }
            fflush(stdout);
        }
    }

    // Leave a clean demo state behind for any subsequent inspection.
    [root replaceSessionForScreenshot:[BMSampleLibrary demoSession]];
    [root setSelectedTab:1 animated:NO];
    [root refreshAll];

    if (completion) completion(allOK, written);
}

@end
