package extension.macro.apple;

@:build(extension.macro.ObjC.build())
class Appearance
{
  @:objc.ios('
  if (@available(iOS 13.0, *)) return [UITraitCollection currentTraitCollection].userInterfaceStyle == UIUserInterfaceStyleDark;
  return false;
  ')
  @:objc.mac('
  if (@available(macOS 10.14, *))
  {
    NSAppearanceName name = [NSApp.effectiveAppearance bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]];
    return [name isEqualToString:NSAppearanceNameDarkAqua];
  }
  return false;
  ')
  public static function isDarkMode():Bool;

  @:objc.ios('return UIAccessibilityIsReduceMotionEnabled();')
  @:objc.mac('return [[NSWorkspace sharedWorkspace] accessibilityDisplayShouldReduceMotion];')
  public static function reduceMotion():Bool;

  @:objc.ios('return [[NSLocale preferredLanguages] firstObject];')
  @:objc.mac('return [[NSLocale preferredLanguages] firstObject];')
  public static function language():Null<String>;

  @:objc.ios('return UIAccessibilityDarkerSystemColorsEnabled();')
  @:objc.mac('return [NSWorkspace sharedWorkspace].accessibilityDisplayShouldIncreaseContrast;')
  public static function increaseContrast():Bool;

  @:objc.ios('return UIAccessibilityIsReduceTransparencyEnabled();')
  @:objc.mac('return [NSWorkspace sharedWorkspace].accessibilityDisplayShouldReduceTransparency;')
  public static function reduceTransparency():Bool;

  @:objc.ios('
  if (@available(iOS 11.0, *)) return [[UIFontMetrics defaultMetrics] scaledValueForValue:100] / 100.0;
  return 1;
  ')
  public static function textScale():Float
  {
    return 1;
  }

  @:objc.mac('
  if (@available(macOS 10.14, *))
  {
    NSColor *color = [[NSColor controlAccentColor] colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
    if (color != nil) return ((int)(color.redComponent * 255 + 0.5) << 16) | ((int)(color.greenComponent * 255 + 0.5) << 8) | (int)(color.blueComponent * 255 + 0.5);
  }
  return 0x007AFF;
  ')
  public static function accentColor():Int
  {
    return 0x007AFF;
  }

  @:objc.mac('
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    [[NSDistributedNotificationCenter defaultCenter] addObserverForName:@"AppleInterfaceThemeChangedNotification" object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
      NSString *style = [[NSUserDefaults standardUserDefaults] stringForKey:@"AppleInterfaceStyle"];
      em_emit_ns(@"appearance.change", [style isEqualToString:@"Dark"] ? @"dark" : @"light");
    }];
  });
  ')
  @:objc.ios('
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    __block bool dark = false;
    if (@available(iOS 13.0, *)) dark = [UIScreen mainScreen].traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
      if (@available(iOS 13.0, *))
      {
        bool now = [UIScreen mainScreen].traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
        if (now == dark) return;
        dark = now;
        em_emit_ns(@"appearance.change", now ? @"dark" : @"light");
      }
    }];
  });
  ')
  public static function watch():Void;
}
