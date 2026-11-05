#import "BMHelpWindowController.h"
#import "BMTheme.h"
#import "BMUIKit.h"

static const CGFloat BMHelpW = 860.0;
static const CGFloat BMHelpH = 620.0;
static const CGFloat BMHelpSidebarW = 226.0;
static const CGFloat BMHelpHeaderH = 62.0;
static const CGFloat BMHelpMinW = 680.0;
static const CGFloat BMHelpMinH = 440.0;

#pragma mark - Image attachment

/// Draws an illustration with rounded corners, a hairline border and a caption line.
@interface BMHelpImageCell : NSTextAttachmentCell
@property (nonatomic, strong) NSImage *picture;
@property (nonatomic, copy) NSString *caption;
@property (nonatomic, assign) NSSize pictureSize;
@end

@implementation BMHelpImageCell
- (NSSize)cellSize {
    return NSMakeSize(self.pictureSize.width, self.pictureSize.height + 30.0);
}

- (void)drawWithFrame:(NSRect)cellFrame inView:(NSView *)controlView {
    NSRect imgRect = NSMakeRect(cellFrame.origin.x, cellFrame.origin.y, self.pictureSize.width, self.pictureSize.height);
    NSBezierPath *clip = [NSBezierPath bezierPathWithRoundedRect:imgRect xRadius:9 yRadius:9];
    [NSGraphicsContext saveGraphicsState];
    [clip addClip];
    [self.picture drawInRect:imgRect fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1.0
               respectFlipped:YES hints:@{NSImageHintInterpolation: @(NSImageInterpolationHigh)}];
    [NSGraphicsContext restoreGraphicsState];
    [[BMTheme hairline] setStroke];
    NSBezierPath *border = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(imgRect, 0.5, 0.5) xRadius:9 yRadius:9];
    border.lineWidth = 1.0;
    [border stroke];

    if (self.caption.length == 0) return;
    BOOL flipped = controlView ? controlView.isFlipped : YES;
    CGFloat captionY = flipped ? (NSMaxY(imgRect) + 8.0) : (NSMinY(cellFrame) + 8.0);
    NSDictionary *tagAttrs = @{NSFontAttributeName: [BMTheme labelFont:7.5],
                               NSForegroundColorAttributeName: [BMTheme amber],
                               NSKernAttributeName: @(0.9)};
    NSString *tag = @"FIGURE  ";
    [tag drawAtPoint:NSMakePoint(NSMinX(imgRect) + 2.0, captionY + 1.0) withAttributes:tagAttrs];
    CGFloat tagW = [tag sizeWithAttributes:tagAttrs].width;
    NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
    ps.lineBreakMode = NSLineBreakByTruncatingTail;
    NSDictionary *capAttrs = @{NSFontAttributeName: [BMTheme textFont:10.5 weight:NSFontWeightMedium],
                               NSForegroundColorAttributeName: [BMTheme textDim],
                               NSParagraphStyleAttributeName: ps};
    [self.caption drawInRect:NSMakeRect(NSMinX(imgRect) + 2.0 + tagW, captionY, NSWidth(imgRect) - tagW - 4.0, 15.0)
              withAttributes:capAttrs];
}

- (void)drawWithFrame:(NSRect)cellFrame inView:(NSView *)controlView characterIndex:(NSUInteger)charIndex
        layoutManager:(NSLayoutManager *)layoutManager {
    [self drawWithFrame:cellFrame inView:controlView];
}
@end

/// Parses a standalone `![caption](file.png)` line.
static BOOL BMParseImageDirective(NSString *line, NSString **outCaption, NSString **outFile) {
    NSString *t = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (![t hasPrefix:@"!["] || ![t hasSuffix:@")"]) return NO;
    NSRange close = [t rangeOfString:@"]("];
    if (close.location == NSNotFound) return NO;
    NSString *caption = [t substringWithRange:NSMakeRange(2, close.location - 2)];
    NSString *file = [t substringWithRange:NSMakeRange(close.location + 2, t.length - close.location - 3)];
    if (file.length == 0) return NO;
    if (outCaption) *outCaption = caption;
    if (outFile) *outFile = file;
    return YES;
}

/// Parses a `1. text` numbered step line.
static BOOL BMParseNumberedStep(NSString *line, NSInteger *outNumber, NSString **outBody) {
    NSUInteger i = 0, n = line.length;
    while (i < n) {
        unichar c = [line characterAtIndex:i];
        if (c < '0' || c > '9') break;
        i++;
    }
    if (i == 0 || i + 2 >= n) return NO;
    if ([line characterAtIndex:i] != '.' || [line characterAtIndex:i + 1] != ' ') return NO;
    if (outNumber) *outNumber = [[line substringToIndex:i] integerValue];
    if (outBody) *outBody = [line substringFromIndex:i + 2];
    return YES;
}

/// Splits a `| a | b |` markdown table row into trimmed cells.
static NSArray<NSString *> *BMSplitTableRow(NSString *line) {
    NSString *t = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (t.length >= 2 && [t hasPrefix:@"|"]) t = [t substringFromIndex:1];
    if (t.length >= 1 && [t hasSuffix:@"|"]) t = [t substringToIndex:t.length - 1];
    NSMutableArray<NSString *> *cells = [NSMutableArray array];
    for (NSString *raw in [t componentsSeparatedByString:@"|"]) {
        [cells addObject:[raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]];
    }
    return cells;
}

/// A separator row is only dashes, colons, pipes and spaces (and has a dash).
static BOOL BMIsTableRowSeparator(NSString *line) {
    NSString *t = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (t.length == 0 || [t rangeOfString:@"-"].location == NSNotFound) return NO;
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:@"-:| "];
    return [t rangeOfCharacterFromSet:allowed.invertedSet].location == NSNotFound;
}

/// True when the line is part of a pipe table (starts with a pipe and has
/// another pipe or content, excluding separators handled by callers).
static BOOL BMIsTableRow(NSString *line) {
    NSString *t = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    return t.length > 1 && [t hasPrefix:@"|"];
}

#pragma mark - Topic row

@interface BMHelpRowView : NSTableRowView
@end

@implementation BMHelpRowView
- (void)drawSelectionInRect:(NSRect)dirtyRect {
    [[[BMTheme amber] colorWithAlphaComponent:0.14] setFill];
    BMFillRect(self.bounds);
    [[BMTheme amber] setFill];
    BMFillRect(NSMakeRect(0, 0, 3.0, NSHeight(self.bounds)));
}
- (void)drawBackgroundInRect:(NSRect)dirtyRect {
    // The sidebar panel behind the table supplies the background.
}
@end

#pragma mark - Help window controller

@interface BMHelpWindowController () <NSTableViewDataSource, NSTableViewDelegate>
@property (nonatomic, assign, readwrite) NSInteger selectedTopicIndex;
@property (nonatomic, copy, readwrite) NSArray<NSString *> *topicTitles;
@property (nonatomic, strong, readwrite) NSTableView *topicTable;
@property (nonatomic, strong, readwrite) NSTextView *textView;
@property (nonatomic, strong, readwrite) NSTextField *topicTitleLabel;
@property (nonatomic, strong) NSScrollView *topicScroll;
@property (nonatomic, strong) NSScrollView *textScroll;
@property (nonatomic, strong) NSTextField *subtitleLabel;
@end

@implementation BMHelpWindowController

#pragma mark Topics

+ (NSArray<NSDictionary<NSString *, NSString *> *> *)topics {
    static NSArray<NSDictionary<NSString *, NSString *> *> *topics = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        topics = @[
            @{@"title": @"Quick Start", @"markdown":
                  @"# Quick Start\n"
                  @"\n"
                  @"Bonding Machine simulates a manual thermosonic wedge bonder. You set the process recipe, load a die, place two bonds per net by holding the bond lever, inspect the result, and optionally cool a finished superconducting device and run a light–matter experiment.\n"
                  @"\n"
                  @"![The six-step bonding workflow at a glance](help-quickstart.png)\n"
                  @"\n"
                  @"## Step by step: your first bond\n"
                  @"\n"
                  @"1. **Power on.** Press `⌘P` or click the POWER key on the console. The machine runs a short self-test, then goes to STANDBY.\n"
                  @"2. **Pull vacuum.** Press `⌘⇧V` or flip the VACUUM toggle. The pump passes 20 inHg in a couple of seconds; bonding stays interlocked below 20 inHg.\n"
                  @"3. **Load a die.** Pick one of the seven dies in the left rail and press **Load Sample**. Vacuum and heater switch on automatically and the stage heats to the recipe setpoint; wait for READY.\n"
                  @"4. **First bond.** The microscope brackets the active pad in amber. Hold `Space` (or the console's **HOLD TO BOND** lever) to drive the wedge down onto the chip pad.\n"
                  @"5. **Second bond.** Release once descent has passed 0.18 s. The tool indexes to the next pad; hold `Space` again for the line pad. Stitch patterns add one intermediate bond before the line pad.\n"
                  @"6. **Inspect.** Open **Inspection** (`⌘3`) to review grades, pull-test bonds and measure continuity.\n"
                  @"7. **Cool the device (optional).** A finished superconducting die at 90 % yield or better unlocks the **Cryostat** (`⌘4`).\n"
                  @"\n"
                  @"> New here? Press `⌘⇧D` or click **Demo Lot** to load a partially bonded SQ-01 lot and try the workflow straight away.\n"
                  @"\n"
                  @"## What good looks like\n"
                  @"\n"
                  @"Each net needs a first bond on the chip pad, any stitch bonds, and a final bond on the line pad. A net closes when its final bond lands without a fault. Aim for grade A/B bonds, yield at or above 90 %, and no active faults — that combination unlocks the cryostat on superconducting dies.\n"
                  @"\n"
                  @"## Where things are\n"
                  @"\n"
                  @"- **Top bar** switches between Machine, Bonder, Inspection, Cryostat and Recipes, toggles Focus Mode, opens this help (`?`) and shows the operator.\n"
                  @"- **Left rail** lists the dies and session buttons, then shows wire spool, wedge tool life and session yield.\n"
                  @"- **Console** on the right holds every bond parameter, the bond lever, abort and emergency stop.\n"
                  @"- **Status strip** along the bottom shows machine state, live interlocks and guided hints.\n"
            },
            @{@"title": @"Bonder & Microscope", @"markdown":
                  @"# Bonder & Microscope\n"
                  @"\n"
                  @"The Bonder workspace (`⌘2`) pairs the live microscope with the run log below it and the machine console on the right. The numbered pins in the illustration match the steps below.\n"
                  @"\n"
                  @"![Bonder workspace: microscope, wedge, run log and console](help-bonder.png)\n"
                  @"\n"
                  @"## Step by step: bond a net\n"
                  @"\n"
                  @"1. **Power the bonder.** Press `⌘P` or click **POWER**. Wait through the self-test until the status strip reads STANDBY.\n"
                  @"2. **Pull vacuum.** Flip **VACUUM** (`⌘⇧V`) and confirm the gauge passes 20 inHg. Loading a sample also switches the pump on for you.\n"
                  @"3. **Load the die.** Click a die in the left rail and press **Load Sample**. The heater and vacuum come on, the stage climbs to the recipe setpoint, and the status strip turns READY.\n"
                  @"4. **Choose the target pad.** Click any pad of an open net in the microscope — or a cell in the Focus Mode filmstrip. Amber brackets mark the chip pad where the wedge will land.\n"
                  @"5. **Make the first bond.** Hold `Space` or the amber **HOLD TO BOND** lever. The wedge descends onto the bracketed chip pad; keep holding until the step panel shows the bond in progress, then release after 0.18 s of descent.\n"
                  @"6. **Make the second bond.** After the tool indexes, hold `Space` again for the line pad. In stitch modes the tool stops on an intermediate stitch pad first. When the line bond lands without a fault the net closes and the log gains a row.\n"
                  @"7. **Continue or inspect.** Select the next open net and repeat, or press `⌘3` to inspect the bonds already made.\n"
                  @"\n"
                  @"## Microscope\n"
                  @"\n"
                  @"- **Pan** by dragging an empty area of the view. Dragging a pad does not pan.\n"
                  @"- **Zoom** with the scroll wheel or a pinch gesture (28×–120×). The `+` and `-` keys step the zoom, and `0` or a double-click resets the view.\n"
                  @"- **Select a net** by clicking any of its pads; the net becomes active and the amber brackets move to the current target pad.\n"
                  @"- **Hover** over a pad to see its label, metal, side (CHIP or LINE), bond state and bond quality.\n"
                  @"- The camera HUD shows `CAM 1 · LIVE`, magnification, ring-light state, sample and lot, recipe and wire, stage temperature, vacuum, a 2 mm scale bar and live X / Y / Z / focus readouts.\n"
                  @"- During a bond the step panel shows the phase (DESCENDING, CONTACT, ULTRASONIC ON, RETRACTING) and the live power, time, force and temperature.\n"
                  @"\n"
                  @"## Focus Mode\n"
                  @"\n"
                  @"Press `F` or `⌘⇧F`, or click the focus button in the top bar, to hide the sidebar, console, run log and status strip. The microscope fills the window and a filmstrip of nets — or contacts on the freeform chip — appears at the bottom right. Click a filmstrip cell to select that net. Press `F` or `Esc` to return.\n"
                  @"\n"
                  @"## Reading the console\n"
                  @"\n"
                  @"- **TRANSDUCER** holds the U/S TEST burst button, the live ultrasonic waveform and the LOW 1 W / HIGH 2 W power range switch.\n"
                  @"- **1ST BOND** and **2ND BOND** set ultrasonic power (W), time (ms) and force (g) for the chip pad and the line pad.\n"
                  @"- **STAGE** holds the temperature knob, heater / vacuum / lamp toggles and the vacuum gauge.\n"
                  @"- **WIRE · LOOP** sets tail length, loop height and pull-back, and shows the spool size and remaining wire.\n"
                  @"- **SEQUENCE** selects the stitch pattern (1-1-2, 1-2-2 or 1-2-1), ramp, ramp rate, assisted staging, the HOLD TO BOND lever and ABORT.\n"
                  @"- **FAULTS** shows WIRE, BOND, VACUUM, TEMP, TOOL and E-STOP lamps plus CLEAR FAULT.\n"
                  @"\n"
                  @"## Run log\n"
                  @"\n"
                  @"The log under the microscope records interlocks, bonds, pull tests, resistance checks and cryostat events. Click an entry that names a net to jump to its latest bond in Inspection. Use `⌘L` to show or hide the log.\n"
            },
            @{@"title": @"Freeform Practice", @"markdown":
                  @"# Freeform Practice\n"
                  @"\n"
                  @"FF-01 is a blank 4.0 × 4.0 mm aluminium die for practising microcontacting. Unlike the six fixed dies it starts with no nets: you place contacts wherever you like on the die, bond them with the normal hold-to-bond sequence, and remove them to rework.\n"
                  @"\n"
                  @"![FF-01 placement preview, tool strip and placement rules](help-freeform.png)\n"
                  @"\n"
                  @"## Step by step: place and bond a contact\n"
                  @"\n"
                  @"1. **Load FF-01.** Pick **FF-01 Freeform practice** in the left rail and press **Load Sample**. The microscope shows a dashed placement zone, a 0.45 mm alignment lattice, a centre fiducial and the tool strip at the bottom centre.\n"
                  @"2. **Switch to Place.** Press `P` or click **PLACE** on the tool strip. Moving the pointer over the die previews the next contact (`Pn`) with a green ghost pad, gold stitch and line pads, a dashed route and a coordinate callout.\n"
                  @"3. **Pick a legal spot.** Keep the ghost green: contacts must sit inside the dashed boundary and stay at least 0.45 mm from existing contacts. A red preview explains why a position is refused.\n"
                  @"4. **Click to place.** A chip pad appears on the die and gold line pads appear on the carrier, joined by a route. Repeat for more contacts, up to 20.\n"
                  @"5. **Bond the contact.** Press `V` or `Esc` to return to Select, click a pad to make that contact active, then hold `Space` (or **HOLD TO BOND**) for the chip pad and again for the line pad. The active recipe — normally AL-25-SC — sets power, time, force and stage temperature.\n"
                  @"6. **Rework a contact.** Press `R` (or click **REMOVE**), hover a contact until a red ring appears and click to delete it and every bond on it. `Delete` or `Backspace` removes the active contact from any tool mode.\n"
                  @"7. **Place again.** The next contact reuses the lowest free label — removing P2 and placing again creates a new P2. Later contacts shift down so the bond log stays consistent.\n"
                  @"\n"
                  @"## Placement rules\n"
                  @"\n"
                  @"- Contacts must sit inside the die, at least 0.30 mm from every edge.\n"
                  @"- Keep at least 0.45 mm between contact centres.\n"
                  @"- A blank die holds up to 20 contacts.\n"
                  @"- You may place contacts before the die is loaded, but bonding still needs power, vacuum at or above 20 inHg, heater on and READY.\n"
                  @"\n"
                  @"## Good to know\n"
                  @"\n"
                  @"- The counter pill above the tool strip reads `used / 20 CONTACTS` and updates immediately.\n"
                  @"- Removing a contact discards its bonds and clears Bond or Wire faults when nothing else is wrong.\n"
                  @"- Contacts survive an unload and reload of FF-01 in the same session. A new session or loading a different die resets the practice chip.\n"
                  @"- FF-01 is practice only: it is not a superconducting device and cannot be cooled in the Cryostat.\n"
                  @"- When all freeform contacts close with no faults and yield at or above 90 %, the status strip reports ALL CONTACTS CLOSED so you can add more or start removing them.\n"
            },
            @{@"title": @"Machine Controls", @"markdown":
                  @"# Machine Controls\n"
                  @"\n"
                  @"The Machine workspace (`⌘1`) is a live 3D model of the bonder. It is a quick way to see what each part does while you work, and it doubles as a reference for the console keys.\n"
                  @"\n"
                  @"![The six machine parts and the 3D viewport controls](help-machine.png)\n"
                  @"\n"
                  @"## Step by step: explore the 3D machine\n"
                  @"\n"
                  @"1. **Open the Machine tab.** Press `⌘1` or click **Machine** in the top bar. The hero camera shows the whole bonder; presets HERO, OPERATOR, STAGE and TOP jump to useful angles.\n"
                  @"2. **Move the camera.** Drag anywhere on the model to orbit, scroll or pinch to zoom, and double-click the scene to reset the camera.\n"
                  @"3. **Use the viewport buttons.** The `−` and `+` buttons step zoom out and in; **Focus** (or **Exit Focus**) expands the 3D viewport to fill the workspace. Presets still work in Focus mode.\n"
                  @"4. **Open a part explanation.** Click any numbered callout pinned to the model — BOND HEAD, WEDGE TOOL, X–Y STAGE, WIRE SPOOL, TRANSDUCER or STEREO MICROSCOPE. A panel opens with the part name, what it does in the bond cycle and a live reading from the running machine.\n"
                  @"5. **Close the panel.** Click the `×` in the panel corner, click empty space in the scene, or press `Esc`. The panel stays open while you switch to Focus mode and repositions itself to match.\n"
                  @"\n"
                  @"## Machine parts\n"
                  @"\n"
                  @"- **BOND HEAD** — carries the wedge tool through every bond cycle. A closed-loop Z actuator lowers the tool onto the pad, applies the recipe force and lifts away to pay out wire for the next stitch.\n"
                  @"- **WEDGE TOOL** — the tip presses the wire against the pad while ultrasonic energy scrubs the interface. One wedge makes both the ball-less first bond and the stitch or second bond on the same wire loop.\n"
                  @"- **X–Y STAGE** — moves the die under the tool with a 4:1 fine-pitch drive. Vacuum holds the sample flat and the heater brings it to the recipe setpoint before bonding is allowed.\n"
                  @"- **WIRE SPOOL** — feeds bonding wire through a tensioner and wire clamp. Remaining wire, diameter and material set loop height, tail length and how many bonds fit on a full spool.\n"
                  @"- **TRANSDUCER** — turns the 62.5 kHz electrical drive into mechanical scrubbing at the wedge tip. The phase-locked loop verifies resonance lock before the interlock releases a bond.\n"
                  @"- **STEREO MICROSCOPE** — gives the operator a magnified view of the die and pads. Its ring light illuminates the work area for alignment, freeform contact placement and post-bond inspection.\n"
                  @"\n"
                  @"## Console keys\n"
                  @"\n"
                  @"- **POWER** (`⌘P`) boots the bonder after a short self-test. Power must be on before vacuum, heater, lamp, ultrasonic test or bonding controls respond.\n"
                  @"- **U/S TEST** (`⌘U`) fires a 100 ms ultrasonic burst for the 62.5 kHz PLL and transducer check.\n"
                  @"- **RANGE** selects LOW (0–1 W) or HIGH (0–2 W) ultrasonic power. Knob limits follow the selected range.\n"
                  @"- **HOLD TO BOND** runs the sequence while held. Releasing during the first 0.18 s of descent aborts before contact; once descent is past 0.18 s the bond completes even if you let go.\n"
                  @"- **ABORT** stops a running sequence and returns the tool to standby.\n"
                  @"- **CLEAR FAULT** (`⌘⇧K`) resets recoverable faults once the cause is removed.\n"
                  @"- **E-STOP** (`⌘.`) cuts power, vacuum, heater, lamp and ultrasonic output immediately. Release it with Machine ▸ Reset E-Stop, then power back on.\n"
                  @"\n"
                  @"## Knobs, toggles and rotary switches\n"
                  @"\n"
                  @"- Drag a knob up or down to change its value; hold `Shift` while dragging for fine steps.\n"
                  @"- Scroll over a knob to nudge it, or focus it with a click and use the arrow keys. Double-click a knob to restore its default.\n"
                  @"- Click a toggle to flip it; when focused, `Space` or the arrow keys also flip it.\n"
                  @"- Click a rotary switch to step forward, `Option`-click to step back, or scroll over it.\n"
                  @"- Console edits change the active session recipe immediately. To keep a recipe for later, duplicate it on the Recipes tab and save it.\n"
                  @"\n"
                  @"## Interlocks\n"
                  @"\n"
                  @"- **Vacuum:** bonding and sample loading require the pump on and at least 20 inHg.\n"
                  @"- **Thermal:** the stage must be within 5 °C of its setpoint and not above the die's thermal limit.\n"
                  @"- **Sequence:** the machine must be READY, the active net open, the spool not empty, tool life above 5 % and the wire tail at least 2 mil.\n"
                  @"- **Faults:** an active fault or emergency stop blocks bonding until cleared.\n"
                  @"- The status strip and microscope step panel explain the current interlock whenever the lever is pressed too early.\n"
            },
            @{@"title": @"Inspection & Rework", @"markdown":
                  @"# Inspection & Rework\n"
                  @"\n"
                  @"The Inspection workspace (`⌘3`) shows yield, every bond on the die and the tools for destructive and electrical checks. The numbered pins in the illustration match the steps below.\n"
                  @"\n"
                  @"![Inspection workspace: yield, bond map, table, detail and checks](help-inspection.png)\n"
                  @"\n"
                  @"## Step by step: inspect and test\n"
                  @"\n"
                  @"1. **Read the yield.** Open Inspection (`⌘3`). The yield ring and grade bars count every bond in the session; aim for 90 % or more with no D or F grades.\n"
                  @"2. **Select a bond.** Click a pad on the bond map, a row in the bond table, or an entry in the run log that names a net. The selected pad is outlined in amber and its row is highlighted.\n"
                  @"3. **Filter the table.** Use the filter chips **All**, **A**, **B** and **Issues** to narrow the bond list, then scroll to move through it.\n"
                  @"4. **Read the detail.** The bond detail card breaks the selected bond into power, time, force, stage, strength and contact scores, with a grade pill and a defect verdict. The net continuity panel shows every net as OPEN, CLOSED with its resistance in mΩ, or DAMAGED.\n"
                  @"5. **Pull-test the bond.** Press **PULL TEST**. A 1.2 s force ramp pulls the wire to failure and permanently deforms the bond; the readout reports the force and break mode. Pass is 5.0 gf or more, marginal is 3.0–5.0 gf, fail is below 3.0 gf.\n"
                  @"6. **Measure resistance.** Press **MEASURE R** to run a one-second 4-wire Kelvin measurement across all closed nets. The total resistance is logged in the run log.\n"
                  @"7. **Export or rework.** Press **EXPORT CSV** (`⌘E`) to save the bond log to a file you choose. On the six fixed dies a closed net stays closed, so clear any fault and continue bonding the remaining open nets; on FF-01 remove and replace contacts instead.\n"
                  @"\n"
                  @"## Reading the panels\n"
                  @"\n"
                  @"- **Yield & grades** shows the session yield ring and counts for grades A, B, C, D and F.\n"
                  @"- **Bond map** draws the chip and line pads. Click a pad to select its bond; the selected pad is outlined.\n"
                  @"- **Net continuity** lists every net as OPEN, CLOSED with its resistance in mΩ, or DAMAGED.\n"
                  @"- **Bond detail** breaks the selected bond into power, time, force, stage, strength and contact scores, a quality breakdown and a defect verdict.\n"
                  @"- **Bond table** lists bonds with filter chips All, A, B and Issues. Click a row to select it; scroll to move through the list.\n"
                  @"- **Defect gallery** explains the common failure modes. Click a tile to read its cause and fix in a toast.\n"
                  @"\n"
                  @"## Pull test details\n"
                  @"\n"
                  @"- A pull-tested bond cannot be tested again. A pad lift or crater also flags the net as damaged, opens it and raises a BOND fault.\n"
                  @"- Pull testing is the only way to measure real strength; the predicted strength shown before testing is the model's estimate.\n"
                  @"- The break mode is reported as wire break, heel break, bond lift or pad crater.\n"
                  @"\n"
                  @"## Export format\n"
                  @"\n"
                  @"The CSV holds the full bond log — timestamp, net, ordinal, process values, grade, strength, resistance, break mode, defect and stitch flag — so you can analyse a session in a spreadsheet.\n"
            },
            @{@"title": @"Cryostat & Experiment", @"markdown":
                  @"# Cryostat & Experiment\n"
                  @"\n"
                  @"The Cryostat workspace (`⌘4`) cools a completed superconducting die to base temperature, records resistance versus temperature, and runs a light–matter experiment at 1550 nm. The numbered pins in the illustration match the steps below.\n"
                  @"\n"
                  @"![Cryostat workspace: interlock, R(T) cooldown curve and experiment](help-cryostat.png)\n"
                  @"\n"
                  @"## Step by step: cool and measure\n"
                  @"\n"
                  @"1. **Finish a superconducting die.** Load SQ-01 Transmon qubit or MK-02 MKID array, close every net with no active faults, and reach a yield of at least 90 %. Keep the bonder powered and idle.\n"
                  @"2. **Check the interlock.** Open Cryostat (`⌘4`). Every row in the interlock panel must show a green check; the first blocking condition is explained underneath if cooldown stays disabled.\n"
                  @"3. **Cool down.** Press **FAST COOL** to jump straight to base temperature, or wait about eight seconds for the normal cooldown as it steps through 300 K, 77 K and 4.2 K. **STOP COOLING** aborts a run in progress.\n"
                  @"4. **Read the R(T) curve.** At base temperature the plot is complete: resistance falls sharply at the critical temperature Tc and settles at a small residual value. The cross-section strip shows the puck, the 1550 nm fibre and the 4-wire measurement leads.\n"
                  @"5. **Set the experiment.** Turn **OPTICAL POWER** (1–100 nW at 1550 nm), **BIAS CURRENT** (0–20 µA) and the **INTEGRATION** rotary switch (1 s, 10 s, 60 s or 300 s per point).\n"
                  @"6. **Run the experiment.** Press **RUN EXPERIMENT**. SQ-01 plots resonator transmission |S21| with a photon-induced frequency shift; MK-02 plots resonance shift versus optical power; other superconducting dies plot count rate versus bias current.\n"
                  @"7. **Compare and repeat.** Change a control, press **RUN EXPERIMENT** again to log a fresh data set, and press **RETURN TO BONDER** when you are done.\n"
                  @"\n"
                  @"## Interlock\n"
                  @"\n"
                  @"The cryostat is enabled only when all of these hold:\n"
                  @"\n"
                  @"- the loaded die is superconducting (SQ-01 Transmon qubit or MK-02 MKID array);\n"
                  @"- every net is closed and there are no active faults;\n"
                  @"- yield is at least 90 %;\n"
                  @"- the bonder is powered and not bonding.\n"
                  @"\n"
                  @"Other dies and the FF-01 practice chip are never cooled.\n"
                  @"\n"
                  @"## Good to know\n"
                  @"\n"
                  @"- Changing an experiment control updates the run status; the plot and result readout refresh when you press **RUN EXPERIMENT** again.\n"
                  @"- Every cooldown and experiment run is recorded in the run log with temperature, optical power, bias and integration time.\n"
            },
            @{@"title": @"Recipes & Limits", @"markdown":
                  @"# Recipes & Limits\n"
                  @"\n"
                  @"The Recipes workspace (`⌘5`) compares recipes against each die and edits your own process settings. The numbered pins in the illustration match the steps below.\n"
                  @"\n"
                  @"![Recipes workspace: recipe list, editor, live preview and actions](help-recipes.png)\n"
                  @"\n"
                  @"## Step by step: edit and apply a recipe\n"
                  @"\n"
                  @"1. **Select a recipe.** Open Recipes (`⌘5`) and click a recipe in the list. Built-in recipes are read-only and marked BUILT-IN; user copies are marked USER.\n"
                  @"2. **Make an editable copy.** Press **DUPLICATE** to create a user copy of the selected recipe. The editor unlocks and the recipe state reads UNSAVED CHANGES.\n"
                  @"3. **Adjust the process.** Turn the knobs for 1st bond, 2nd bond, stage temperature, ramp, loop height, tail length and pull-back, and flip the ramp, high-power and stitch toggles. Watch the live preview: the predicted quality gauge, compatibility chips and warnings update as you go.\n"
                  @"4. **Save or discard.** Press **SAVE** to store the user recipe. Press **REVERT** to discard unsaved edits and return to the last saved values.\n"
                  @"5. **Apply it.** Press **APPLY RECIPE** to copy the selected recipe to the active session. Unsaved edits to a user recipe are saved first; the stage setpoint and wire tail follow the recipe.\n"
                  @"6. **Confirm on the console.** Return to Bonder (`⌘2`) and check the console values before making the next bond. Console edits change the session immediately, so re-apply the saved recipe if you want to undo them.\n"
                  @"\n"
                  @"## Built-in recipes\n"
                  @"\n"
                  @"- `AL-25-SC` — Al 25 µm for aluminium-pad superconducting dies; the default recipe.\n"
                  @"- `AL-25-NBTIN` — Al 25 µm with higher power, force and stage temperature for NbTiN pads (MK-02, SN-03).\n"
                  @"- `AL-25-GAAS` — Al 25 µm, gentle settings for the GaAs MMIC.\n"
                  @"- `AL-50-PWR` — Al 50 µm, high power for coarse pads and calibration.\n"
                  @"- `AL-12-FINE` — Al 12.7 µm, fine pitch for silicon photonic dies.\n"
                  @"- `AU-25-GOLD` — Au 25 µm gold wire.\n"
                  @"\n"
                  @"## Machine limits\n"
                  @"\n"
                  @"- Ultrasonic frequency: 62.5 kHz. Power: 0–1 W in LOW range, 0–2 W in HIGH range.\n"
                  @"- Bond time: 10–400 ms. Bond force: 15–150 g.\n"
                  @"- Stage temperature: ambient (22 °C) to 250 °C.\n"
                  @"- Wire diameter: 12.7–50.8 µm (12.7, 25 or 50 µm spool positions).\n"
                  @"- Vacuum chuck: 20 inHg minimum for bonding and loading.\n"
                  @"- Stage travel: 4:1 reduction; Z travel 12.7 mm; wedge tool life 50,000 bonds.\n"
                  @"- Tail length 2–12 mil, loop height 3–15 mil, pull-back 0–100 %, ramp rate 20–120 ms.\n"
                  @"- Stitch patterns: 1-1-2, 1-2-2 and 1-2-1.\n"
                  @"\n"
                  @"## Process tips\n"
                  @"\n"
                  @"- Low power or short time causes non-stick and weak bonds; excessive power, force or temperature craters pads.\n"
                  @"- Keep pull-back at 15 % or more so the wire severs, and keep the tail at 2.5 mil or more so the next bond can start.\n"
                  @"- Leave the force ramp on for fragile III–V and superconducting dies; turn it off only when a recipe calls for it.\n"
                  @"- Each die has its own maximum stage temperature; the console and warnings flag settings above it.\n"
            },
            @{@"title": @"Keyboard Shortcuts", @"markdown":
                  @"# Keyboard Shortcuts\n"
                  @"\n"
                  @"## Bonding\n"
                  @"\n"
                  @"| Key | Action |\n"
                  @"| --- | --- |\n"
                  @"| `Space` | Hold to bond (Bonder tab or Focus Mode); hold on the HOLD TO BOND lever. |\n"
                  @"| `Esc` | Abort a bond; otherwise exit Focus Mode, or return the freeform tool to Select first. |\n"
                  @"| `F` | Toggle Focus Mode on the Bonder tab. |\n"
                  @"\n"
                  @"## Freeform chip (FF-01)\n"
                  @"\n"
                  @"| Key | Action |\n"
                  @"| --- | --- |\n"
                  @"| `P` | Place tool. |\n"
                  @"| `R` | Remove tool. |\n"
                  @"| `V` | Select tool. |\n"
                  @"| `Delete` / `Backspace` | Remove the active contact. |\n"
                  @"\n"
                  @"## Workspaces and view\n"
                  @"\n"
                  @"| Key | Action |\n"
                  @"| --- | --- |\n"
                  @"| `⌘1` | Machine |\n"
                  @"| `⌘2` | Bonder |\n"
                  @"| `⌘3` | Inspection |\n"
                  @"| `⌘4` | Cryostat |\n"
                  @"| `⌘5` | Recipes |\n"
                  @"| `⌘⇧F` | Focus Mode |\n"
                  @"| `⌘L` | Show or hide the run log |\n"
                  @"\n"
                  @"## Machine\n"
                  @"\n"
                  @"| Key | Action |\n"
                  @"| --- | --- |\n"
                  @"| `⌘P` | Power key |\n"
                  @"| `⌘⇧V` | Vacuum pump |\n"
                  @"| `⌘⇧H` | Stage heater |\n"
                  @"| `⌘U` | Ultrasonic test |\n"
                  @"| `⌘.` | Emergency stop |\n"
                  @"| `⌘⇧K` | Clear fault |\n"
                  @"\n"
                  @"## Session and files\n"
                  @"\n"
                  @"| Key | Action |\n"
                  @"| --- | --- |\n"
                  @"| `⌘N` | New session |\n"
                  @"| `⌘⇧D` | Load demo lot |\n"
                  @"| `⌘E` | Export bond log as CSV |\n"
                  @"| `⌘,` | Preferences |\n"
                  @"| `⌘?` | Open this help window |\n"
                  @"\n"
                  @"## Microscope\n"
                  @"\n"
                  @"| Input | Action |\n"
                  @"| --- | --- |\n"
                  @"| Drag an empty area | Pan |\n"
                  @"| Scroll or pinch | Zoom 28×–120× |\n"
                  @"| `+` / `-` | Step zoom |\n"
                  @"| `0` or double-click | Reset view |\n"
                  @"| Click a pad | Select its net |\n"
            }
        ];
    });
    return topics;
}

+ (NSArray<NSString *> *)topicTitles {
    NSMutableArray<NSString *> *titles = [NSMutableArray array];
    for (NSDictionary<NSString *, NSString *> *topic in [self topics]) [titles addObject:topic[@"title"]];
    return titles;
}

#pragma mark Lifecycle

+ (instancetype)sharedHelpController {
    static BMHelpWindowController *controller = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        controller = [[BMHelpWindowController alloc] init];
    });
    return controller;
}

+ (void)showHelpWindow {
    [self showHelpWindowSelectingTopic:0];
}

+ (void)showHelpWindowSelectingTopic:(NSInteger)index {
    BMHelpWindowController *controller = [self sharedHelpController];
    [controller selectTopic:index];
    NSWindow *window = controller.window;
    [window center];
    BMPresentUtilityWindow(window);
}

- (instancetype)init {
    NSRect frame = NSMakeRect(0, 0, BMHelpW, BMHelpH);
    NSWindowStyleMask mask = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable;
    NSWindow *w = [[NSWindow alloc] initWithContentRect:frame styleMask:mask backing:NSBackingStoreBuffered defer:NO];
    w.title = @"Bonding Machine Help";
    w.releasedWhenClosed = NO;
    w.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    w.backgroundColor = [BMTheme colorWithHex:@"0D1014"];
    w.contentMinSize = NSMakeSize(BMHelpMinW, BMHelpMinH);
    w.minSize = [w frameRectForContentRect:NSMakeRect(0, 0, BMHelpMinW, BMHelpMinH)].size;
    self = [super initWithWindow:w];
    if (self) {
        _topicTitles = [[self class] topicTitles];
        _selectedTopicIndex = 0;
        [self buildContent];
        [w center];
        [self selectTopic:0];
    }
    return self;
}

- (void)buildContent {
    NSWindow *w = self.window;
    NSRect bounds = NSMakeRect(0, 0, BMHelpW, BMHelpH);
    BMFlippedView *root = [[BMFlippedView alloc] initWithFrame:bounds];
    root.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    root.wantsLayer = YES;
    root.layer.backgroundColor = [BMTheme colorWithHex:@"0D1014"].CGColor;
    w.contentView = root;

    // Left panel
    BMFlippedView *panel = [[BMFlippedView alloc] initWithFrame:NSMakeRect(0, 0, BMHelpSidebarW, BMHelpH)];
    panel.autoresizingMask = NSViewHeightSizable;
    panel.wantsLayer = YES;
    panel.layer.backgroundColor = [BMTheme colorWithHex:@"11151B"].CGColor;
    [root addSubview:panel];

    BMFlippedView *divider = [[BMFlippedView alloc] initWithFrame:NSMakeRect(BMHelpSidebarW, 0, 1, BMHelpH)];
    divider.autoresizingMask = NSViewHeightSizable;
    divider.wantsLayer = YES;
    divider.layer.backgroundColor = [[BMTheme hairline] colorWithAlphaComponent:0.9].CGColor;
    [root addSubview:divider];

    NSTextField *contents = [NSTextField labelWithString:@"CONTENTS"];
    contents.frame = NSMakeRect(20, 20, 160, 12);
    contents.font = [BMTheme labelFont:8.5];
    contents.textColor = [BMTheme amber];
    [panel addSubview:contents];

    NSTextField *footer = [NSTextField labelWithString:@"⌘? opens this guide from anywhere"];
    footer.frame = NSMakeRect(20, BMHelpH - 34, BMHelpSidebarW - 32, 14);
    footer.autoresizingMask = NSViewMinYMargin;
    footer.font = [BMTheme textFont:9.5 weight:NSFontWeightRegular];
    footer.textColor = [[BMTheme textDim] colorWithAlphaComponent:0.8];
    [panel addSubview:footer];

    CGFloat tableY = 42.0;
    CGFloat tableH = BMHelpH - tableY - 44.0;
    NSScrollView *tscroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(8, tableY, BMHelpSidebarW - 12, tableH)];
    tscroll.autoresizingMask = NSViewHeightSizable;
    tscroll.drawsBackground = NO;
    tscroll.hasVerticalScroller = YES;
    tscroll.autohidesScrollers = YES;
    tscroll.borderType = NSNoBorder;
    tscroll.automaticallyAdjustsContentInsets = NO;
    tscroll.contentInsets = NSEdgeInsetsZero;

    NSTableView *table = [[NSTableView alloc] initWithFrame:NSMakeRect(0, 0, BMHelpSidebarW - 12, tableH)];
    NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier:@"topic"];
    col.width = BMHelpSidebarW - 20;
    col.resizingMask = NSTableColumnAutoresizingMask;
    [table addTableColumn:col];
    table.headerView = nil;
    table.backgroundColor = [NSColor clearColor];
    table.selectionHighlightStyle = NSTableViewSelectionHighlightStyleRegular;
    table.intercellSpacing = NSMakeSize(0, 2);
    table.rowHeight = 32.0;
    table.allowsEmptySelection = NO;
    table.allowsMultipleSelection = NO;
    table.focusRingType = NSFocusRingTypeNone;
    table.style = NSTableViewStylePlain;
    table.dataSource = self;
    table.delegate = self;
    table.autoresizingMask = NSViewWidthSizable;
    tscroll.documentView = table;
    [panel addSubview:tscroll];
    self.topicScroll = tscroll;
    self.topicTable = table;
    [table setAccessibilityIdentifier:@"help.topicTable"];
    [table setAccessibilityLabel:@"Help topics"];

    // Right header
    CGFloat contentX = BMHelpSidebarW + 1.0;
    CGFloat contentW = BMHelpW - contentX;
    NSTextField *title = [NSTextField labelWithString:self.topicTitles.firstObject ?: @"Help"];
    title.frame = NSMakeRect(contentX + 26, 14, contentW - 52, 28);
    title.autoresizingMask = NSViewWidthSizable;
    title.font = [BMTheme displayFont:21 weight:NSFontWeightBold];
    title.textColor = [BMTheme text];
    title.lineBreakMode = NSLineBreakByTruncatingTail;
    [title setAccessibilityIdentifier:@"help.topicTitle"];
    [root addSubview:title];
    self.topicTitleLabel = title;

    NSTextField *subtitle = [NSTextField labelWithString:@"BONDING MACHINE FIELD GUIDE · SIMULATION ONLY"];
    subtitle.frame = NSMakeRect(contentX + 27, 42, contentW - 54, 12);
    subtitle.autoresizingMask = NSViewWidthSizable;
    subtitle.font = [BMTheme labelFont:7.5];
    subtitle.textColor = [[BMTheme textDim] colorWithAlphaComponent:0.85];
    [root addSubview:subtitle];
    self.subtitleLabel = subtitle;

    BMFlippedView *rule = [[BMFlippedView alloc] initWithFrame:NSMakeRect(contentX, BMHelpHeaderH, contentW, 1)];
    rule.autoresizingMask = NSViewWidthSizable;
    rule.wantsLayer = YES;
    rule.layer.backgroundColor = [[BMTheme hairline] colorWithAlphaComponent:0.8].CGColor;
    [root addSubview:rule];

    // Right text view
    NSRect textFrame = NSMakeRect(contentX, BMHelpHeaderH + 1.0, contentW, BMHelpH - BMHelpHeaderH - 1.0);
    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:textFrame];
    scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    scroll.drawsBackground = NO;
    scroll.hasVerticalScroller = YES;
    scroll.autohidesScrollers = YES;
    scroll.borderType = NSNoBorder;
    scroll.automaticallyAdjustsContentInsets = NO;
    scroll.contentInsets = NSEdgeInsetsZero;

    NSTextView *tv = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, contentW, NSHeight(textFrame))];
    tv.autoresizingMask = NSViewWidthSizable;
    tv.editable = NO;
    tv.selectable = YES;
    tv.richText = YES;
    tv.drawsBackground = NO;
    tv.textContainerInset = NSMakeSize(24, 16);
    tv.verticallyResizable = YES;
    tv.horizontallyResizable = NO;
    tv.minSize = NSMakeSize(0, 0);
    tv.maxSize = NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX);
    tv.textContainer.widthTracksTextView = YES;
    tv.textContainer.lineFragmentPadding = 0.0;
    tv.textContainer.containerSize = NSMakeSize(contentW - 48, CGFLOAT_MAX);
    tv.allowsUndo = NO;
    tv.usesFindBar = NO;
    tv.importsGraphics = NO;
    tv.textColor = [BMTheme text];
    tv.font = [BMTheme textFont:12.5 weight:NSFontWeightRegular];
    tv.linkTextAttributes = @{};
    scroll.documentView = tv;
    [root addSubview:scroll];
    self.textScroll = scroll;
    self.textView = tv;
    [tv setAccessibilityIdentifier:@"help.text"];
    [tv setAccessibilityLabel:@"Help topic text"];
}

#pragma mark Topics API

- (NSString *)markdownForTopic:(NSInteger)index {
    NSArray<NSDictionary<NSString *, NSString *> *> *topics = [[self class] topics];
    if (index < 0 || index >= (NSInteger)topics.count) return @"";
    return topics[(NSUInteger)index][@"markdown"] ?: @"";
}

+ (NSImage *)helpImageNamed:(NSString *)name {
    if (name.length == 0) return nil;
    NSBundle *bundle = [NSBundle bundleForClass:[BMHelpWindowController class]];
    NSURL *url = [bundle URLForResource:name withExtension:@"png" subdirectory:@"Help"];
    if (!url) url = [bundle URLForResource:name withExtension:@"png"];
    if (!url) return nil;
    NSImage *image = [[NSImage alloc] initWithContentsOfURL:url];
    return image;
}

- (NSString *)imageNameForTopic:(NSInteger)index {
    NSString *md = [self markdownForTopic:index];
    for (NSString *raw in [md componentsSeparatedByString:@"\n"]) {
        NSString *caption = nil, *file = nil;
        if (BMParseImageDirective(raw, &caption, &file)) return [file stringByDeletingPathExtension];
    }
    return nil;
}

- (NSString *)imageCaptionForTopic:(NSInteger)index {
    NSString *md = [self markdownForTopic:index];
    for (NSString *raw in [md componentsSeparatedByString:@"\n"]) {
        NSString *caption = nil, *file = nil;
        if (BMParseImageDirective(raw, &caption, &file)) return caption ?: @"";
    }
    return @"";
}

- (NSImage *)imageForTopic:(NSInteger)index {
    return [[self class] helpImageNamed:[self imageNameForTopic:index] ?: @""];
}

- (NSArray<NSString *> *)stepsForTopic:(NSInteger)index {
    NSMutableArray<NSString *> *steps = [NSMutableArray array];
    NSString *md = [self markdownForTopic:index];
    for (NSString *raw in [md componentsSeparatedByString:@"\n"]) {
        NSInteger number = 0;
        NSString *body = nil;
        if (BMParseNumberedStep(raw, &number, &body)) {
            NSString *clean = [body stringByReplacingOccurrencesOfString:@"**" withString:@""];
            clean = [clean stringByReplacingOccurrencesOfString:@"`" withString:@""];
            [steps addObject:clean];
        }
    }
    return steps;
}

- (NSString *)plainTextForTopic:(NSInteger)index {
    NSString *md = [self markdownForTopic:index];
    if (md.length == 0) return @"";
    NSMutableArray<NSString *> *lines = [NSMutableArray array];
    for (NSString *raw in [md componentsSeparatedByString:@"\n"]) {
        NSString *line = raw;
        NSString *caption = nil, *file = nil;
        if (BMParseImageDirective(line, &caption, &file)) {
            line = caption.length > 0 ? [@"[Figure] " stringByAppendingString:caption] : @"";
        } else if (BMIsTableRowSeparator(line)) {
            line = @"";
        } else if (BMIsTableRow(line)) {
            line = [[BMSplitTableRow(line) componentsJoinedByString:@" — "]
                       stringByReplacingOccurrencesOfString:@"`" withString:@""];
        } else if ([line hasPrefix:@"## "]) line = [line substringFromIndex:3];
        else if ([line hasPrefix:@"# "]) line = [line substringFromIndex:2];
        else if ([line hasPrefix:@"- "]) line = [@"• " stringByAppendingString:[line substringFromIndex:2]];
        else if ([line hasPrefix:@"> "]) line = [line substringFromIndex:2];
        line = [line stringByReplacingOccurrencesOfString:@"**" withString:@""];
        line = [line stringByReplacingOccurrencesOfString:@"`" withString:@""];
        [lines addObject:line];
    }
    return [lines componentsJoinedByString:@"\n"];
}

- (void)selectTopic:(NSInteger)index {
    NSInteger count = (NSInteger)self.topicTitles.count;
    if (count == 0) return;
    NSInteger clamped = MIN(MAX(index, 0), count - 1);
    self.selectedTopicIndex = clamped;
    if (self.topicTable.selectedRow != clamped) {
        [self.topicTable selectRowIndexes:[NSIndexSet indexSetWithIndex:(NSUInteger)clamped] byExtendingSelection:NO];
    }
    [self.topicTable scrollRowToVisible:clamped];
    [self updateTopicRowAppearance];
    NSString *title = self.topicTitles[(NSUInteger)clamped];
    self.topicTitleLabel.stringValue = title;
    NSAttributedString *attr = [self attributedStringForMarkdown:[self markdownForTopic:clamped]];
    [[self.textView textStorage] setAttributedString:attr];
    [self.textView setSelectedRange:NSMakeRange(0, 0)];
    [self.textView scrollRangeToVisible:NSMakeRange(0, 0)];
    [self.textView setNeedsDisplay:YES];
}

- (void)updateTopicRowAppearance {
    NSInteger count = (NSInteger)self.topicTitles.count;
    for (NSInteger i = 0; i < count; i++) {
        NSTableRowView *rowView = [self.topicTable rowViewAtRow:i makeIfNecessary:NO];
        if (!rowView) continue;
        BOOL selected = (i == self.selectedTopicIndex);
        for (NSView *sub in rowView.subviews) {
            if (![sub isKindOfClass:[NSTextField class]]) continue;
            NSTextField *tf = (NSTextField *)sub;
            tf.textColor = selected ? [BMTheme amber] : [BMTheme text];
            tf.font = [BMTheme textFont:12.5 weight:selected ? NSFontWeightSemibold : NSFontWeightMedium];
        }
    }
}

#pragma mark Table

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
    return (NSInteger)self.topicTitles.count;
}

- (NSTableRowView *)tableView:(NSTableView *)tableView rowViewForRow:(NSInteger)row {
    BMHelpRowView *rv = [[BMHelpRowView alloc] initWithFrame:NSZeroRect];
    return rv;
}

- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row {
    static NSUserInterfaceItemIdentifier const cellID = @"BMHelpTopicCell";
    NSTableCellView *cell = [tableView makeViewWithIdentifier:cellID owner:self];
    if (!cell) {
        cell = [[NSTableCellView alloc] initWithFrame:NSMakeRect(0, 0, 200, 32)];
        cell.identifier = cellID;
        NSTextField *tf = [NSTextField labelWithString:@""];
        tf.frame = NSMakeRect(14, 8, 180, 16);
        tf.autoresizingMask = NSViewWidthSizable;
        tf.lineBreakMode = NSLineBreakByTruncatingTail;
        [cell addSubview:tf];
        cell.textField = tf;
    }
    if (row >= 0 && row < (NSInteger)self.topicTitles.count) {
        cell.textField.stringValue = self.topicTitles[(NSUInteger)row];
        BOOL selected = (row == self.selectedTopicIndex);
        cell.textField.font = [BMTheme textFont:12.5 weight:selected ? NSFontWeightSemibold : NSFontWeightMedium];
        cell.textField.textColor = selected ? [BMTheme amber] : [BMTheme text];
        cell.textField.accessibilityIdentifier = [NSString stringWithFormat:@"help.topic.%ld", (long)row];
    }
    return cell;
}

- (void)tableViewSelectionDidChange:(NSNotification *)notification {
    NSInteger row = self.topicTable.selectedRow;
    if (row < 0) return;
    if (row != self.selectedTopicIndex) {
        [self selectTopic:row];
    } else {
        [self updateTopicRowAppearance];
    }
}

#pragma mark Markdown rendering

- (NSAttributedString *)inlineMarkdown:(NSString *)text
                                  font:(NSFont *)baseFont
                                 color:(NSColor *)baseColor
                              boldFont:(NSFont *)boldFont {
    NSMutableAttributedString *out = [[NSMutableAttributedString alloc] init];
    NSUInteger i = 0, n = text.length;
    NSDictionary *normalAttrs = @{NSFontAttributeName: baseFont, NSForegroundColorAttributeName: baseColor};
    while (i < n) {
        unichar c = [text characterAtIndex:i];
        if (c == '`') {
            NSRange rest = NSMakeRange(i + 1, n - i - 1);
            NSRange close = [text rangeOfString:@"`" options:0 range:rest];
            if (close.location != NSNotFound) {
                NSString *code = [text substringWithRange:NSMakeRange(i + 1, close.location - i - 1)];
                NSFont *codeFont = [BMTheme monoFont:MAX(10.0, baseFont.pointSize - 1.0) weight:NSFontWeightMedium];
                NSDictionary *attrs = @{NSFontAttributeName: codeFont,
                                        NSForegroundColorAttributeName: [BMTheme amber],
                                        NSBackgroundColorAttributeName: [[NSColor whiteColor] colorWithAlphaComponent:0.07]};
                [out appendAttributedString:[[NSAttributedString alloc] initWithString:code attributes:attrs]];
                i = close.location + 1;
                continue;
            }
        } else if (c == '*' && i + 1 < n && [text characterAtIndex:i + 1] == '*') {
            NSRange rest = NSMakeRange(i + 2, n - i - 2);
            NSRange close = [text rangeOfString:@"**" options:0 range:rest];
            if (close.location != NSNotFound) {
                NSString *bold = [text substringWithRange:NSMakeRange(i + 2, close.location - i - 2)];
                NSDictionary *attrs = @{NSFontAttributeName: boldFont, NSForegroundColorAttributeName: baseColor};
                [out appendAttributedString:[[NSAttributedString alloc] initWithString:bold attributes:attrs]];
                i = close.location + 2;
                continue;
            }
        }
        NSUInteger j = i + 1;
        while (j < n) {
            unichar d = [text characterAtIndex:j];
            if (d == '`') break;
            if (d == '*' && j + 1 < n && [text characterAtIndex:j + 1] == '*') break;
            j++;
        }
        NSString *chunk = [text substringWithRange:NSMakeRange(i, j - i)];
        [out appendAttributedString:[[NSAttributedString alloc] initWithString:chunk attributes:normalAttrs]];
        i = j;
    }
    return out;
}

- (NSAttributedString *)attributedStringForTableLines:(NSArray<NSString *> *)lines
                                           startIndex:(NSUInteger)start
                                            usedLines:(NSUInteger *)usedOut {
    NSFont *bodyFont = [BMTheme textFont:12.5 weight:NSFontWeightRegular];
    NSFont *bodyBold = [BMTheme textFont:12.5 weight:NSFontWeightBold];
    NSArray<NSString *> *header = BMSplitTableRow(lines[start]);
    if (header.count == 0) return nil;
    NSUInteger columns = header.count;

    NSMutableArray<NSArray<NSString *> *> *bodyRows = [NSMutableArray array];
    NSUInteger used = 1;
    while (start + used < lines.count) {
        NSString *l = lines[start + used];
        if (BMIsTableRowSeparator(l)) { used++; continue; }
        if (!BMIsTableRow(l)) break;
        [bodyRows addObject:BMSplitTableRow(l)];
        used++;
    }

    // Column widths: natural measurement of plain cell text, first column
    // capped so the action column keeps the room.
    const CGFloat available = 565.0;
    NSDictionary *measureAttrs = @{NSFontAttributeName: bodyFont};
    NSMutableArray<NSNumber *> *widths = [NSMutableArray array];
    for (NSUInteger col = 0; col < columns; col++) {
        CGFloat w = 44;
        if (col < header.count) {
            NSString *plain = [[header[col] stringByReplacingOccurrencesOfString:@"`" withString:@""]
                                  stringByReplacingOccurrencesOfString:@"**" withString:@""];
            w = MAX(w, [plain sizeWithAttributes:measureAttrs].width + 18.0);
        }
        for (NSArray<NSString *> *row in bodyRows) {
            if (col >= row.count) continue;
            NSString *plain = [[row[col] stringByReplacingOccurrencesOfString:@"`" withString:@""]
                                  stringByReplacingOccurrencesOfString:@"**" withString:@""];
            w = MAX(w, [plain sizeWithAttributes:measureAttrs].width + 18.0);
        }
        [widths addObject:@(w)];
    }
    if (columns >= 2) {
        widths[0] = @(MIN([widths[0] doubleValue], 170.0));
        CGFloat rest = available - [widths[0] doubleValue];
        for (NSUInteger col = 1; col < columns; col++) {
            widths[col] = @(MAX([widths[col] doubleValue], rest / (CGFloat)(columns - 1)));
        }
    }

    // Tab stops at cumulative column boundaries (last column needs none).
    NSMutableArray<NSTextTab *> *tabStops = [NSMutableArray array];
    CGFloat x = 0;
    for (NSUInteger col = 0; col + 1 < columns; col++) {
        x += [widths[col] doubleValue];
        [tabStops addObject:[[NSTextTab alloc] initWithTextAlignment:NSTextAlignmentLeft location:x options:@{}]];
    }

    NSMutableAttributedString *out = [[NSMutableAttributedString alloc] init];

    // Row appender.
    void (^appendRow)(NSArray<NSString *> *, BOOL) = ^(NSArray<NSString *> *cells, BOOL isHeaderRow) {
        NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
        ps.tabStops = tabStops;
        ps.lineSpacing = 2.5;
        ps.paragraphSpacing = isHeaderRow ? 0 : 3;
        ps.paragraphSpacingBefore = 1;
        for (NSUInteger col = 0; col < columns; col++) {
            NSString *cellText = col < cells.count ? cells[col] : @"";
            NSAttributedString *piece;
            if (isHeaderRow) {
                piece = [[NSAttributedString alloc]
                    initWithString:cellText
                        attributes:@{NSFontAttributeName: bodyBold,
                                     NSForegroundColorAttributeName: [BMTheme amber]}];
            } else {
                piece = [self inlineMarkdown:cellText font:bodyFont color:[BMTheme text] boldFont:bodyBold];
            }
            [out appendAttributedString:piece];
            if (col + 1 < columns) {
                [out appendAttributedString:[[NSAttributedString alloc]
                    initWithString:@"\t" attributes:@{NSFontAttributeName: bodyFont,
                                                      NSParagraphStyleAttributeName: ps}]];
            }
        }
        [out appendAttributedString:[[NSAttributedString alloc]
            initWithString:@"\n" attributes:@{NSFontAttributeName: bodyFont,
                                              NSParagraphStyleAttributeName: ps}]];
    };

    appendRow(header, YES);

    // Hairline rule under the header row.
    NSFont *ruleFont = [BMTheme textFont:7 weight:NSFontWeightRegular];
    CGFloat dashW = MAX([@"─" sizeWithAttributes:@{NSFontAttributeName: ruleFont}].width, 1.0);
    NSUInteger reps = (NSUInteger)(available / dashW);
    NSMutableString *rule = [NSMutableString stringWithCapacity:reps];
    for (NSUInteger i = 0; i < reps; i++) [rule appendString:@"─"];
    NSMutableParagraphStyle *rulePS = [[NSMutableParagraphStyle alloc] init];
    rulePS.lineSpacing = 0;
    rulePS.paragraphSpacing = 6;
    rulePS.paragraphSpacingBefore = 0;
    [out appendAttributedString:[[NSAttributedString alloc]
        initWithString:[rule stringByAppendingString:@"\n"]
            attributes:@{NSFontAttributeName: ruleFont,
                         NSForegroundColorAttributeName: [BMTheme hairline],
                         NSParagraphStyleAttributeName: rulePS}]];

    for (NSArray<NSString *> *row in bodyRows) appendRow(row, NO);

    if (usedOut) *usedOut = used;
    return out;
}

- (NSAttributedString *)attributedStringForMarkdown:(NSString *)markdown {
    NSMutableAttributedString *out = [[NSMutableAttributedString alloc] init];
    NSArray<NSString *> *lines = [(markdown ?: @"") componentsSeparatedByString:@"\n"];
    BOOL firstBlock = YES;

    NSFont *bodyFont = [BMTheme textFont:12.5 weight:NSFontWeightRegular];
    NSFont *bodyBold = [BMTheme textFont:12.5 weight:NSFontWeightBold];
    NSFont *noteFont = [BMTheme textFont:12 weight:NSFontWeightRegular];
    NSFont *noteBold = [BMTheme textFont:12 weight:NSFontWeightBold];

    for (NSUInteger li = 0; li < lines.count; li++) {
        NSString *rawLine = lines[li];
        NSString *line = rawLine;
        if (line.length == 0) continue;

        // Pipe table: header row followed by a `| --- | --- |` separator.
        if (BMIsTableRow(line) && li + 1 < lines.count && BMIsTableRowSeparator(lines[li + 1])) {
            NSUInteger used = 0;
            NSAttributedString *table = [self attributedStringForTableLines:lines startIndex:li usedLines:&used];
            if (table.length > 0) {
                [out appendAttributedString:table];
                li += used > 0 ? used - 1 : 0;
                firstBlock = NO;
                continue;
            }
        }

        NSString *imgCaption = nil, *imgFile = nil;
        if (BMParseImageDirective(line, &imgCaption, &imgFile)) {
            NSImage *picture = [[self class] helpImageNamed:[imgFile stringByDeletingPathExtension]];
            if (picture) {
                CGFloat displayW = 585.0;
                CGFloat aspect = picture.size.width > 0 ? picture.size.height / picture.size.width : 0.41;
                BMHelpImageCell *cell = [[BMHelpImageCell alloc] init];
                cell.picture = picture;
                cell.caption = imgCaption ?: @"";
                cell.pictureSize = NSMakeSize(displayW, round(displayW * aspect));
                NSTextAttachment *attachment = [[NSTextAttachment alloc] initWithData:nil ofType:nil];
                attachment.attachmentCell = cell;
                NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
                ps.paragraphSpacingBefore = firstBlock ? 0 : 4;
                ps.paragraphSpacing = 2;
                NSMutableAttributedString *block = [[NSAttributedString attributedStringWithAttachment:attachment] mutableCopy];
                [block addAttributes:@{NSParagraphStyleAttributeName: ps, NSFontAttributeName: bodyFont}
                               range:NSMakeRange(0, block.length)];
                [block appendAttributedString:[[NSAttributedString alloc] initWithString:@"\n"
                                                                              attributes:@{NSFontAttributeName: bodyFont,
                                                                                           NSParagraphStyleAttributeName: ps}]];
                [out appendAttributedString:block];
                firstBlock = NO;
                continue;
            }
        }

        NSInteger stepNumber = 0;
        NSString *stepBody = nil;
        if (BMParseNumberedStep(line, &stepNumber, &stepBody)) {
            NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
            ps.firstLineHeadIndent = 2;
            ps.headIndent = 24;
            ps.tabStops = @[[[NSTextTab alloc] initWithTextAlignment:NSTextAlignmentLeft location:24 options:@{}]];
            ps.lineSpacing = 3.5;
            ps.paragraphSpacing = 5;
            ps.paragraphSpacingBefore = firstBlock ? 0 : 1;
            NSFont *numFont = [BMTheme monoFont:11.5 weight:NSFontWeightBold];
            NSString *prefix = [NSString stringWithFormat:@"%ld.\t", (long)stepNumber];
            NSDictionary *numAttrs = @{NSFontAttributeName: numFont,
                                       NSForegroundColorAttributeName: [BMTheme amber],
                                       NSParagraphStyleAttributeName: ps};
            [out appendAttributedString:[[NSAttributedString alloc] initWithString:prefix attributes:numAttrs]];
            NSAttributedString *inlineText = [self inlineMarkdown:stepBody font:bodyFont color:[BMTheme text] boldFont:bodyBold];
            [out appendAttributedString:inlineText];
            [out appendAttributedString:[[NSAttributedString alloc] initWithString:@"\n" attributes:@{NSFontAttributeName: bodyFont, NSParagraphStyleAttributeName: ps}]];
            firstBlock = NO;
            continue;
        }

        if ([line hasPrefix:@"# "]) {
            NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
            ps.paragraphSpacingBefore = firstBlock ? 0 : 6;
            ps.paragraphSpacing = 10;
            ps.lineSpacing = 1;
            NSString *text = [[line substringFromIndex:2] stringByAppendingString:@"\n"];
            NSDictionary *attrs = @{NSFontAttributeName: [BMTheme displayFont:23 weight:NSFontWeightBold],
                                    NSForegroundColorAttributeName: [BMTheme text],
                                    NSParagraphStyleAttributeName: ps};
            [out appendAttributedString:[[NSAttributedString alloc] initWithString:text attributes:attrs]];
            firstBlock = NO;
            continue;
        }
        if ([line hasPrefix:@"## "]) {
            NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
            ps.paragraphSpacingBefore = firstBlock ? 0 : 17;
            ps.paragraphSpacing = 5;
            NSString *text = [[line substringFromIndex:3] stringByAppendingString:@"\n"];
            NSDictionary *attrs = @{NSFontAttributeName: [BMTheme displayFont:12.5 weight:NSFontWeightBold],
                                    NSForegroundColorAttributeName: [BMTheme amber],
                                    NSParagraphStyleAttributeName: ps,
                                    NSKernAttributeName: @(0.35)};
            [out appendAttributedString:[[NSAttributedString alloc] initWithString:text attributes:attrs]];
            firstBlock = NO;
            continue;
        }
        if ([line hasPrefix:@"- "]) {
            NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
            ps.firstLineHeadIndent = 2;
            ps.headIndent = 18;
            ps.tabStops = @[[[NSTextTab alloc] initWithTextAlignment:NSTextAlignmentLeft location:18 options:@{}]];
            ps.lineSpacing = 3.5;
            ps.paragraphSpacing = 5;
            ps.paragraphSpacingBefore = firstBlock ? 0 : 1;
            NSDictionary *bulletAttrs = @{NSFontAttributeName: bodyFont,
                                          NSForegroundColorAttributeName: [BMTheme amber],
                                          NSParagraphStyleAttributeName: ps};
            [out appendAttributedString:[[NSAttributedString alloc] initWithString:@"•\t" attributes:bulletAttrs]];
            NSAttributedString *inlineText = [self inlineMarkdown:[line substringFromIndex:2] font:bodyFont color:[BMTheme text] boldFont:bodyBold];
            [out appendAttributedString:inlineText];
            [out appendAttributedString:[[NSAttributedString alloc] initWithString:@"\n" attributes:@{NSFontAttributeName: bodyFont, NSParagraphStyleAttributeName: ps}]];
            firstBlock = NO;
            continue;
        }
        if ([line hasPrefix:@"> "]) {
            NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
            ps.firstLineHeadIndent = 12;
            ps.headIndent = 12;
            ps.tailIndent = -12;
            ps.lineSpacing = 3.5;
            ps.paragraphSpacingBefore = firstBlock ? 0 : 10;
            ps.paragraphSpacing = 8;
            NSAttributedString *inlineText = [self inlineMarkdown:[line substringFromIndex:2] font:noteFont color:[BMTheme textDim] boldFont:noteBold];
            NSMutableAttributedString *note = [inlineText mutableCopy];
            [note addAttributes:@{NSBackgroundColorAttributeName: [[NSColor whiteColor] colorWithAlphaComponent:0.05],
                                  NSParagraphStyleAttributeName: ps}
                           range:NSMakeRange(0, note.length)];
            [note appendAttributedString:[[NSAttributedString alloc] initWithString:@"\n" attributes:@{NSFontAttributeName: noteFont, NSParagraphStyleAttributeName: ps}]];
            [out appendAttributedString:note];
            firstBlock = NO;
            continue;
        }
        NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
        ps.lineSpacing = 3.5;
        ps.paragraphSpacing = 7;
        ps.paragraphSpacingBefore = firstBlock ? 0 : 2;
        NSAttributedString *inlineText = [self inlineMarkdown:line font:bodyFont color:[BMTheme text] boldFont:bodyBold];
        NSMutableAttributedString *para = [inlineText mutableCopy];
        [para addAttribute:NSParagraphStyleAttributeName value:ps range:NSMakeRange(0, para.length)];
        [para appendAttributedString:[[NSAttributedString alloc] initWithString:@"\n" attributes:@{NSFontAttributeName: bodyFont, NSParagraphStyleAttributeName: ps}]];
        [out appendAttributedString:para];
        firstBlock = NO;
    }

    if (out.length > 0 && [[out string] hasSuffix:@"\n"]) {
        [out deleteCharactersInRange:NSMakeRange(out.length - 1, 1)];
    }
    return [out copy];
}

@end
