#import <Cocoa/Cocoa.h>
#import "BMAppDelegate.h"

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        BMAppDelegate *delegate = [[BMAppDelegate alloc] init];
        app.delegate = delegate;
        [app run];
    }
    return 0;
}
