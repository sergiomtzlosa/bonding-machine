#import "BMUITestSupport.h"

@interface BMMachineUITests : BMUITestCase
@end

@implementation BMMachineUITests

- (void)setUp {
    [super setUp];
    [self launchCleanApp];
}

#pragma mark - Camera presets

- (void)testMachineTitleAndPresetCameraReadouts {
    [self selectTab:@"machine"];
    [self assertValue:@"BM-01 · ULTRASONIC WEDGE BONDER · LIVE 3D MODEL" ident:@"machine.title"];
    XCTAssertTrue([self waitForValueContaining:@"HERO · az 31° · el 22° · dist 17.2"
                                         ident:@"machine.cameraState" timeout:8.0],
                  @"Initial camera readout missing (got %@)", [self valueOf:@"machine.cameraState"]);

    [self click:@"machine.preset.top"];
    XCTAssertTrue([self waitForValueContaining:@"TOP · az 6° · el 60° · dist 19.0"
                                        ident:@"machine.cameraState" timeout:8.0],
                  @"TOP preset camera missing (got %@)", [self valueOf:@"machine.cameraState"]);

    [self click:@"machine.preset.operator"];
    XCTAssertTrue([self waitForValueContaining:@"OPERATOR · az -29° · el 27° · dist 17.0"
                                        ident:@"machine.cameraState" timeout:8.0],
                  @"OPERATOR preset camera missing (got %@)", [self valueOf:@"machine.cameraState"]);

    [self click:@"machine.preset.hero"];
    XCTAssertTrue([self waitForValueContaining:@"HERO · az 31° · el 22° · dist 17.2"
                                        ident:@"machine.cameraState" timeout:8.0],
                  @"HERO preset camera missing (got %@)", [self valueOf:@"machine.cameraState"]);
}

- (void)testZoomButtonsMoveCameraCloserAndBack {
    [self selectTab:@"machine"];
    XCTAssertTrue([self waitForValueContaining:@"dist 17.2" ident:@"machine.cameraState" timeout:8.0],
                  @"Camera never settled at the hero distance");
    [self click:@"machine.zoomIn"];
    XCTAssertTrue([self waitForValueContaining:@"dist 13.2" ident:@"machine.cameraState" timeout:8.0],
                  @"Zoom-in did not reach 13.2 (got %@)", [self valueOf:@"machine.cameraState"]);
    [self click:@"machine.zoomOut"];
    XCTAssertTrue([self waitForValueContaining:@"dist 17.2" ident:@"machine.cameraState" timeout:8.0],
                  @"Zoom-out did not restore 17.2 (got %@)", [self valueOf:@"machine.cameraState"]);
}

#pragma mark - Health cards and counters

- (void)testHealthCardsAndCycleCountersShowDemoValues {
    [self selectTab:@"machine"];
    [self assertValue:@"26.4 inHg · pump on · GOOD" ident:@"machine.health.vacuum"];
    [self assertValue:@"120 °C actual · 120 °C set · STABLE" ident:@"machine.health.heater"];
    [self assertValue:@"62.5 kHz · PLL locked · LOCKED" ident:@"machine.health.pll"];
    [self assertValue:@"82 % remaining · Al 25 µm" ident:@"machine.health.spool"];
    [self assertValue:@"91 % life · tool T-0418 · OK" ident:@"machine.health.tool"];
    [self assertValue:@"Ring light on · 80 % · READY" ident:@"machine.health.vision"];

    [self assertValue:@"18 · 17 A · 1 B" ident:@"machine.counters.bonds"];
    [self assertValue:@"9/12 · 94.4 % yield" ident:@"machine.counters.nets"];
    [self assertValue:@"82 %" ident:@"machine.counters.spool"];
    [self assertValue:@"91 %" ident:@"machine.counters.tool"];
    [self assertValueContains:@"Next service 100,000 bonds" ident:@"machine.counters.maintenance"];
}

#pragma mark - Part hotspots

- (void)testHotspotSelectsPartAndPanelCloses {
    [self selectTab:@"machine"];
    XCTAssertTrue([self waitForExists:@"machine.hotspot.bondHead" timeout:8.0], @"Bond-head hotspot missing");
    [self click:@"machine.hotspot.bondHead"];
    XCTAssertTrue([self waitForValue:@"BOND HEAD" ident:@"machine.part.title" timeout:4.0],
                  @"Part panel did not open (title=%@)", [self valueOf:@"machine.part.title"]);
    [self assertExists:@"machine.part.detail"];
    [self assertExists:@"machine.part.live"];
    [self click:@"machine.part.close"];
    XCTAssertTrue([self waitForGone:@"machine.part.title" timeout:4.0], @"Part panel did not close");
}

- (void)testHotspotFocusFliesCameraToPartAndBack {
    [self selectTab:@"machine"];
    XCTAssertTrue([self waitForValueContaining:@"HERO · az 31° · el 22° · dist 17.2"
                                         ident:@"machine.cameraState" timeout:8.0],
                  @"Camera never settled on the hero preset");

    // Clicking a hotspot flies the camera onto that element.
    [self click:@"machine.hotspot.wedgeTool"];
    XCTAssertTrue([self waitForValueContaining:@"CUSTOM" ident:@"machine.cameraState" timeout:4.0],
                  @"Camera did not leave the preset on part focus (got %@)", [self valueOf:@"machine.cameraState"]);
    XCTAssertTrue([self waitForValueContaining:@"dist 9.4" ident:@"machine.cameraState" timeout:8.0],
                  @"Camera never reached the wedge-tool focus distance (got %@)", [self valueOf:@"machine.cameraState"]);
    XCTAssertTrue([self waitForValue:@"WEDGE TOOL" ident:@"machine.part.title" timeout:4.0],
                  @"Wedge-tool panel did not open");

    // Closing the panel flies the camera back to the saved preset view.
    [self click:@"machine.part.close"];
    XCTAssertTrue([self waitForValueContaining:@"HERO · az 31° · el 22° · dist 17.2"
                                         ident:@"machine.cameraState" timeout:8.0],
                  @"Camera did not restore the hero view (got %@)", [self valueOf:@"machine.cameraState"]);

    // Every other hotspot focuses too: the stage preset distance is distinct.
    [self click:@"machine.hotspot.stage"];
    XCTAssertTrue([self waitForValueContaining:@"dist 9.0" ident:@"machine.cameraState" timeout:8.0],
                  @"Camera never reached the stage focus distance (got %@)", [self valueOf:@"machine.cameraState"]);
    // A preset click overrides focus without restoring the old view.
    [self click:@"machine.preset.top"];
    XCTAssertTrue([self waitForValueContaining:@"TOP · az 6° · el 60° · dist 19.0"
                                        ident:@"machine.cameraState" timeout:8.0],
                  @"TOP preset did not override the part focus");
    [self click:@"machine.part.close"];
    XCTAssertTrue([self waitForGone:@"machine.part.title" timeout:4.0], @"Part panel did not close");
    XCTAssertTrue([self waitForValueContaining:@"TOP · az 6° · el 60° · dist 19.0"
                                        ident:@"machine.cameraState" timeout:8.0],
                  @"Preset view changed after closing the panel");
}

@end