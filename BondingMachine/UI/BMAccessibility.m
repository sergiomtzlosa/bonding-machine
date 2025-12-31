#import "BMAccessibility.h"
#import <objc/runtime.h>

@implementation BMAccessibilityElement

- (instancetype)init {
    self = [super init];
    if (self) {
        _bmEnabled = YES;
        _bmRole = NSAccessibilityButtonRole;
    }
    return self;
}

- (BOOL)isAccessibilityElement { return YES; }

- (NSString *)accessibilityRole { return self.bmRole ?: NSAccessibilityButtonRole; }
- (NSString *)accessibilityLabel { return self.bmLabel; }
- (NSString *)accessibilityIdentifier { return self.bmIdentifier ?: @""; }
- (id)accessibilityValue { return self.bmValue; }
- (BOOL)isAccessibilityEnabled { return self.bmEnabled; }
- (NSString *)accessibilityHelp { return self.bmHelp; }
- (NSRect)accessibilityFrame { return self.bmFrame; }
- (void)setAccessibilityFrame:(NSRect)frame { self.bmFrame = frame; }

- (BOOL)isAccessibilitySelectorAllowed:(SEL)selector {
    if (selector == @selector(accessibilityPerformPress)) return self.bmPressHandler != nil;
    if (selector == @selector(accessibilityPerformIncrement)) return self.bmIncrementHandler != nil;
    if (selector == @selector(accessibilityPerformDecrement)) return self.bmDecrementHandler != nil;
    return [super isAccessibilitySelectorAllowed:selector];
}

- (BOOL)accessibilityPerformPress {
    if (!self.bmEnabled) return NO;
    if (self.bmPressHandler) return self.bmPressHandler();
    return NO;
}

- (BOOL)accessibilityPerformIncrement {
    if (!self.bmEnabled) return NO;
    if (self.bmIncrementHandler) return self.bmIncrementHandler();
    return NO;
}

- (BOOL)accessibilityPerformDecrement {
    if (!self.bmEnabled) return NO;
    if (self.bmDecrementHandler) return self.bmDecrementHandler();
    return NO;
}

- (NSString *)description {
    return [NSString stringWithFormat:@"<BMAccessibilityElement %@ id=%@ label=%@ frame=%@>", self.accessibilityRole, self.bmIdentifier, self.bmLabel, NSStringFromRect(self.bmFrame)];
}

@end

NSRect BMScreenRectFromViewRect(NSView *view, NSRect localRect) {
    if (!view) return NSZeroRect;
    NSRect windowRect = [view convertRect:localRect toView:nil];
    NSWindow *window = view.window;
    if (!window) return windowRect;
    return [window convertRectToScreen:windowRect];
}

BMAccessibilityElement *BMMakeAXElement(NSString *role, NSString *label, NSString *identifier, NSRect screenFrame) {
    BMAccessibilityElement *el = [[BMAccessibilityElement alloc] init];
    el.bmRole = role;
    el.bmLabel = label;
    el.bmIdentifier = identifier;
    el.bmFrame = screenFrame;
    el.bmEnabled = YES;
    return el;
}

BMAccessibilityElement *BMMakeAXButton(NSString *label, NSString *identifier, NSRect screenFrame, BOOL (^handler)(void)) {
    BMAccessibilityElement *el = BMMakeAXElement(NSAccessibilityButtonRole, label, identifier, screenFrame);
    el.bmPressHandler = handler;
    return el;
}

BMAccessibilityElement *BMMakeAXStaticText(NSString *text, NSString *identifier, NSRect screenFrame) {
    BMAccessibilityElement *el = BMMakeAXElement(NSAccessibilityStaticTextRole, text, identifier, screenFrame);
    el.bmValue = text ?: @"";
    return el;
}

BMAccessibilityElement *BMMakeAXStaticTextLabeled(NSString *label, NSString *value, NSString *identifier, NSRect screenFrame) {
    BMAccessibilityElement *el = BMMakeAXElement(NSAccessibilityStaticTextRole, label, identifier, screenFrame);
    el.bmValue = value ?: @"";
    return el;
}

NSArray *BMAccessibilityRealChildren(NSView *view) {
    NSMutableArray *result = [NSMutableArray array];
    for (NSView *sub in view.subviews) {
        if (sub.isHidden || sub.alphaValue <= 0.01) continue;
        if ([sub isAccessibilityElement] || [sub accessibilityChildren].count > 0) [result addObject:sub];
    }
    return result;
}

static char BMAXChildrenCacheKey;

static NSString *BMAccessibilityPoolKey(BMAccessibilityElement *el) {
    return [NSString stringWithFormat:@"%@|%@|%@", el.bmRole ?: @"", el.bmIdentifier ?: @"", el.bmIdentifier.length == 0 ? (el.bmLabel ?: @"") : @""];
}

NSArray *BMAccessibilityCacheChildren(NSView *view, NSArray *children) {
    if (!view) return children;
    // AX clients (VoiceOver, XCUITest) identify elements by object identity.
    // Views rebuild their virtual children on every -accessibilityChildren call,
    // so reuse the previously published instances (matched by role/identifier/
    // label) and update them in place. This keeps the element returned by
    // accessibilityHitTest: identical to the one in the client's snapshot.
    NSArray *old = objc_getAssociatedObject(view, &BMAXChildrenCacheKey);
    NSMutableDictionary<NSString *, NSMutableArray<BMAccessibilityElement *> *> *pool = nil;
    if ([old isKindOfClass:[NSArray class]] && old.count > 0) {
        pool = [NSMutableDictionary dictionary];
        for (id c in old) {
            if (![c isKindOfClass:[BMAccessibilityElement class]]) continue;
            BMAccessibilityElement *e = c;
            NSString *key = BMAccessibilityPoolKey(e);
            NSMutableArray<BMAccessibilityElement *> *list = pool[key];
            if (!list) {
                list = [NSMutableArray array];
                pool[key] = list;
            }
            [list addObject:e];
        }
    }
    NSMutableArray *result = [NSMutableArray arrayWithCapacity:children.count];
    for (id c in children) {
        if (![c isKindOfClass:[BMAccessibilityElement class]]) {
            [result addObject:c];
            continue;
        }
        BMAccessibilityElement *fresh = c;
        NSMutableArray<BMAccessibilityElement *> *list = pool[BMAccessibilityPoolKey(fresh)];
        BMAccessibilityElement *reuse = list.firstObject;
        if (reuse) {
            [list removeObjectAtIndex:0];
            reuse.bmRole = fresh.bmRole;
            reuse.bmLabel = fresh.bmLabel;
            reuse.bmIdentifier = fresh.bmIdentifier;
            reuse.bmValue = fresh.bmValue;
            reuse.bmEnabled = fresh.bmEnabled;
            reuse.bmFrame = fresh.bmFrame;
            reuse.bmPressHandler = fresh.bmPressHandler;
            reuse.bmIncrementHandler = fresh.bmIncrementHandler;
            reuse.bmDecrementHandler = fresh.bmDecrementHandler;
            reuse.bmHelp = fresh.bmHelp;
            [result addObject:reuse];
        } else {
            [result addObject:fresh];
        }
    }
    for (id c in result) {
        if ([c isKindOfClass:[BMAccessibilityElement class]]) {
            BMAccessibilityElement *el = c;
            if (el.accessibilityParent == nil) el.accessibilityParent = view;
        }
    }
    objc_setAssociatedObject(view, &BMAXChildrenCacheKey, result, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return result;
}

static NSArray *BMAccessibilityCachedChildren(NSView *view) {
    return objc_getAssociatedObject(view, &BMAXChildrenCacheKey);
}

id BMAccessibilityVirtualHitTest(NSView *view, NSPoint screenPoint) {
    if (!view) return nil;
    NSArray *children = BMAccessibilityCachedChildren(view);
    if (!children) {
        children = [view accessibilityChildren];
    }
    for (id el in children.reverseObjectEnumerator) {
        if (![el isKindOfClass:[BMAccessibilityElement class]]) continue;
        BMAccessibilityElement *e = el;
        if (NSPointInRect(screenPoint, e.accessibilityFrame)) return e;
    }
    return nil;
}

void BMSetAXIdentifier(NSView *view, NSString *identifier) {
    [view setAccessibilityIdentifier:identifier];
}
