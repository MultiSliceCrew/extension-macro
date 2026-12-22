package extension.macro.apple;

typedef SafeAreaInsets =
{
  var top:Float;
  var left:Float;
  var bottom:Float;
  var right:Float;
}

typedef ScreenSize =
{
  var width:Float;
  var height:Float;
}

typedef ScreenInfo =
{
  var name:String;
  var width:Float;
  var height:Float;
  var scale:Float;
  var refreshRate:Int;
  var main:Bool;
}

@:build(extension.macro.ObjC.build())
class Screen
{
  public static function safeArea():SafeAreaInsets
  {
    return {
      top: nativeSafeArea(0),
      left: nativeSafeArea(1),
      bottom: nativeSafeArea(2),
      right: nativeSafeArea(3)
    };
  }

  public static function safeAreaPixels():SafeAreaInsets
  {
    final insets:SafeAreaInsets = safeArea();
    final factor:Float = scale();
    return {
      top: insets.top * factor,
      left: insets.left * factor,
      bottom: insets.bottom * factor,
      right: insets.right * factor
    };
  }

  @:objc.ios('return [UIScreen mainScreen].scale;')
  @:objc.mac('
  NSWindow *window = em_key_window();
  if (window != nil) return window.backingScaleFactor;
  return [NSScreen mainScreen].backingScaleFactor;
  ')
  public static function scale():Float;

  @:objc.ios('return [UIScreen mainScreen].nativeScale;')
  @:objc.mac('
  NSWindow *window = em_key_window();
  if (window != nil) return window.backingScaleFactor;
  return [NSScreen mainScreen].backingScaleFactor;
  ')
  public static function nativeScale():Float;

  public static function size():ScreenSize
  {
    return {width: nativeSize(0), height: nativeSize(1)};
  }

  public static function sizePixels():ScreenSize
  {
    final factor:Float = nativeScale();
    return {width: Math.ffloor(nativeSize(0) * factor), height: Math.ffloor(nativeSize(1) * factor)};
  }

  public static function safeAreaNativePixels():SafeAreaInsets
  {
    final insets:SafeAreaInsets = safeArea();
    final factor:Float = nativeScale();
    return {
      top: insets.top * factor,
      left: insets.left * factor,
      bottom: insets.bottom * factor,
      right: insets.right * factor
    };
  }

  @:objc.ios('
  UIWindow *window = em_key_window();
  CGSize size = window != nil && window.rootViewController != nil ? window.rootViewController.view.bounds.size : [UIScreen mainScreen].bounds.size;
  return axis == 0 ? size.width : size.height;
  ')
  @:objc.mac('
  NSWindow *window = em_key_window();
  NSSize size = window != nil ? window.contentView.bounds.size : [NSScreen mainScreen].frame.size;
  return axis == 0 ? size.width : size.height;
  ')
  static function nativeSize(axis:Int):Float;

  @:objc.ios('
  if (@available(iOS 10.3, *)) return (int)[UIScreen mainScreen].maximumFramesPerSecond;
  return 60;
  ')
  @:objc.mac('
  if (@available(macOS 12.0, *)) return (int)[NSScreen mainScreen].maximumFramesPerSecond;
  return 60;
  ')
  public static function maxRefreshRate():Int;

  @:objc.ios('return [UIScreen mainScreen].brightness;')
  @:objc.mac('return -1;')
  public static function brightness():Float;

  @:objc.ios('
  double value = level < 0 ? 0 : (level > 1 ? 1 : level);
  em_on_main(^{
    [UIScreen mainScreen].brightness = (CGFloat)value;
  });
  ')
  public static function setBrightness(level:Float):Void;

  @:objc.ios('
  em_on_main(^{
    [UIApplication sharedApplication].idleTimerDisabled = enabled;
  });
  ')
  @:objc.mac('
  static id activity = nil;
  if (enabled && activity == nil)
  {
    activity = [[NSProcessInfo processInfo] beginActivityWithOptions:(NSActivityIdleDisplaySleepDisabled | NSActivityUserInitiated) reason:@"Game"];
  }
  else if (!enabled && activity != nil)
  {
    [[NSProcessInfo processInfo] endActivity:activity];
    activity = nil;
  }
  ')
  public static function keepAwake(enabled:Bool):Void;

  @:objc.ios('
  if (@available(iOS 11.0, *))
  {
    UIWindow *window = em_key_window();
    if (window != nil)
    {
      UIEdgeInsets insets = window.safeAreaInsets;
      switch (side)
      {
        case 0: return insets.top;
        case 1: return insets.left;
        case 2: return insets.bottom;
        default: return insets.right;
      }
    }
  }
  return 0;
  ')
  @:objc.mac('
  if (@available(macOS 12.0, *))
  {
    NSScreen *screen = em_key_window().screen;
    if (screen == nil) screen = [NSScreen mainScreen];
    NSEdgeInsets insets = screen.safeAreaInsets;
    switch (side)
    {
      case 0: return insets.top;
      case 1: return insets.left;
      case 2: return insets.bottom;
      default: return insets.right;
    }
  }
  return 0;
  ')
  static function nativeSafeArea(side:Int):Float;

  @:objc.ios('
  UIScreen *screen = [UIScreen mainScreen];
  int refresh = 60;
  if (@available(iOS 10.3, *)) refresh = (int)screen.maximumFramesPerSecond;
  return @[@{@"name": [UIDevice currentDevice].localizedModel ?: @"", @"width": @(screen.bounds.size.width), @"height": @(screen.bounds.size.height), @"scale": @(screen.scale), @"refreshRate": @(refresh), @"main": @YES}];
  ')
  @:objc.mac('
  NSMutableArray *list = [NSMutableArray array];
  NSScreen *current = em_key_window().screen ?: [NSScreen mainScreen];
  for (NSScreen *screen in [NSScreen screens])
  {
    NSString *name = @"";
    int refresh = 60;
    if (@available(macOS 10.15, *)) name = screen.localizedName ?: @"";
    if (@available(macOS 12.0, *)) refresh = (int)screen.maximumFramesPerSecond;
    [list addObject:@{@"name": name, @"width": @(screen.frame.size.width), @"height": @(screen.frame.size.height), @"scale": @(screen.backingScaleFactor), @"refreshRate": @(refresh), @"main": @(screen == current)}];
  }
  return list;
  ')
  public static function screens():Array<ScreenInfo>;

  @:objc.ios('
  if (@available(iOS 16.0, *)) return [UIScreen mainScreen].potentialEDRHeadroom;
  return 1;
  ')
  @:objc.mac('
  NSScreen *screen = em_key_window().screen ?: [NSScreen mainScreen];
  if (@available(macOS 10.15, *)) return screen.maximumPotentialExtendedDynamicRangeColorComponentValue;
  return 1;
  ')
  public static function brightnessHeadroom():Float
  {
    return 1;
  }

  @:objc.available('iOS 11.0')
  @:objc.ios('return [UIScreen mainScreen].captured;')
  public static function isCaptured():Bool;

  @:objc('
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
#if TARGET_OS_IPHONE
    if (@available(iOS 11.0, *))
    {
      [center addObserverForName:UIScreenCapturedDidChangeNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        em_emit_ns(@"screen.captured", [UIScreen mainScreen].captured ? @"1" : @"0");
      }];
    }
#else
    [center addObserverForName:NSApplicationDidChangeScreenParametersNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
      em_emit_ns(@"screen.change", @"");
    }];
#endif
  });
  ')
  public static function watch():Void;
}
