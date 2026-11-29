#import "BMSimulationGuideWindowController.h"
#import "BMTheme.h"
#import "BMUIKit.h"

static const CGFloat BMGuideW = 860.0;
static const CGFloat BMGuideH = 560.0;
static const CGFloat BMGuideMinW = 640.0;
static const CGFloat BMGuideMinH = 420.0;

static const CGFloat kGuideStepW = 56.0;
static const CGFloat kGuideActionW = 250.0;
static const CGFloat kGuideMinRowH = 36.0;
static const CGFloat kGuideCellPad = 9.0;

#pragma mark - Cell view

/// Flipped so wrapped multi-line cells anchor to the top of the row.
@interface BMGuideCellView : NSTableCellView
@end

@implementation BMGuideCellView
- (BOOL)isFlipped { return YES; }
@end

#pragma mark - Row view

/// Alternating striping plus a hairline under every row so the table reads
/// as a real table.
@interface BMGuideRowView : NSTableRowView
@property (nonatomic, assign) NSInteger itemIndex;
@end

@implementation BMGuideRowView

- (void)drawBackgroundInRect:(NSRect)dirtyRect {
    [super drawBackgroundInRect:dirtyRect];
    NSRect bounds = self.bounds;
    if (self.itemIndex >= 0 && (self.itemIndex % 2) == 1) {
        [[BMTheme colorWithHex:@"12161C"] setFill];
        NSBezierPath *stripe = [NSBezierPath bezierPathWithRect:bounds];
        [stripe fill];
    }
    NSRect hair = NSMakeRect(bounds.origin.x, NSMaxY(bounds) - 1, bounds.size.width, 1);
    [[[BMTheme hairline] colorWithAlphaComponent:0.55] setFill];
    NSBezierPath *hairRect = [NSBezierPath bezierPathWithRect:hair];
    [hairRect fill];
}

@end

#pragma mark - Controller

@interface BMSimulationGuideWindowController ()
@property (nonatomic, strong, readwrite) NSTableView *guideTable;
@property (nonatomic, copy, readwrite) NSArray<NSDictionary<NSString *, id> *> *steps;
@end

@implementation BMSimulationGuideWindowController

+ (NSArray<NSDictionary<NSString *, id> *> *)defaultSteps {
    return @[
        @{@"step": @1,
          @"action": @"Power up",
          @"detail": @"Press the POWER key (⌘P) and switch the vacuum pump on, then wait for the chuck to pass 20 inHg."},
        @{@"step": @2,
          @"action": @"Load a die",
          @"detail": @"Pick a sample from the left rail and load it onto the stage; the stage heats to the recipe setpoint, so wait for READY."},
        @{@"step": @3,
          @"action": @"Bond",
          @"detail": @"Hold Space (or the HOLD TO BOND lever) to place the chip bond, release, then hold again over the line pad. Stitch patterns add intermediate bonds."},
        @{@"step": @4,
          @"action": @"Tune and inspect",
          @"detail": @"Wedge force, ultrasonic power, time and stage temperature all shift bond quality and damage. Inspect in the Inspection tab — pull tests and 4-wire resistance are destructive."},
        @{@"step": @5,
          @"action": @"Run the cryostat experiment",
          @"detail": @"Once every net is closed, no faults are active and yield is ≥ 90%, cool a superconducting die in the Cryostat and run the light–matter experiment."},
        @{@"step": @6,
          @"action": @"Freeform practice",
          @"detail": @"Pick FF-01 to place your own contacts anywhere on a blank die (P to place, R to remove), bond them with the same hold-to-bond sequence, and remove contacts to rework."},
    ];
}

+ (instancetype)sharedController {
    static BMSimulationGuideWindowController *controller = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        controller = [[BMSimulationGuideWindowController alloc] init];
    });
    return controller;
}

+ (void)showGuideWindow {
    [[self sharedController] showWindow:nil];
    BMPresentUtilityWindow([self sharedController].window);
}

- (instancetype)init {
    NSRect frame = NSMakeRect(0, 0, BMGuideW, BMGuideH);
    NSWindowStyleMask mask = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                            NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable;
    NSWindow *w = [[NSWindow alloc] initWithContentRect:frame styleMask:mask backing:NSBackingStoreBuffered defer:NO];
    w.title = @"Simulation Guide";
    w.releasedWhenClosed = NO;
    w.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    w.backgroundColor = [BMTheme colorWithHex:@"0D1014"];
    w.contentMinSize = NSMakeSize(BMGuideMinW, BMGuideMinH);
    w.minSize = [w frameRectForContentRect:NSMakeRect(0, 0, BMGuideMinW, BMGuideMinH)].size;
    self = [super initWithWindow:w];
    if (self) {
        _steps = [[self class] defaultSteps];
        [self buildContent];
        [w center];
        [w setFrameAutosaveName:@"BMSimulationGuideWindow"];
    }
    return self;
}

- (void)buildContent {
    NSWindow *w = self.window;
    NSRect bounds = NSMakeRect(0, 0, BMGuideW, BMGuideH);
    BMFlippedView *root = [[BMFlippedView alloc] initWithFrame:bounds];
    root.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    root.wantsLayer = YES;
    root.layer.backgroundColor = [BMTheme colorWithHex:@"0D1014"].CGColor;
    w.contentView = root;

    // Intro line plus Done button along the top strip.
    NSTextField *intro = [[NSTextField alloc] initWithFrame:NSMakeRect(20, 14, bounds.size.width - 136, 34)];
    intro.autoresizingMask = NSViewWidthSizable;
    intro.stringValue = @"The Bonding Machine simulates a 62.5 kHz ultrasonic wedge bonder for aluminium and gold wire on superconducting, III–V, silicon, calibration and freeform practice dies.";
    intro.font = [BMTheme textFont:12 weight:NSFontWeightRegular];
    intro.textColor = [BMTheme textDim];
    intro.bezeled = NO;
    intro.drawsBackground = NO;
    intro.editable = NO;
    intro.selectable = NO;
    intro.usesSingleLineMode = NO;
    intro.lineBreakMode = NSLineBreakByWordWrapping;
    intro.maximumNumberOfLines = 2;
    intro.cell.wraps = YES;
    [root addSubview:intro];

    NSButton *done = [[NSButton alloc] initWithFrame:NSMakeRect(bounds.size.width - 96, 16, 76, 26)];
    done.autoresizingMask = NSViewMinXMargin;
    done.title = @"Done";
    done.bezelStyle = NSBezelStyleRounded;
    done.keyEquivalent = @"\r";
    done.target = self;
    done.action = @selector(closeGuide:);
    [done setAccessibilityIdentifier:@"guide.done"];
    [root addSubview:done];

    // Table.
    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(20, 60, bounds.size.width - 40, bounds.size.height - 60 - 40)];
    scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    scroll.borderType = NSNoBorder;
    scroll.hasVerticalScroller = YES;
    scroll.drawsBackground = NO;
    [root addSubview:scroll];

    NSTableView *table = [[NSTableView alloc] initWithFrame:scroll.bounds];
    self.guideTable = table;
    table.dataSource = self;
    table.delegate = self;
    table.rowSizeStyle = NSTableViewRowSizeStyleCustom;
    table.selectionHighlightStyle = NSTableViewSelectionHighlightStyleNone;
    table.allowsEmptySelection = YES;
    table.allowsMultipleSelection = NO;
    table.usesAlternatingRowBackgroundColors = NO;
    table.backgroundColor = [NSColor clearColor];
    table.gridStyleMask = NSTableViewGridNone;
    // Tighter than the system default (17pt) so three columns fit the pane.
    table.intercellSpacing = NSMakeSize(4, 0);
    [table setAccessibilityIdentifier:@"guide.table"];

    NSTableColumn *step = [[NSTableColumn alloc] initWithIdentifier:@"step"];
    step.title = @"Step";
    step.width = kGuideStepW;
    step.minWidth = 44;
    step.maxWidth = 90;
    step.resizingMask = NSTableColumnUserResizingMask;
    [table addTableColumn:step];

    NSTableColumn *action = [[NSTableColumn alloc] initWithIdentifier:@"action"];
    action.title = @"Action";
    action.width = kGuideActionW;
    action.minWidth = 160;
    action.maxWidth = 420;
    action.resizingMask = NSTableColumnUserResizingMask;
    [table addTableColumn:action];

    NSTableColumn *detail = [[NSTableColumn alloc] initWithIdentifier:@"detail"];
    detail.title = @"What happens";
    // Fill whatever the scroll pane has left after the fixed columns and
    // the four inter-column gaps.
    detail.width = MAX(240, scroll.contentSize.width - kGuideStepW - kGuideActionW - 5 * 4);
    detail.minWidth = 220;
    detail.resizingMask = NSTableColumnAutoresizingMask;
    [table addTableColumn:detail];
    [scroll setDocumentView:table];
    // Force a fresh row-height pass now that every column exists; the very
    // first delegate queries ran before the columns were added.
    [table reloadData];

    // Footer note along the bottom.
    NSTextField *footer = [[NSTextField alloc] initWithFrame:NSMakeRect(20, bounds.size.height - 26, bounds.size.width - 140, 16)];
    footer.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
    footer.stringValue = @"Open Help (⌘?) for the full guide. All physics, samples and logs are generated locally for demonstration and teaching — no hardware is controlled.";
    footer.font = [BMTheme textFont:11 weight:NSFontWeightRegular];
    footer.textColor = [BMTheme textDim];
    footer.bezeled = NO;
    footer.drawsBackground = NO;
    footer.editable = NO;
    footer.selectable = NO;
    [root addSubview:footer];
}

- (NSArray<NSDictionary<NSString *, id> *> *)rowsForDisplay {
    return self.steps;
}

#pragma mark - Row metrics

- (CGFloat)wrappedHeight:(NSString *)text font:(NSFont *)font width:(CGFloat)width {
    if (text.length == 0 || width <= 0) return 0;
    NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
    ps.lineBreakMode = NSLineBreakByWordWrapping;
    CGRect r = [text boundingRectWithSize:NSMakeSize(width, CGFLOAT_MAX)
                                  options:NSStringDrawingUsesLineFragmentOrigin
                                  attributes:@{NSFontAttributeName: font, NSParagraphStyleAttributeName: ps}];
    return ceil(r.size.height);
}

- (CGFloat)tableView:(NSTableView *)tableView heightOfRow:(NSInteger)row {
    NSDictionary *model = self.steps[(NSUInteger)row];
    NSFont *actionFont = [BMTheme textFont:12.5 weight:NSFontWeightMedium];
    NSFont *detailFont = [BMTheme textFont:12 weight:NSFontWeightRegular];
    // Resolve widths from the table so this stays correct even when the
    // delegate is queried before the columns finish laying out.
    CGFloat actionW = MAX(80, [tableView tableColumnWithIdentifier:@"action"].width - 2 * kGuideCellPad);
    CGFloat detailW = MAX(80, [tableView tableColumnWithIdentifier:@"detail"].width - 2 * kGuideCellPad);
    CGFloat content = MAX([self wrappedHeight:model[@"action"] font:actionFont width:actionW],
                          [self wrappedHeight:model[@"detail"] font:detailFont width:detailW]);
    return MAX(kGuideMinRowH, content + 2 * kGuideCellPad);
}

#pragma mark - NSTableViewDataSource / Delegate

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
    return (NSInteger)self.steps.count;
}

- (BOOL)tableView:(NSTableView *)tableView shouldSelectRow:(NSInteger)row {
    return YES;
}

- (NSTableRowView *)tableView:(NSTableView *)tableView rowViewForRow:(NSInteger)row {
    static NSString * const itemID = @"BMGuideItemRow";
    BMGuideRowView *rowView = [tableView makeViewWithIdentifier:itemID owner:self];
    if (!rowView) {
        rowView = [[BMGuideRowView alloc] initWithFrame:NSZeroRect];
        rowView.identifier = itemID;
    }
    rowView.itemIndex = row;
    return rowView;
}

- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row {
    NSDictionary *model = self.steps[(NSUInteger)row];

    if ([tableColumn.identifier isEqualToString:@"step"]) {
        static NSString * const stepID = @"BMGuideStepCell";
        BMGuideCellView *cell = [tableView makeViewWithIdentifier:stepID owner:self];
        if (!cell) {
            cell = [[BMGuideCellView alloc] initWithFrame:NSMakeRect(0, 0, kGuideStepW, kGuideMinRowH)];
            cell.identifier = stepID;
            NSTextField *tf = [NSTextField labelWithString:@""];
            tf.alignment = NSTextAlignmentCenter;
            tf.lineBreakMode = NSLineBreakByClipping;
            tf.translatesAutoresizingMaskIntoConstraints = NO;
            [cell addSubview:tf];
            cell.textField = tf;
            // Center the number in the column; constraints keep it correct
            // when the table resizes the cell.
            [NSLayoutConstraint activateConstraints:@[
                [tf.centerXAnchor constraintEqualToAnchor:cell.centerXAnchor],
                [tf.centerYAnchor constraintEqualToAnchor:cell.centerYAnchor],
                [tf.leadingAnchor constraintGreaterThanOrEqualToAnchor:cell.leadingAnchor constant:2],
                [tf.trailingAnchor constraintLessThanOrEqualToAnchor:cell.trailingAnchor constant:-2],
            ]];
        }
        cell.textField.stringValue = [NSString stringWithFormat:@"%@", model[@"step"] ?: @0];
        cell.textField.font = [BMTheme monoFont:13 weight:NSFontWeightSemibold];
        cell.textField.textColor = [BMTheme amber];
        [cell setAccessibilityIdentifier:[NSString stringWithFormat:@"guide.step.%ld", (long)row]];
        return cell;
    }

    BOOL isAction = [tableColumn.identifier isEqualToString:@"action"];
    static NSString * const actionID = @"BMGuideActionCell";
    static NSString * const detailID = @"BMGuideDetailCell";
    NSString *cellID = isAction ? actionID : detailID;
    BMGuideCellView *cell = [tableView makeViewWithIdentifier:cellID owner:self];
    if (!cell) {
        cell = [[BMGuideCellView alloc] initWithFrame:NSMakeRect(0, 0, 300, kGuideMinRowH)];
        cell.identifier = cellID;
        NSTextField *tf = [NSTextField labelWithString:@""];
        tf.usesSingleLineMode = NO;
        tf.lineBreakMode = NSLineBreakByWordWrapping;
        tf.maximumNumberOfLines = 0;
        tf.cell.wraps = YES;
        tf.translatesAutoresizingMaskIntoConstraints = NO;
        [cell addSubview:tf];
        cell.textField = tf;
        // Pin to the cell edges so the wrapped text always matches the
        // column width, even when the table resizes the cell later.
        [NSLayoutConstraint activateConstraints:@[
            [tf.leadingAnchor constraintEqualToAnchor:cell.leadingAnchor constant:kGuideCellPad],
            [tf.trailingAnchor constraintEqualToAnchor:cell.trailingAnchor constant:-kGuideCellPad],
            [tf.topAnchor constraintEqualToAnchor:cell.topAnchor constant:kGuideCellPad],
        ]];
    }
    cell.textField.stringValue = model[isAction ? @"action" : @"detail"] ?: @"";
    cell.textField.font = isAction ? [BMTheme textFont:12.5 weight:NSFontWeightMedium]
                                   : [BMTheme textFont:12 weight:NSFontWeightRegular];
    cell.textField.textColor = isAction ? [BMTheme text] : [BMTheme textDim];
    [cell setAccessibilityIdentifier:[NSString stringWithFormat:@"%@.%ld", isAction ? @"guide.action" : @"guide.detail", (long)row]];
    return cell;
}

- (void)closeGuide:(id)sender {
    [self.window orderOut:nil];
}

@end