package extension.macro.apple;

typedef SafeAreaInsets =
{
  var top:Float;
  var left:Float;
  var bottom:Float;
  var right:Float;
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
}
