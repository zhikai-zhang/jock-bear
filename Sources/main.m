#import <QuartzCore/QuartzCore.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "ax.m"
#define R NSMakeRect
#define P NSMakePoint
double step(double t, double a, double b) {
  double u = fmax(0, fmin(1, (t - a) / (b - a)));
  return u * u * (3 - 2 * u);
}
double hop(double t, double a, double b) {
  double u = (t - a) / (b - a);
  return fmax(0, 4 * u * (1 - u));
}
NSPoint center(CGPoint p, CGSize s, CGFloat top) {
  return P(p.x + s.width / 2, top - p.y - s.height / 2);
}
BOOL target(NSPoint *pt) {
  id item = trash(), v = attr(item, @"AXPosition"), w = attr(item, @"AXSize");
  CGPoint p;
  CGSize s;
  if (!v || !w || !AXValueGetValue((__bridge AXValueRef)v, kAXValueCGPointType, &p) ||
      !AXValueGetValue((__bridge AXValueRef)w, kAXValueCGSizeType, &s) || s.width < 1)
    return NO;
  *pt = center(p, s, NSMaxY(NSScreen.screens.firstObject.frame));
  return YES;
}
void oval(double x, double y, double w, double h, NSColor *k) {
  [k setFill];
  [[NSBezierPath bezierPathWithOvalInRect:R(x - w / 2, y - h / 2, w, h)] fill];
}
void place(double x, double y, double sx, double sy) {
  [NSGraphicsContext saveGraphicsState];
  NSAffineTransform *a = [NSAffineTransform transform];
  [a translateXBy:x yBy:y];
  [a scaleXBy:sx yBy:sy];
  [a concat];
}
void end(void) { [NSGraphicsContext restoreGraphicsState]; }
@interface Stage : NSView
@property NSImage *car, *bear;
@property NSArray<NSImage *> *icons;
@property NSInteger count;
@property NSPoint goal, pickup, origin;
@property NSRect source;
@property double t;
@property NSRect prevCar, prevBear, prevFile;
- (void)scheduleFrame;
@end
@implementation Stage
- (instancetype)initWithFrame:(NSRect)f {
  if ((self = [super initWithFrame:f])) {
    _car = [NSImage imageNamed:@"car"];
    _bear = [NSImage imageNamed:@"bear"];
    _bear.size = NSMakeSize(1536, 832);
  }
  return self;
}
- (void)pose:(int)r col:(int)j x:(double)x y:(double)y {
  static NSArray *frames;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    NSMutableArray *images = [NSMutableArray array];
    for (int i = 0; i < 37; i++)
      [images addObject:[NSImage imageNamed:[NSString stringWithFormat:@"pose%d", i]]];
    frames = images;
  });
  int index = r == 1 ? 5 + j : r == 3 ? 1 + j : 0;
  [(NSImage *)frames[index] drawInRect:R(x - 64, y - 3, 128, 139)
                              fromRect:NSZeroRect
                             operation:NSCompositingOperationSourceOver
                              fraction:1
                        respectFlipped:NO
                                 hints:@{NSImageHintInterpolation : @(NSImageInterpolationHigh)}];
}
- (void)coat:(NSBezierPath *)shape rect:(NSRect)rect {
  [NSGraphicsContext saveGraphicsState];
  [shape addClip];
  [_bear drawInRect:R(rect.origin.x, NSMaxY(rect) - 1, rect.size.width, 25)
           fromRect:R(56, 833 - 128, 78, 2)
          operation:NSCompositingOperationSourceOver
           fraction:1];
  [_bear drawInRect:rect
           fromRect:R(56, 833 - 180, 78, 54)
          operation:NSCompositingOperationSourceOver
           fraction:1];
  end();
}
- (void)scheduleFrame {
  [self framePass:YES];
}
- (void)drawRect:(NSRect)dirty {
  NSRectFillUsingOperation(dirty, NSCompositingOperationClear);
  [self framePass:NO];
}
- (void)framePass:(BOOL)measure {
  double t = _t, W = _source.size.width, H = _source.size.height;
  double scale = fmin(1, fmin(W / 780, H / 470)), left = (NSMinX(_source) - _pickup.x) / scale,
         right = left + W / scale;
  double top = (NSMaxY(_source) - _pickup.y) / scale, bottom = top - H / scale;
  double d = -left > right ? 1 : -1, dx = (_goal.x - _pickup.x) / scale,
         dy = (_goal.y - _pickup.y) / scale;
  double base = fmax(bottom + 6, fmin(-26, top - 220)), side = dx > 0 ? 1 : -1;
  double stop = -196 * d, from = d > 0 ? left - 132 : right + 132;
  double back = step(t, 4.95, 5.97), turn = step(t, 4.62, 4.98), face = d * (turn < .5 ? 1 : -1);
  double car = from + (stop - from) * step(t, 0, 1.06) + (from - stop) * back +
               9 * d * hop(t, .91, 1.16) + d * 15 * sin(M_PI * turn);
  double lift = step(t, 1.15, 1.62) - step(t, 4.04, 4.54);
  double run = step(t, 2.05, 2.81) - step(t, 3.48, 4.04);
  double home = fmax(left + 52, fmin(right - 52, -36 * d));
  double reach = step(t, 1.42, 1.68) - step(t, 3.42, 3.92);
  home += reach * (fmax(left + 84, fmin(right - 47, 47)) - home);
  double travel = fmax(left + 84, fmin(right - 55, home + side * fmin(190, fabs(dx - home) * .39)));
  if ((travel - stop) * d < 145) travel = home;
  double bx = car + (home - stop) * lift + (travel - home) * run;
  double moving = hop(t, 2.05, 2.81) + hop(t, 3.48, 4.04);
  double by = base + 37 * (1 - lift) + 89 * (hop(t, 1.15, 1.62) + hop(t, 4.04, 4.54)) +
              (1 - cos(t * 36)) * 4 * moving - 8 * hop(t, 1.59, 1.99) + 12 * hop(t, 2.79, 3.05);
  double pick = step(t, 1.53, 1.79), u = fmax(0, fmin(1, (t - 2.91) / .83));
  double lean = moving * 4 * sin(t * 19) * M_PI / 180;
  double fx = (bx - 47 * cos(lean) - 26 * sin(lean)) * pick;
  double fy = (by - 47 * sin(lean) + 26 * cos(lean)) * pick +
              (base + 26) * step(t, 1.20, 1.53) * (1 - pick);
  if (t >= 2.91) {
    double fly = step(u, .16, 1);
    fx = (travel - 47) * (1 - fly) + dx * fly - 27 * hop(u, 0, .48);
    fy = (base + 26 + 12 * hop(2.91, 2.79, 3.05)) * (1 - u) + dy * u +
         4 * fmin(182, fmax(0, top - base - 78)) * u * (1 - u);
  }
  if (measure) {
    double x = _pickup.x - _origin.x, y = _pickup.y - _origin.y;
    NSRect c = R(x + (car - 151) * scale, y + (base - 35) * scale, 302 * scale, 242 * scale);
    NSRect b = R(x + (bx - 91) * scale, y + (base - 23) * scale, 182 * scale, 325 * scale);
    NSRect f = R(x + (fx - 66) * scale, y + (fy - 68) * scale, 132 * scale, 168 * scale);
    if (t >= 4.07)
      f = NSZeroRect;
    else if (t > 3.74)
      f = R(x + (dx - 65) * scale, y + (dy - 65) * scale, 130 * scale, 165 * scale);
    for (NSValue *v in @[
           [NSValue valueWithRect:c], [NSValue valueWithRect:b], [NSValue valueWithRect:f],
           [NSValue valueWithRect:_prevCar], [NSValue valueWithRect:_prevBear],
           [NSValue valueWithRect:_prevFile]
         ]) {
      NSRect r = NSIntersectionRect(v.rectValue, self.bounds);
      if (!NSIsEmptyRect(r)) [self setNeedsDisplayInRect:NSIntegralRect(r)];
    }
    _prevCar = c;
    _prevBear = b;
    _prevFile = f;
    return;
  }
  place(_pickup.x - _origin.x, _pickup.y - _origin.y, scale, scale);
  oval(car, base, 184, 10, [NSColor colorWithWhite:0 alpha:.16]);
  if (lift > 0) oval(bx, base, 73, 9, [NSColor colorWithWhite:0 alpha:.15 * step(lift, 0, .75)]);
  BOOL ride = t < 1.15 || t >= 4.54;
  double bounce = 1.12 * sin(t * 22) * (1 - step(t, .85, 1.12) + step(t, 4.94, 5.18)) -
                  .95 * hop(t, 1, 1.15) - 1.3 * hop(t, 4.54, 4.68) + 4 * hop(t, 4.56, 4.95);
  double yaw = 1 - .68 * sin(M_PI * turn);
  place(car, base + bounce, -face * yaw, 1);
  [_car drawInRect:R(-130, -23, 260, 173.33)];
  end();
  {
    place(car, base + bounce, face * yaw, 1);
    NSBezierPath *cockpit = [NSBezierPath bezierPath];
    [cockpit moveToPoint:P(-69, 198)];
    [cockpit lineToPoint:P(-69, 79)];
    [cockpit curveToPoint:P(28, 71.8) controlPoint1:P(-67, 71) controlPoint2:P(-14, 71)];
    [cockpit lineToPoint:P(28, 80)];
    [cockpit curveToPoint:P(55, 107) controlPoint1:P(28, 97) controlPoint2:P(37, 107)];
    [cockpit lineToPoint:P(66, 108)];
    [cockpit lineToPoint:P(66, 198)];
    [cockpit closePath];
    [cockpit addClip];
    NSGradient *seat = [[NSGradient alloc]
        initWithStartingColor:[NSColor colorWithRed:.17 green:.44 blue:.65 alpha:1]
                  endingColor:[NSColor colorWithRed:.05 green:.22 blue:.37 alpha:1]];
    [seat drawInBezierPath:[NSBezierPath bezierPathWithRoundedRect:R(-57, 53, 46, 43)
                                                           xRadius:14
                                                           yRadius:14]
                     angle:-90];

    if (ride) {
      NSColor *cream = [NSColor colorWithRed:.99 green:.975 blue:.94 alpha:1];
      NSColor *shade = [NSColor colorWithRed:.845 green:.81 blue:.77 alpha:1];
      NSGradient *fur = [[NSGradient alloc] initWithStartingColor:cream endingColor:shade];
      [self coat:[NSBezierPath bezierPathWithOvalInRect:R(-45, 36, 86, 81)]
            rect:R(-46, 42, 89, 65)];
      [fur drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:R(46, 85, 18, 16)]
          relativeCenterPosition:P(-.2, .2)];
      double sit = 1 - step(t, 1.01, 1.15) + step(t, 4.54, 4.69);
      place(-2, 81, 1 + .21 * sit, 1 + .17 * sit);
      NSAffineTransform *a = [NSAffineTransform transform];
      [a rotateByDegrees:-4 + 1.8 * hop(t, 4.95, 5.26) - 1.6 * hop(t, .91, 1.18)];
      [a concat];
      NSBezierPath *mask = [NSBezierPath bezierPath];
      [mask moveToPoint:P(-60, 100)];
      [mask lineToPoint:P(-60, 26)];
      [mask lineToPoint:P(-32, 13)];
      [mask curveToPoint:P(32, 13) controlPoint1:P(-13, 10) controlPoint2:P(14, 2)];
      [mask lineToPoint:P(60, 26)];
      [mask lineToPoint:P(60, 100)];
      [mask closePath];
      [mask addClip];
      [self pose:0 col:0 x:1 y:-45];
      end();
      NSGradient *shadow = [[NSGradient alloc] initWithStartingColor:[NSColor colorWithRed:.06
                                                                                     green:.21
                                                                                      blue:.36
                                                                                     alpha:.27]
                                                         endingColor:NSColor.clearColor];
      [shadow drawInRect:R(-66, 71, 94, 10) angle:90];
    }
    end();
  }
  if (ride) {
    place(car, base + bounce, face * yaw, 1);
    NSGradient *paw = [[NSGradient alloc]
        initWithStartingColor:[NSColor colorWithRed:1 green:.99 blue:.962 alpha:1]
                  endingColor:[NSColor colorWithRed:.86 green:.83 blue:.8 alpha:1]];
    [paw drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:R(58, 82, 15, 15)]
        relativeCenterPosition:P(-.2, .25)];
    NSShadow *contact = [NSShadow new];
    contact.shadowBlurRadius = 2;
    contact.shadowOffset = NSMakeSize(0, -1.3);
    contact.shadowColor = [NSColor colorWithWhite:0 alpha:.24];
    [contact set];
    place(15, 87, 1, 1);
    NSAffineTransform *a = [NSAffineTransform transform];
    [a rotateByDegrees:17];
    [a concat];
    [paw drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:R(-23, -9, 46, 18)]
        relativeCenterPosition:P(.17, .35)];
    end();
    end();
  }
  if (turn > 0 && turn < 1)
    for (int j = 0; j < 7; j++) {
      double z = sin(M_PI * turn);
      oval(car + 65 * cos(j * .9), base + 45 + 20 * sin(j * .9), 115 * z, 93 * z,
           [NSColor colorWithWhite:.99 alpha:.94]);
    }
  int num = (int)_icons.count;
  double grip = 10 + 2.4 * (num - 1);
  if (t < 3.7399) {
    double z = (1 - .14 * pick) * (1 - step(u, .77, 1));
    place(fx, fy, z, z);
    NSAffineTransform *a = [NSAffineTransform transform];
    [a rotateByDegrees:-360 * u * side + pick * (1 - u) * (9 + moving * 5 * sin(17 * t))];
    [a concat];
    int n = (int)_icons.count;
    for (int i = 0; i < n; i++) {
      double angle = i - (n - 1) * .5;
      place(angle * 6, (n - i - 1) * 1.8, 1, 1);
      NSAffineTransform *r = [NSAffineTransform transform];
      [r rotateByDegrees:-angle * 7];
      [r concat];
      NSShadow *sh = [NSShadow new];
      sh.shadowBlurRadius = 3;
      sh.shadowOffset = NSMakeSize(0, -1);
      sh.shadowColor = [NSColor colorWithWhite:0 alpha:.29];
      [sh set];
      [_icons[i] drawInRect:R(-21, -21, 42, 42)];
      end();
    }
    end();
  }
  if (t < 3.7399 && _count > 1) {
    double z = (1 - .14 * pick) * (1 - step(u, .77, 1));
    place(fx, fy, z, z);
    NSAffineTransform *a = [NSAffineTransform transform];
    [a rotateByDegrees:-360 * u * side + pick * (1 - u) * (9 + moving * 5 * sin(17 * t))];
    [a concat];
    if (_count > 1) {
      NSString *str = @(_count).stringValue;
      NSDictionary *attrs = @{
        NSFontAttributeName : [NSFont boldSystemFontOfSize:10],
        NSForegroundColorAttributeName : NSColor.whiteColor
      };
      NSSize size = [str sizeWithAttributes:attrs];
      double w = MAX(16, size.width + 7);
      [NSColor.systemBlueColor setFill];
      [[NSBezierPath bezierPathWithRoundedRect:R(-grip - 13 - w / 2, 11, w, 16)
                                       xRadius:10
                                       yRadius:10] fill];
      [str drawAtPoint:P(-grip - 13 - size.width / 2, 19 - size.height / 2) withAttributes:attrs];
    }
    end();
  }
  if (!ride) {
    BOOL returning = t > 3.48 && t < 4.04;
    int row = t >= 4.04 ? 0 : returning ? 1 : (t > 3.20 ? 3 : 0);
    int col = returning  ? (int)((t - 3.48) * 32 / .56) % 32
              : row == 3 ? (int)((t - 3.20) * 10) % 4
                         : 0;
    [NSGraphicsContext saveGraphicsState];
    if (lift < .23) {
      NSAffineTransform *align = [NSAffineTransform transform];
      [align translateXBy:car yBy:base];
      [align scaleXBy:face yBy:1];
      [align concat];
      NSBezierPath *lip = [NSBezierPath bezierPath];
      [lip moveToPoint:P(-160, 73)];
      [lip lineToPoint:P(28, 73)];
      [lip lineToPoint:P(28, 80)];
      [lip curveToPoint:P(54, 107) controlPoint1:P(28, 96) controlPoint2:P(37, 107)];
      [lip lineToPoint:P(120, 107)];
      [lip lineToPoint:P(120, 330)];
      [lip lineToPoint:P(-160, 330)];
      [lip closePath];
      [lip addClip];
      [align invert];
      [align concat];
    }
    place(bx, by, returning ? -d : 1, 1);
    NSAffineTransform *a = [NSAffineTransform transform];
    [a rotateByDegrees:returning ? 7 * moving : moving * 4 * sin(t * 19)];
    [a concat];
    [self pose:row col:col x:0 y:0];
    end();
    end();
  }
  if (t > 3.66 && t < 4.06)
    for (int i = 0; i < 7; i++) {
      double v = (t - 3.66) / .4;
      oval(dx + 40 * cos(i * .9) * v, dy + 48 * v + 26 * sin(i * .9) * v, 6 * sin(v * M_PI),
           6 * sin(v * M_PI), NSColor.systemYellowColor);
    }
  end();
}
@end
#import <ServiceManagement/ServiceManagement.h>
static NSInteger bearSize(void) {
  NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
  NSInteger s = [d integerForKey:@"BearPercent"];
  return s >= 50 && s <= 800 ? s : 100;
}
extern void setFolders(int);
extern void setDance(int, int, int);
@interface Controller : NSObject <NSApplicationDelegate>
@end
@implementation Controller {
  NSMutableArray *windows, *batch, *queue;
  CADisplayLink *timer;
  NSTimer *debounce;
  NSMutableDictionary *observed;
  BOOL outbound, listening;
  double begin, next, lastClick, contextTime;
  NSMutableDictionary *sources, *sets;
  NSArray *roots;
  NSPoint click, pickup, goal;
  NSRect source;
  id monitor;
  NSWindow *panel;
  NSTextField *detail;
  NSButton *folder, *shuffle, *blue;
  NSTextField *folderInfo;
  NSString *folderMessage;
  BOOL busy;
  NSButton *primary, *setup, *top, *dance, *cart, *loginBox;
  NSSegmentedControl *mode;
  NSSlider *big;
  NSTextField *percent;
  NSInteger available;
  int plays;
  NSInteger total;
  NSArray *icons;
}
- (void)applicationDidFinishLaunching:(NSNotification *)n {
  if ([NSRunningApplication
          runningApplicationsWithBundleIdentifier:NSBundle.mainBundle.bundleIdentifier]
          .count > 1) {
    [NSApp terminate:nil];
    return;
  }
  windows = [NSMutableArray new];
  batch = [NSMutableArray new];
  queue = [NSMutableArray new];
  observed = [NSMutableDictionary new];
  sources = [NSMutableDictionary new];
  sets = [NSMutableDictionary new];
  roots = @[
    [NSHomeDirectory() stringByAppendingPathComponent:@".Trash"],
    [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Mobile Documents/.Trash"]
  ];
  available = roots.count;
  for (NSString *event in @[
         NSWorkspaceDidWakeNotification, NSWorkspaceSessionDidBecomeActiveNotification,
         NSWorkspaceDidMountNotification, NSWorkspaceDidUnmountNotification
       ])
    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self
                                                       selector:@selector(resume:)
                                                           name:event
                                                         object:nil];
  [[NSNotificationCenter defaultCenter]
      addObserver:self
         selector:@selector(changed:)
             name:NSApplicationDidChangeScreenParametersNotification
           object:nil];
  NSUserDefaults *prefs = NSUserDefaults.standardUserDefaults;
  [prefs registerDefaults:@{@"DanceOn" : @YES, @"CartOn" : @YES, @"FolderOn" : @NO}];
  [NSNotificationCenter.defaultCenter addObserver:self
                                         selector:@selector(folderStatus:)
                                             name:@"FolderStatus"
                                           object:nil];
  setFolders([prefs boolForKey:@"FolderOn"]);
  if ([prefs boolForKey:@"CartOn"]) [self startCart];
  setDance([prefs boolForKey:@"DanceOn"], (int)bearSize(), [prefs boolForKey:@"AlwaysTop"]);
  if (![prefs boolForKey:@"ToolboxSeen"]) {
    [prefs setBool:YES forKey:@"ToolboxSeen"];
    [self panel];
  } else if (![NSProcessInfo.processInfo.arguments containsObject:@"--silent"]) {
    NSAppleEventDescriptor *event = NSAppleEventManager.sharedAppleEventManager.currentAppleEvent;
    if ([[event paramDescriptorForKeyword:keyAEPropData] enumCodeValue] != keyAELaunchedAsLogInItem)
      [self panel];
  }
  [self update];
}
- (void)startCart {
  if (monitor) return;
  monitor = [NSEvent
      addGlobalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown
                                    handler:^(NSEvent *e) {
                                      if (![NSWorkspace.sharedWorkspace.frontmostApplication
                                                  .bundleIdentifier isEqual:@"com.apple.finder"])
                                        return;
                                      double now = NSProcessInfo.processInfo.systemUptime;
                                      BOOL context = e.type == NSEventTypeRightMouseDown ||
                                                     (e.modifierFlags & NSEventModifierFlagControl);
                                      if (!context && self->contextTime > 0 &&
                                          now - self->contextTime < 30) {
                                        self->contextTime = 0;
                                        return;
                                      }
                                      self->click = NSEvent.mouseLocation;
                                      self->lastClick = now;
                                      self->contextTime = context ? now : 0;
                                    }];
  listening = NO;
  [self watch];
  listening = YES;
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)flag {
  [self panel];
  return NO;
}
- (void)preview {
  if (timer) return;
  NSScreen *screen = panel.screen ?: NSScreen.mainScreen;
  pickup = P(NSMidX(screen.visibleFrame), NSMidY(screen.visibleFrame));
  outbound = NO;
  total = 1;
  icons = @[ [NSWorkspace.sharedWorkspace iconForFile:@"/System/Library"] ];
  [self play];
}
- (void)exitBear {
  [NSApp terminate:nil];
}
- (void)settings {
  if (!sets[roots.firstObject]) {
    [NSWorkspace.sharedWorkspace
        activateFileViewerSelectingURLs:@[ NSBundle.mainBundle.bundleURL ]];
    [NSWorkspace.sharedWorkspace
        openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?"
                                     @"Privacy_AllFiles"]];
  } else if (!AXIsProcessTrusted()) {
    AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)
                                      @{(__bridge NSString *)kAXTrustedCheckOptionPrompt : @YES});
    [NSWorkspace.sharedWorkspace
        openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?"
                                     @"Privacy_Accessibility"]];
  } else
    [SMAppService openSystemSettingsLoginItems];
}
- (void)refreshPanel {
  if (!panel) return;
  loginBox.state = SMAppService.mainAppService.status == SMAppServiceStatusEnabled;
  BOOL on = cart.state == 1;
  BOOL missing = on && (!sets[roots.firstObject]);
  detail.stringValue = !on                        ? @"已关闭"
                       : !sets.count              ? @"需要完全磁盘访问权限"
                       : !sets[roots.firstObject] ? @"监听部分废纸篓，需允许本机访问"
                       : sets[roots[1]]           ? @"本机和 iCloud · 移入、移出、清空"
                                                  : @"本机废纸篓 · 移入、移出、清空";
  detail.textColor = missing ? NSColor.systemOrangeColor : NSColor.secondaryLabelColor;
  setup.hidden = !missing;
  mode.enabled = big.enabled = top.enabled = dance.state == 1;
}
- (void)modeChanged:(NSSegmentedControl *)sender {
  [NSUserDefaults.standardUserDefaults setBool:sender.selectedSegment == 1 forKey:@"RandomDance"];
  setDance(dance.state == 1, (int)bearSize(), top.state == 1);
}
- (void)sizeChanged:(NSSlider *)sender {
  int value = 50 + 25 * sender.intValue;
  if (value == bearSize()) return;
  [NSUserDefaults.standardUserDefaults setInteger:value forKey:@"BearPercent"];
  percent.stringValue = [NSString stringWithFormat:@"%d%%", value];
  setDance(dance.state == 1, value, top.state == 1);
}
- (void)folderStatus:(NSNotification *)note {
  folderMessage = note.object;
  busy = [note.userInfo[@"busy"] boolValue];
  folderInfo.stringValue = folderMessage;
  shuffle.enabled = blue.enabled = !busy;
}
- (void)blueFolders {
  shuffle.enabled = blue.enabled = NO;
  setFolders(3);
}
- (void)shuffleFolders {
  shuffle.enabled = blue.enabled = NO;
  setFolders(2);
}
- (void)change:(NSButton *)b {
  if (b == loginBox) {
    NSError *err = nil;
    if (b.state == 1)
      [SMAppService.mainAppService registerAndReturnError:&err];
    else
      [SMAppService.mainAppService unregisterAndReturnError:&err];
    if (err || SMAppService.mainAppService.status == SMAppServiceStatusRequiresApproval)
      [SMAppService openSystemSettingsLoginItems];
    [self refreshPanel];
    return;
  }
  [NSUserDefaults.standardUserDefaults setBool:b.state == 1 forKey:b.identifier];
  if (b == folder) {
    setFolders(b.state == 1);
    return;
  }
  if (b == cart) {
    if (b.state == 1) {
      [self startCart];
    } else {
      if (monitor) [NSEvent removeMonitor:monitor];
      monitor = nil;
      for (dispatch_source_t s in sources.allValues) dispatch_source_cancel(s);
      [observed removeAllObjects];
      [queue removeAllObjects];
      listening = NO;
      [sources removeAllObjects];
      [sets removeAllObjects];
      [debounce invalidate];
      [timer invalidate];
      timer = nil;
      for (NSWindow *w in windows) [w orderOut:nil];
      [windows removeAllObjects];
      [batch removeAllObjects];
      icons = nil;
      lastClick = contextTime = 0;
    }
  } else
    setDance(dance.state == 1, (int)bearSize(), top.state == 1);
  [self refreshPanel];
  [self update];
}
- (NSButton *)check:(NSString *)title key:(NSString *)key frame:(NSRect)f {
  NSButton *b = [NSButton checkboxWithTitle:title target:self action:@selector(change:)];
  b.identifier = key;
  b.frame = f;
  b.state = [NSUserDefaults.standardUserDefaults boolForKey:key];
  [panel.contentView addSubview:b];
  return b;
}
- (void)label:(NSString *)text frame:(NSRect)f size:(int)size {
  NSTextField *l = [NSTextField labelWithString:text];
  l.frame = f;
  l.font = size > 16 ? [NSFont boldSystemFontOfSize:size] : [NSFont systemFontOfSize:size];
  if (size < 16) l.textColor = NSColor.secondaryLabelColor;
  [panel.contentView addSubview:l];
}
- (void)panel {
  [self watch];
  if (!panel) {
    panel =
        [[NSWindow alloc] initWithContentRect:R(0, 0, 476, 530)
                                    styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                                              NSWindowStyleMaskFullSizeContentView
                                      backing:NSBackingStoreBuffered
                                        defer:NO];
    panel.releasedWhenClosed = NO;
    panel.titlebarAppearsTransparent = YES;
    panel.titleVisibility = NSWindowTitleHidden;
    panel.movableByWindowBackground = YES;
    panel.title = @"Jock Bear";
    panel.appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua];
    panel.backgroundColor = [NSColor colorWithSRGBRed:1 green:.965 blue:.897 alpha:1];
    NSView *content = panel.contentView;
    NSImageView *logo = [NSImageView imageViewWithImage:NSApp.applicationIconImage];
    logo.frame = R(20, 426, 78, 78);
    logo.imageScaling = NSImageScaleProportionallyUpOrDown;
    [content addSubview:logo];
    [self label:panel.title frame:R(108, 461, 320, 30) size:22];
    [self label:@"勾选即启用，关掉面板也会继续运行" frame:R(109, 437, 330, 21) size:13];
    for (int y = 0; y < 3; y++) {
      NSBox *box = [NSBox new];
      box.boxType = NSBoxCustom;
      box.cornerRadius = 13;
      box.borderWidth = 1;
      box.borderColor = [NSColor colorWithSRGBRed:.90 green:.83 blue:.73 alpha:1];
      box.fillColor = [NSColor colorWithWhite:1 alpha:.88];
      box.frame = y == 2 ? R(22, 60, 432, 96) : y ? R(22, 321, 432, 92) : R(22, 168, 432, 141);
      [content addSubview:box];
    }
    cart = [self check:@"自嘲熊搬运工" key:@"CartOn" frame:R(41, 372, 205, 24)];
    dance = [self check:@"桌面跳舞" key:@"DanceOn" frame:R(41, 269, 133, 24)];
    cart.font = dance.font = [NSFont boldSystemFontOfSize:15];
    detail = [NSTextField labelWithString:@""];
    detail.frame = R(62, 339, 256, 21);
    detail.font = [NSFont systemFontOfSize:13];
    [content addSubview:detail];
    primary = [NSButton buttonWithTitle:@"预览动画" target:self action:@selector(preview)];
    primary.frame = R(335, 368, 102, 32);
    [content addSubview:primary];
    setup = [NSButton buttonWithTitle:@"权限设置" target:self action:@selector(settings)];
    setup.frame = R(335, 332, 102, 32);
    [content addSubview:setup];
    [self label:@"模式" frame:R(43, 227, 45, 23) size:13];
    mode = [NSSegmentedControl segmentedControlWithLabels:@[ @"从左到右", @"全屏随机" ]
                                             trackingMode:NSSegmentSwitchTrackingSelectOne
                                                   target:self
                                                   action:@selector(modeChanged:)];
    mode.frame = R(83, 222, 245, 31);
    mode.selectedSegment = [NSUserDefaults.standardUserDefaults boolForKey:@"RandomDance"] ? 1 : 0;
    [content addSubview:mode];
    [self label:@"大小" frame:R(43, 186, 46, 24) size:13];
    big = [NSSlider sliderWithValue:(bearSize() - 50) / 25
                           minValue:0
                           maxValue:30
                             target:self
                             action:@selector(sizeChanged:)];
    big.numberOfTickMarks = 31;
    big.allowsTickMarkValuesOnly = YES;
    big.continuous = YES;
    big.frame = R(83, 185, 194, 26);
    [content addSubview:big];
    percent = [NSTextField labelWithString:[NSString stringWithFormat:@"%ld%%", (long)bearSize()]];
    percent.frame = R(285, 186, 60, 24);
    percent.font = [NSFont monospacedDigitSystemFontOfSize:14 weight:NSFontWeightMedium];
    [content addSubview:percent];
    top = [self check:@"显示在窗口上方" key:@"AlwaysTop" frame:R(188, 269, 155, 23)];
    NSImageView *pic = [NSImageView imageViewWithImage:[NSImage imageNamed:@"130"]];
    pic.frame = R(342, 189, 96, 102);
    pic.imageScaling = NSImageScaleProportionallyUpOrDown;
    [content addSubview:pic];
    folder = [self check:@"新建文件夹自动换图标" key:@"FolderOn" frame:R(41, 115, 231, 25)];
    folder.font = dance.font;
    shuffle = [NSButton buttonWithTitle:@"桌面随机" target:self action:@selector(shuffleFolders)];
    shuffle.frame = R(239, 110, 99, 34);
    shuffle.enabled = !busy;
    [content addSubview:shuffle];
    blue = [NSButton buttonWithTitle:@"桌面全蓝" target:self action:@selector(blueFolders)];
    blue.frame = R(339, 110, 99, 34);
    blue.enabled = !busy;
    [content addSubview:blue];
    [self label:@"按钮仅更换桌面第一层文件夹" frame:R(62, 90, 225, 19) size:12];
    folderInfo = [NSTextField labelWithString:folderMessage ?: @"正在检查…"];
    folderInfo.frame = R(62, 69, 246, 19);
    folderInfo.font = [NSFont systemFontOfSize:12];
    folderInfo.textColor = NSColor.secondaryLabelColor;
    [content addSubview:folderInfo];
    NSArray *thumbs = @[ @"Mix/01-蜜桃-01", @"Mix/02-薄荷-02", @"Blue/24-纯蓝-00" ];
    for (int k = 0; k < 3; k++) {
      NSString *path = [NSBundle.mainBundle.resourcePath
          stringByAppendingPathComponent:[NSString
                                             stringWithFormat:@"FolderIcons/%@.png", thumbs[k]]];
      NSImageView *thumb =
          [NSImageView imageViewWithImage:[[NSImage alloc] initWithContentsOfFile:path]];
      thumb.frame = R(304 + 42 * k, 68, 40, 38);
      thumb.imageScaling = NSImageScaleProportionallyUpOrDown;
      [content addSubview:thumb];
    }
    loginBox = [self check:@"登录时启动" key:@"Login" frame:R(26, 19, 140, 23)];
    NSButton *quit = [NSButton buttonWithTitle:@"退出全部" target:self action:@selector(exitBear)];
    quit.frame = R(351, 14, 104, 33);
    [content addSubview:quit];
    [panel center];
  }
  [self refreshPanel];
  [NSApp activateIgnoringOtherApps:YES];
  [panel makeKeyAndOrderFront:nil];
}
- (void)resume:(NSNotification *)n {
  [self watch];
  [self refreshPanel];
}
- (void)applicationDidBecomeActive:(NSNotification *)n {
  if (panel.visible) {
    [self resume:n];
    [self update];
  }
}
- (void)changed:(id)n {
  next = 0;
  if (timer) [self makeWindows];
}
- (void)update {
  [NSUserDefaults.standardUserDefaults setObject:@[
    @(sets.count), @(AXIsProcessTrusted()), @(SMAppService.mainAppService.status), @(plays),
    @(total), @(sets[roots.firstObject] != nil)
  ]
                                          forKey:@"Diagnostics"];
}
- (NSArray *)trashRoots {
  NSMutableArray *paths = [NSMutableArray
      arrayWithObjects:[NSHomeDirectory() stringByAppendingPathComponent:@".Trash"],
                       [NSHomeDirectory()
                           stringByAppendingPathComponent:@"Library/Mobile Documents/.Trash"],
                       nil];
  NSArray *volumes = [NSFileManager.defaultManager
      mountedVolumeURLsIncludingResourceValuesForKeys:@[ NSURLVolumeIsReadOnlyKey ]
                                              options:NSVolumeEnumerationSkipHiddenVolumes];
  for (NSURL *url in volumes) {
    if (![url.path hasPrefix:@"/Volumes/"]) continue;
    NSNumber *ro = nil;
    [url getResourceValue:&ro forKey:NSURLVolumeIsReadOnlyKey error:nil];
    if (!ro.boolValue)
      [paths addObject:[url.path stringByAppendingFormat:@"/.Trashes/%u", getuid()]];
  }
  return paths;
}
- (NSSet *)snapshot:(NSString *)path {
  NSArray *files = [NSFileManager.defaultManager contentsOfDirectoryAtPath:path error:nil];
  if (!files) return nil;
  NSMutableSet *items = [NSMutableSet setWithArray:files];
  [items
      minusSet:[NSSet setWithArray:@[ @".DS_Store", @".localized", @".DocumentRevisions-V100" ]]];
  return items;
}
- (void)drop:(NSString *)path {
  dispatch_source_t src = sources[path];
  if (src) dispatch_source_cancel(src);
  sources[path] = nil;
  sets[path] = nil;
  observed[path] = nil;
}
- (void)watch {
  if (![NSUserDefaults.standardUserDefaults boolForKey:@"CartOn"]) return;
  roots = [self trashRoots];
  for (NSString *p in sources.allKeys)
    if (![roots containsObject:p]) [self drop:p];
  for (NSString *path in roots) {
    if (sources[path] && sets[path]) continue;
    NSSet *files = [self snapshot:path];
    NSString *actual = path;
    if (!files) {
      if (![path hasPrefix:@"/Volumes/"]) continue;
      actual = path.stringByDeletingLastPathComponent;
      if (![NSFileManager.defaultManager fileExistsAtPath:actual])
        actual = actual.stringByDeletingLastPathComponent;
    }
    if ([observed[path] isEqual:actual]) continue;
    BOOL pending = observed[path] != nil;
    [self drop:path];
    int fd = open(actual.fileSystemRepresentation, O_EVTONLY);
    if (fd < 0) continue;
    dispatch_source_t src =
        dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, fd,
                               DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE |
                                   DISPATCH_VNODE_RENAME | DISPATCH_VNODE_REVOKE,
                               dispatch_get_main_queue());
    sources[path] = src;
    observed[path] = actual;
    if (files) sets[path] = (listening && pending) ? [NSSet set] : files;
    dispatch_source_set_cancel_handler(src, ^{
      close(fd);
    });
    dispatch_source_set_event_handler(src, ^{
      if (![self->observed[path] isEqual:actual]) return;
      dispatch_source_t active = self->sources[path];
      if (!active) return;
      if (dispatch_source_get_data(active) &
          (DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_REVOKE)) {
        if (self->sets[path] && [NSFileManager.defaultManager
                                    fileExistsAtPath:path.stringByDeletingLastPathComponent]) {
          [self record:self->sets[path] root:path removed:YES];
        }
        [self drop:path];
        [self performSelector:@selector(watch) withObject:nil afterDelay:.45];
        [self refreshPanel];
        return;
      }
      if (!self->sets[path]) {
        [self watch];
        return;
      }
      [self scan:path];
    });
    dispatch_resume(src);
    if (files) [self scan:path];
  }
  [self refreshPanel];
  [self update];
}
- (void)record:(NSSet *)changes root:(NSString *)root removed:(BOOL)removed {
  if (!changes.count) return;
  NSMutableDictionary *item = batch.lastObject;
  if (!item || [item[@"removed"] boolValue] != removed) {
    NSPoint pt = lastClick > 0 && NSProcessInfo.processInfo.systemUptime - lastClick < 15
                     ? click
                     : NSEvent.mouseLocation;
    item = [@{
      @"removed" : @(removed),
      @"point" : [NSValue valueWithPoint:pt],
      @"icons" : [NSMutableArray array],
      @"count" : @0
    } mutableCopy];
    [batch addObject:item];
  }
  item[@"count"] = @([item[@"count"] integerValue] + changes.count);
  NSMutableArray *pics = item[@"icons"];
  for (NSString *name in changes) {
    if (pics.count >= 5) break;
    NSString *file = [root stringByAppendingPathComponent:name];
    NSImage *im =
        removed ? [NSWorkspace.sharedWorkspace
                      iconForContentType:([UTType typeWithFilenameExtension:name.pathExtension]
                                              ?: UTTypeItem)]
                : [NSWorkspace.sharedWorkspace iconForFile:file];
    [pics addObject:im ?: [NSImage imageNamed:NSImageNameTrashEmpty]];
  }
  [debounce invalidate];
  debounce = [NSTimer scheduledTimerWithTimeInterval:.20
                                             repeats:NO
                                               block:^(NSTimer *t) {
                                                 [self flush];
                                               }];
}
- (void)scan:(NSString *)path {
  NSSet *before = sets[path];
  if (!before) return;
  NSSet *now = [self snapshot:path];
  if (!now) {
    [self drop:path];
    [self performSelector:@selector(watch) withObject:nil afterDelay:.5];
    return;
  }
  NSMutableSet *added = [now mutableCopy], *gone = [before mutableCopy];
  [added minusSet:before];
  [gone minusSet:now];
  sets[path] = now;
  [self record:gone root:path removed:YES];
  [self record:added root:path removed:NO];
}
- (void)flush {
  [queue addObjectsFromArray:batch];
  [batch removeAllObjects];
  lastClick = contextTime = 0;
  [self playNext];
}
- (void)playNext {
  if (timer || !queue.count) return;
  NSDictionary *item = queue.firstObject;
  [queue removeObjectAtIndex:0];
  pickup = [item[@"point"] pointValue];
  icons = item[@"icons"];
  total = [item[@"count"] integerValue];
  outbound = [item[@"removed"] boolValue];
  plays++;
  [self play];
  [self update];
}
- (void)makeWindows {
  for (NSWindow *w in windows) [w orderOut:nil];
  [windows removeAllObjects];
  source = NSZeroRect;
  for (NSScreen *s in NSScreen.screens) {
    if (NSPointInRect(pickup, s.frame)) source = s.frame;
    NSWindow *w = [[NSWindow alloc] initWithContentRect:s.frame
                                              styleMask:NSWindowStyleMaskBorderless
                                                backing:NSBackingStoreBuffered
                                                  defer:NO];
    w.opaque = NO;
    w.backgroundColor = NSColor.clearColor;
    w.hasShadow = NO;
    w.ignoresMouseEvents = YES;
    w.level = NSStatusWindowLevel + 1;
    w.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces |
                           NSWindowCollectionBehaviorFullScreenAuxiliary |
                           NSWindowCollectionBehaviorIgnoresCycle;
    Stage *v = [[Stage alloc] initWithFrame:w.contentView.bounds];
    w.contentView = v;
    v.origin = s.frame.origin;
    [windows addObject:w];
    [w orderFrontRegardless];
  }
  if (NSIsEmptyRect(source)) {
    source = NSScreen.mainScreen.frame;
    pickup = P(NSMidX(source), NSMidY(source));
  }
}
- (void)play {
  [timer invalidate];
  [self makeWindows];
  begin = CACurrentMediaTime();
  next = 0;
  [self tick];
  NSScreen *screen = NSScreen.mainScreen;
  for (NSScreen *s in NSScreen.screens)
    if (NSPointInRect(pickup, s.frame)) screen = s;
  timer = [screen displayLinkWithTarget:self selector:@selector(syncFrame:)];
  timer.preferredFrameRateRange = CAFrameRateRangeMake(30, 60, 60);
  [timer addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}
- (void)syncFrame:(CADisplayLink *)link {
  [self tick];
}
- (void)tick {
  double elapsed = CACurrentMediaTime() - begin;
  double t = elapsed < 1.4375   ? elapsed * .8
             : elapsed < 5.2375 ? elapsed - .2875
                                : 4.95 + (elapsed - 5.2375) * .8;
  if (t >= 6) {
    [timer invalidate];
    timer = nil;
    for (NSWindow *w in windows) [w orderOut:nil];
    [windows removeAllObjects];
    icons = nil;
    [self playNext];
    return;
  }
  if (t >= next && (next == 0 || t >= 1.85) && t < 2.22) {
    NSPoint pt;
    NSScreen *scr = nil;
    if (target(&pt))
      for (NSScreen *s in NSScreen.screens)
        if (NSPointInRect(pt, s.frame)) {
          scr = s;
          break;
        }
    if (!scr) {
      scr = NSScreen.mainScreen;
      for (NSScreen *s in NSScreen.screens)
        if (NSMinY(s.visibleFrame) - NSMinY(s.frame) > 25) {
          scr = s;
          break;
        }
      pt = P(NSMaxX(scr.frame) - scr.frame.size.width * .105,
             NSMinY(scr.frame) + MAX(26, (NSMinY(scr.visibleFrame) - NSMinY(scr.frame)) * .53));
    }
    goal = pt;
    next = t + .16;
  }
  for (NSWindow *w in windows) {
    Stage *v = (Stage *)w.contentView;
    v.t = outbound ? 5.999 - t : t;
    v.pickup = pickup;
    v.source = source;
    v.goal = goal;
    v.icons = icons;
    v.count = total;
    [v scheduleFrame];
  }
}
@end
int main() {
  @autoreleasepool {
    NSApplication *app = [NSApplication sharedApplication];
    Controller *ctl = [Controller new];
    app.delegate = ctl;
    [app run];
    [ctl description];
  }
  return 0;
}