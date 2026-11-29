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
}
