#import "BMShortcutsWindowController.h"
#import "BMTheme.h"
#import "BMUIKit.h"

static const CGFloat BMShortcutsW = 720.0;
static const CGFloat BMShortcutsH = 560.0;
static const CGFloat BMShortcutsMinW = 560.0;
static const CGFloat BMShortcutsMinH = 380.0;

static const CGFloat kSectionRowH = 30.0;
static const CGFloat kItemRowH = 28.0;

#pragma mark - Row view

/// Draws the section background, the alternating item striping, and the
/// hairline under every row so the table reads as a real table.
@interface BMShortcutsRowView : NSTableRowView
@property (nonatomic, assign) BOOL isSection;
@property (nonatomic, assign) NSInteger itemIndex; // -1 for section rows
/// Section titles are drawn by the row so they span both columns.
@property (nonatomic, copy, nullable) NSString *sectionTitle;
@end

@implementation BMShortcutsRowView

- (void)drawBackgroundInRect:(NSRect)dirtyRect {
    NSRect bounds = self.bounds;
    if (self.isSection) {
        [[BMTheme colorWithHex:@"151A21"] setFill];
        NSBezierPath *clip = [NSBezierPath bezierPathWithRect:bounds];
        [clip fill];
        NSRect hair = NSMakeRect(bounds.origin.x, NSMaxY(bounds) - 1, bounds.size.width, 1);
        [[BMTheme hairline] setFill];
        NSBezierPath *hairRect = [NSBezierPath bezierPathWithRect:hair];
        [hairRect fill];
        return;
    }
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

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    if (self.sectionTitle.length == 0) return;
    NSFont *font = [BMTheme displayFont:11.5 weight:NSFontWeightBold];
    NSAttributedString *title = [[NSAttributedString alloc]
        initWithString:self.sectionTitle
            attributes:@{NSFontAttributeName: font,
                         NSForegroundColorAttributeName: [BMTheme amber]}];
    CGFloat lineH = font.ascender - font.descender;
    NSRect titleRect = NSMakeRect(14, round((NSHeight(self.bounds) - lineH) / 2.0),
                                  NSWidth(self.bounds) - 28, lineH);
    [title drawInRect:titleRect];
}

@end

#pragma mark - Controller

@interface BMShortcutsWindowController ()
@property (nonatomic, strong, readwrite) NSTableView *shortcutsTable;
@property (nonatomic, copy, readwrite) NSArray<NSDictionary<NSString *, id> *> *sections;
@end

@implementation BMShortcutsWindowController

+ (NSArray<NSDictionary<NSString *, id> *> *)defaultSections {
    return @[
        @{@"title": @"Bonding",
          @"rows": @[
              @[@"Space", @"Hold to bond (Bonder tab or Focus Mode); hold on the HOLD TO BOND lever"],
              @[@"Esc", @"Abort a bond; otherwise exit Focus Mode, or return the freeform tool to Select first"],
              @[@"F", @"Toggle Focus Mode on the Bonder tab"],
          ]},
        @{@"title": @"Freeform chip (FF-01)",
          @"rows": @[
              @[@"P", @"Place tool"],
              @[@"R", @"Remove tool"],
              @[@"V", @"Select tool"],
              @[@"Delete", @"Remove the active contact (Backspace also works)"],
          ]},
        @{@"title": @"Workspaces and view",
          @"rows": @[
              @[@"⌘1", @"Machine"],
              @[@"⌘2", @"Bonder"],
              @[@"⌘3", @"Inspection"],
              @[@"⌘4", @"Cryostat"],
              @[@"⌘5", @"Recipes"],
              @[@"⌘⇧F", @"Focus Mode"],
              @[@"⌘L", @"Show or hide the run log"],
          ]},
        @{@"title": @"Machine",
          @"rows": @[
              @[@"⌘P", @"Power key"],
              @[@"⌘⇧V", @"Vacuum pump"],
              @[@"⌘⇧H", @"Stage heater"],
              @[@"⌘U", @"Ultrasonic test"],
              @[@"⌘.", @"Emergency stop"],
              @[@"⌘⇧K", @"Clear fault"],
          ]},
        @{@"title": @"Session and files",
          @"rows": @[
              @[@"⌘N", @"New session"],
              @[@"⌘⇧D", @"Load demo lot"],
              @[@"⌘E", @"Export bond log as CSV"],
              @[@"⌘,", @"Preferences"],
              @[@"⌘?", @"Open the help window"],
          ]},
        @{@"title": @"Microscope",
          @"rows": @[
              @[@"Drag", @"Pan an empty area"],
              @[@"Scroll", @"Zoom 28×–120× (pinch also works)"],
              @[@"+ / -", @"Step zoom"],
              @[@"0", @"Reset view (double-click also works)"],
              @[@"Click", @"Select a pad's net"],
          ]},
    ];
}

+ (instancetype)sharedController {
    static BMShortcutsWindowController *controller = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        controller = [[BMShortcutsWindowController alloc] init];
    });
    return controller;
}

+ (void)showShortcutsWindow {
    [[self sharedController] showWindow:nil];
    BMPresentUtilityWindow([self sharedController].window);
}

- (instancetype)init {
    NSRect frame = NSMakeRect(0, 0, BMShortcutsW, BMShortcutsH);
    NSWindowStyleMask mask = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                            NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable;
    NSWindow *w = [[NSWindow alloc] initWithContentRect:frame styleMask:mask backing:NSBackingStoreBuffered defer:NO];
    w.title = @"Keyboard Shortcuts";
    w.releasedWhenClosed = NO;
    w.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    w.backgroundColor = [BMTheme colorWithHex:@"0D1014"];
    w.contentMinSize = NSMakeSize(BMShortcutsMinW, BMShortcutsMinH);
    w.minSize = [w frameRectForContentRect:NSMakeRect(0, 0, BMShortcutsMinW, BMShortcutsMinH)].size;
    self = [super initWithWindow:w];
    if (self) {
        _sections = [[self class] defaultSections];
        [self buildContent];
        [w center];
        [w setFrameAutosaveName:@"BMShortcutsWindow"];
    }
    return self;
}

- (void)buildContent {
    NSWindow *w = self.window;
    NSRect bounds = NSMakeRect(0, 0, BMShortcutsW, BMShortcutsH);
    BMFlippedView *root = [[BMFlippedView alloc] initWithFrame:bounds];
    root.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    root.wantsLayer = YES;
    root.layer.backgroundColor = [BMTheme colorWithHex:@"0D1014"].CGColor;
    w.contentView = root;

    // Table.
    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(20, 58, bounds.size.width - 40, bounds.size.height - 80)];
    scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    scroll.borderType = NSNoBorder;
    scroll.hasVerticalScroller = YES;
    scroll.drawsBackground = NO;
    [root addSubview:scroll];

    NSTableView *table = [[NSTableView alloc] initWithFrame:scroll.bounds];
    self.shortcutsTable = table;
    table.dataSource = self;
    table.delegate = self;
    table.rowSizeStyle = NSTableViewRowSizeStyleCustom;
    table.selectionHighlightStyle = NSTableViewSelectionHighlightStyleNone;
    table.allowsEmptySelection = YES;
    table.allowsMultipleSelection = NO;
    table.usesAlternatingRowBackgroundColors = NO;
    table.backgroundColor = [NSColor clearColor];
    table.gridStyleMask = NSTableViewGridNone;
    [table setAccessibilityIdentifier:@"shortcuts.table"];

    NSTableColumn *keys = [[NSTableColumn alloc] initWithIdentifier:@"keys"];
    keys.title = @"Keys";
    keys.width = 120;
    keys.minWidth = 96;
    keys.maxWidth = 220;
    keys.resizingMask = NSTableColumnUserResizingMask;
    [table addTableColumn:keys];

    NSTableColumn *action = [[NSTableColumn alloc] initWithIdentifier:@"action"];
    action.title = @"Action";
    action.width = bounds.size.width - 40 - 120 - 18;
    action.minWidth = 200;
    action.resizingMask = NSTableColumnAutoresizingMask;
    [table addTableColumn:action];
    [scroll setDocumentView:table];

    // Bottom bar with Done button.
    NSButton *done = [[NSButton alloc] initWithFrame:NSMakeRect(bounds.size.width - 96, 14, 76, 26)];
    done.autoresizingMask = NSViewMinXMargin;
    done.title = @"Done";
    done.bezelStyle = NSBezelStyleRounded;
    done.keyEquivalent = @"\r";
    done.target = self;
    done.action = @selector(closeShortcuts:);
    [done setAccessibilityIdentifier:@"shortcuts.done"];
    [root addSubview:done];

    NSTextField *hint = [[NSTextField alloc] initWithFrame:NSMakeRect(20, 18, bounds.size.width - 140, 18)];
    hint.autoresizingMask = NSViewWidthSizable;
    hint.stringValue = @"Shortcuts work whenever the Bonding Machine window is focused.";
    hint.font = [BMTheme textFont:11 weight:NSFontWeightRegular];
    hint.textColor = [BMTheme textDim];
    hint.bezeled = NO;
    hint.drawsBackground = NO;
    hint.editable = NO;
    hint.selectable = NO;
    [root addSubview:hint];
}

- (NSArray<NSDictionary<NSString *, id> *> *)rowsForDisplay {
    NSMutableArray<NSDictionary *> *rows = [NSMutableArray array];
    for (NSDictionary *section in self.sections) {
        [rows addObject:@{@"section": section[@"title"] ?: @""}];
        for (NSArray *item in section[@"rows"]) {
            [rows addObject:@{@"keys": item[0] ?: @"", @"action": item.count > 1 ? item[1] : @""}];
        }
    }
    return rows;
}

#pragma mark - NSTableViewDataSource / Delegate

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
    return (NSInteger)[self rowsForDisplay].count;
}

- (BOOL)tableView:(NSTableView *)tableView shouldSelectRow:(NSInteger)row {
    NSDictionary *rowModel = [self rowsForDisplay][(NSUInteger)row];
    return rowModel[@"section"] == nil; // Section headers are not selectable.
}

- (NSTableRowView *)tableView:(NSTableView *)tableView rowViewForRow:(NSInteger)row {
    static NSString * const sectionID = @"BMShortcutsSectionRow";
    static NSString * const itemID = @"BMShortcutsItemRow";
    NSDictionary *rowModel = [self rowsForDisplay][(NSUInteger)row];
    BOOL section = rowModel[@"section"] != nil;
    NSString *identifier = section ? sectionID : itemID;
    BMShortcutsRowView *rowView = [tableView makeViewWithIdentifier:identifier owner:self];
    if (!rowView) {
        rowView = [[BMShortcutsRowView alloc] initWithFrame:NSZeroRect];
        rowView.identifier = identifier;
    }
    rowView.isSection = section;
    rowView.itemIndex = section ? -1 : row;
    rowView.sectionTitle = section ? rowModel[@"section"] : nil;
    return rowView;
}

- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row {
    static NSString * const keysID = @"BMShortcutsKeysCell";
    static NSString * const actionID = @"BMShortcutsActionCell";

    NSDictionary *rowModel = [self rowsForDisplay][(NSUInteger)row];
    if (rowModel[@"section"] != nil) {
        // Section titles are drawn by the row view so they span both columns.
        NSTableCellView *blank = [tableView makeViewWithIdentifier:@"BMShortcutsBlankCell" owner:self];
        if (!blank) {
            blank = [[NSTableCellView alloc] initWithFrame:NSZeroRect];
            blank.identifier = @"BMShortcutsBlankCell";
        }
        return blank;
    }

    if ([tableColumn.identifier isEqualToString:@"keys"]) {
        NSTableCellView *cell = [tableView makeViewWithIdentifier:keysID owner:self];
        if (!cell) {
            cell = [[NSTableCellView alloc] initWithFrame:NSMakeRect(0, 0, 120, kItemRowH)];
            cell.identifier = keysID;
            NSTextField *tf = [NSTextField labelWithString:@""];
            tf.frame = NSMakeRect(14, 6, 96, 16);
            tf.autoresizingMask = NSViewWidthSizable;
            tf.lineBreakMode = NSLineBreakByTruncatingTail;
            [cell addSubview:tf];
            cell.textField = tf;
        }
        cell.textField.stringValue = rowModel[@"keys"];
        cell.textField.font = [BMTheme monoFont:12 weight:NSFontWeightSemibold];
        cell.textField.textColor = [BMTheme amber];
        [cell setAccessibilityIdentifier:[NSString stringWithFormat:@"shortcuts.keys.%ld", (long)row]];
        return cell;
    }

    NSTableCellView *cell = [tableView makeViewWithIdentifier:actionID owner:self];
    if (!cell) {
        cell = [[NSTableCellView alloc] initWithFrame:NSMakeRect(0, 0, 400, kItemRowH)];
        cell.identifier = actionID;
        NSTextField *tf = [NSTextField labelWithString:@""];
        tf.frame = NSMakeRect(14, 6, 380, 16);
        tf.autoresizingMask = NSViewWidthSizable;
        tf.lineBreakMode = NSLineBreakByTruncatingTail;
        [cell addSubview:tf];
        cell.textField = tf;
    }
    cell.textField.stringValue = rowModel[@"action"];
    cell.textField.font = [BMTheme textFont:12.5 weight:NSFontWeightRegular];
    cell.textField.textColor = [BMTheme text];
    [cell setAccessibilityIdentifier:[NSString stringWithFormat:@"shortcuts.action.%ld", (long)row]];
    return cell;
}

- (CGFloat)tableView:(NSTableView *)tableView heightOfRow:(NSInteger)row {
    NSDictionary *rowModel = [self rowsForDisplay][(NSUInteger)row];
    return rowModel[@"section"] != nil ? kSectionRowH : kItemRowH;
}

- (void)closeShortcuts:(id)sender {
    [self.window orderOut:nil];
}

@end