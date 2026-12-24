#import <Cocoa/Cocoa.h>
id attr(id obj, NSString *key) {
  if (!obj) return nil;
  CFTypeRef out = NULL;
  AXUIElementCopyAttributeValue((__bridge AXUIElementRef)obj, (__bridge CFStringRef)key, &out);
  return CFBridgingRelease(out);
}
id trash(void) {
  pid_t pid = [NSRunningApplication runningApplicationsWithBundleIdentifier:@"com.apple.dock"]
                  .firstObject.processIdentifier;
  if (!pid || !AXIsProcessTrusted()) return nil;
  id app = CFBridgingRelease(AXUIElementCreateApplication(pid));
  for (id list in attr(app, @"AXChildren"))
    for (id item in attr(list, @"AXChildren"))
      if ([attr(item, @"AXSubrole") isEqual:@"AXTrashDockItem"]) return item;
  return nil;
}
