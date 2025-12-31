#import "BMMenuBuilder.h"
#import "BMRootViewController.h"

@implementation BMMenuBuilder

static NSMenuItem *BMItem(NSString *title, SEL action, NSString *key, NSEventModifierFlags mods) {
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:action keyEquivalent:key ?: @""];
    if (key.length) item.keyEquivalentModifierMask = mods;
    return item;
}

+ (NSMenu *)mainMenu {
    NSMenu *main = [[NSMenu alloc] initWithTitle:@"Main"];

    // Application menu
    NSMenuItem *appItem = [[NSMenuItem alloc] initWithTitle:@"Bonding Machine" action:nil keyEquivalent:@""];
    NSMenu *appMenu = [[NSMenu alloc] initWithTitle:@"Bonding Machine"];
    [appMenu addItem:BMItem(@"About Bonding Machine", @selector(showAbout:), @"", 0)];
    [appMenu addItem:[NSMenuItem separatorItem]];
    [appMenu addItem:BMItem(@"Preferences…", @selector(showPreferences:), @",", NSEventModifierFlagCommand)];
    [appMenu addItem:[NSMenuItem separatorItem]];
    NSMenuItem *servicesItem = [[NSMenuItem alloc] initWithTitle:@"Services" action:nil keyEquivalent:@""];
    NSMenu *services = [[NSMenu alloc] initWithTitle:@"Services"];
    servicesItem.submenu = services;
    NSApp.servicesMenu = services;
    [appMenu addItem:servicesItem];
    [appMenu addItem:[NSMenuItem separatorItem]];
    [appMenu addItem:BMItem(@"Hide Bonding Machine", @selector(hide:), @"h", NSEventModifierFlagCommand)];
    [appMenu addItem:BMItem(@"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption)];
    [appMenu addItem:BMItem(@"Show All", @selector(unhideAllApplications:), @"", 0)];
    [appMenu addItem:[NSMenuItem separatorItem]];
    [appMenu addItem:BMItem(@"Quit Bonding Machine", @selector(terminate:), @"q", NSEventModifierFlagCommand)];
    appItem.submenu = appMenu;
    [main addItem:appItem];

    // File menu
    NSMenuItem *fileItem = [[NSMenuItem alloc] initWithTitle:@"File" action:nil keyEquivalent:@""];
    NSMenu *fileMenu = [[NSMenu alloc] initWithTitle:@"File"];
    [fileMenu addItem:BMItem(@"New Session", @selector(newSession:), @"n", NSEventModifierFlagCommand)];
    [fileMenu addItem:BMItem(@"Load Demo Lot", @selector(loadDemoLot:), @"d", NSEventModifierFlagCommand | NSEventModifierFlagShift)];
    [fileMenu addItem:[NSMenuItem separatorItem]];
    [fileMenu addItem:BMItem(@"Export Bond Log…", @selector(exportBondLog:), @"e", NSEventModifierFlagCommand)];
    fileItem.submenu = fileMenu;
    [main addItem:fileItem];

    // Edit menu
    NSMenuItem *editItem = [[NSMenuItem alloc] initWithTitle:@"Edit" action:nil keyEquivalent:@""];
    NSMenu *editMenu = [[NSMenu alloc] initWithTitle:@"Edit"];
    [editMenu addItem:BMItem(@"Undo", NSSelectorFromString(@"undo:"), @"z", NSEventModifierFlagCommand)];
    [editMenu addItem:BMItem(@"Redo", NSSelectorFromString(@"redo:"), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift)];
    [editMenu addItem:[NSMenuItem separatorItem]];
    [editMenu addItem:BMItem(@"Cut", @selector(cut:), @"x", NSEventModifierFlagCommand)];
    [editMenu addItem:BMItem(@"Copy", @selector(copy:), @"c", NSEventModifierFlagCommand)];
    [editMenu addItem:BMItem(@"Paste", @selector(paste:), @"v", NSEventModifierFlagCommand)];
    [editMenu addItem:BMItem(@"Select All", @selector(selectAll:), @"a", NSEventModifierFlagCommand)];
    editItem.submenu = editMenu;
    [main addItem:editItem];

    // View menu
    NSMenuItem *viewItem = [[NSMenuItem alloc] initWithTitle:@"View" action:nil keyEquivalent:@""];
    NSMenu *viewMenu = [[NSMenu alloc] initWithTitle:@"View"];
    [viewMenu addItem:BMItem(@"Machine", @selector(showMachine:), @"1", NSEventModifierFlagCommand)];
    [viewMenu addItem:BMItem(@"Bonder", @selector(showBonder:), @"2", NSEventModifierFlagCommand)];
    [viewMenu addItem:BMItem(@"Inspection", @selector(showInspection:), @"3", NSEventModifierFlagCommand)];
    [viewMenu addItem:BMItem(@"Cryostat", @selector(showCryostat:), @"4", NSEventModifierFlagCommand)];
    [viewMenu addItem:BMItem(@"Recipes", @selector(showRecipes:), @"5", NSEventModifierFlagCommand)];
    [viewMenu addItem:[NSMenuItem separatorItem]];
    [viewMenu addItem:BMItem(@"Focus Mode", @selector(toggleFocusMode:), @"f", NSEventModifierFlagCommand | NSEventModifierFlagShift)];
    [viewMenu addItem:BMItem(@"Toggle Run Log", @selector(toggleLog:), @"l", NSEventModifierFlagCommand)];
    viewItem.submenu = viewMenu;
    [main addItem:viewItem];

    // Machine menu
    NSMenuItem *machineItem = [[NSMenuItem alloc] initWithTitle:@"Machine" action:nil keyEquivalent:@""];
    NSMenu *machineMenu = [[NSMenu alloc] initWithTitle:@"Machine"];
    [machineMenu addItem:BMItem(@"Power", @selector(powerKey:), @"p", NSEventModifierFlagCommand)];
    [machineMenu addItem:BMItem(@"Vacuum", @selector(toggleVacuum:), @"v", NSEventModifierFlagCommand | NSEventModifierFlagShift)];
    [machineMenu addItem:BMItem(@"Stage Heater", @selector(toggleHeater:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagShift)];
    [machineMenu addItem:BMItem(@"Ultrasonic Test", @selector(ultrasonicTest:), @"u", NSEventModifierFlagCommand)];
    [machineMenu addItem:[NSMenuItem separatorItem]];
    [machineMenu addItem:BMItem(@"Abort Bond", @selector(abortBond:), @"", 0)];
    [machineMenu addItem:BMItem(@"Emergency Stop", @selector(emergencyStop:), @".", NSEventModifierFlagCommand)];
    [machineMenu addItem:BMItem(@"Reset E-Stop", @selector(resetEstop:), @"", 0)];
    [machineMenu addItem:BMItem(@"Clear Fault", @selector(clearFault:), @"k", NSEventModifierFlagCommand | NSEventModifierFlagShift)];
    machineItem.submenu = machineMenu;
    [main addItem:machineItem];

    // Window menu
    NSMenuItem *windowItem = [[NSMenuItem alloc] initWithTitle:@"Window" action:nil keyEquivalent:@""];
    NSMenu *windowMenu = [[NSMenu alloc] initWithTitle:@"Window"];
    [windowMenu addItem:BMItem(@"Minimize", @selector(performMiniaturize:), @"m", NSEventModifierFlagCommand)];
    [windowMenu addItem:BMItem(@"Zoom", @selector(performZoom:), @"", 0)];
    [windowMenu addItem:[NSMenuItem separatorItem]];
    [windowMenu addItem:BMItem(@"Bring All to Front", @selector(arrangeInFront:), @"", 0)];
    windowItem.submenu = windowMenu;
    [main addItem:windowItem];
    NSApp.windowsMenu = windowMenu;

    // Help menu
    NSMenuItem *helpItem = [[NSMenuItem alloc] initWithTitle:@"Help" action:nil keyEquivalent:@""];
    NSMenu *helpMenu = [[NSMenu alloc] initWithTitle:@"Help"];
    [helpMenu addItem:BMItem(@"Bonding Machine Help", @selector(showHelp:), @"?", NSEventModifierFlagCommand)];
    [helpMenu addItem:[NSMenuItem separatorItem]];
    [helpMenu addItem:BMItem(@"Keyboard Shortcuts", @selector(showShortcuts:), @"", 0)];
    [helpMenu addItem:BMItem(@"Simulation Guide", @selector(showSimulationGuide:), @"", 0)];
    helpItem.submenu = helpMenu;
    [main addItem:helpItem];
    NSApp.helpMenu = helpMenu;

    return main;
}

@end
