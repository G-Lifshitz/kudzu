// A smaller screen for filming, like a laptop's: GitHub's Macs only have a very large one, and on a
// phone nothing on it can be read. Only film.sh runs this, there. It uses a part of macOS that Apple
// doesn't document, so it has no place in the app.
//   clang -fobjc-arc -framework Cocoa scripts/screen.m -o build/screen && build/screen 1024 640 [2]
#import <Cocoa/Cocoa.h>

@interface CGVirtualDisplayDescriptor : NSObject
@property(strong) dispatch_queue_t queue;
@property(strong) NSString *name;
@property unsigned int maxPixelsWide, maxPixelsHigh, productID, vendorID, serialNum;
@property CGSize sizeInMillimeters;
@end
@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned int)w height:(unsigned int)h refreshRate:(double)r;
@end
@interface CGVirtualDisplaySettings : NSObject
@property unsigned int hiDPI;
@property(strong) NSArray *modes;
@end
@interface CGVirtualDisplay : NSObject
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)d;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)s;
@property(readonly) CGDirectDisplayID displayID;
@end

int main(int n, char **a) { @autoreleasepool {
    const char *where = getenv("RUNNER_ENVIRONMENT");
    if (!where || strcmp(where, "github-hosted")) { puts("Only on a GitHub Mac."); return 1; }
    if (n < 3) { puts("screen <width> <height> [2]"); return 1; }
    unsigned w = atoi(a[1]), h = atoi(a[2]), k = n > 3 ? atoi(a[3]) : 1;
    CGVirtualDisplayDescriptor *d = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
    if (!d) { puts("This macOS can't make screens."); return 1; }
    d.queue = dispatch_get_main_queue(); d.name = @"Film";
    d.maxPixelsWide = w * k; d.maxPixelsHigh = h * k; d.sizeInMillimeters = CGSizeMake(286, 179);
    d.productID = 0x1234; d.vendorID = 0x3456; d.serialNum = 1;
    CGVirtualDisplay *made = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:d];
    CGVirtualDisplaySettings *s = [NSClassFromString(@"CGVirtualDisplaySettings") new];
    s.hiDPI = k > 1; s.modes = @[[[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:w height:h refreshRate:60]];
    if (!made || ![made applySettings:s]) { puts("No new screen."); return 1; }
    [NSThread sleepForTimeInterval:2];
    // The large one shows the same, so there's only one desktop.
    CGDirectDisplayID all[8]; uint32_t count = 0; CGGetOnlineDisplayList(8, all, &count);
    CGDisplayConfigRef c; CGBeginDisplayConfiguration(&c);
    CFArrayRef modes = CGDisplayCopyAllDisplayModes(made.displayID, (__bridge CFDictionaryRef)@{(__bridge NSString *)kCGDisplayShowDuplicateLowResolutionModes: @YES});
    for (CFIndex i = 0; modes && i < CFArrayGetCount(modes); i++) {
        CGDisplayModeRef m = (CGDisplayModeRef)CFArrayGetValueAtIndex(modes, i);
        if (CGDisplayModeGetWidth(m) == w && CGDisplayModeGetPixelWidth(m) == w * k) CGConfigureDisplayWithDisplayMode(c, made.displayID, m, NULL);
    }
    CGConfigureDisplayOrigin(c, made.displayID, 0, 0);
    for (uint32_t i = 0; i < count; i++) if (all[i] != made.displayID) CGConfigureDisplayMirrorOfDisplay(c, all[i], made.displayID);
    CGError e = CGCompleteDisplayConfiguration(c, kCGConfigureForSession);
    [NSThread sleepForTimeInterval:2];
    CGRect b = CGDisplayBounds(CGMainDisplayID());
    printf("Screen: %d displays, main is %s, %.0f x %.0f, error %d\n", count, CGMainDisplayID() == made.displayID ? "ours" : "not ours", b.size.width, b.size.height, e); fflush(stdout);
    // It's gone as soon as this ends.
    [[NSRunLoop mainRunLoop] addPort:[NSPort port] forMode:NSDefaultRunLoopMode]; [[NSRunLoop mainRunLoop] run];
} return 0; }
