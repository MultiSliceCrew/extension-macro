package extension.macro.apple;

@:build(extension.macro.ObjC.build())
class Haptics
{
  public static function impact(style:ImpactStyle = MEDIUM, intensity:Float = 1):Void
  {
    nativeImpact(style, Math.min(Math.max(intensity, 0), 1));
  }

  public static function notification(type:NotificationType = SUCCESS):Void
  {
    nativeNotification(type);
  }

  public static function selection():Void
  {
    nativeSelection();
  }

  @:objc.ios('
  UIImpactFeedbackStyle value = UIImpactFeedbackStyleMedium;
  if (style == 0) value = UIImpactFeedbackStyleLight;
  else if (style == 2) value = UIImpactFeedbackStyleHeavy;
  else if (style == 3)
  {
    if (@available(iOS 13.0, *)) value = UIImpactFeedbackStyleSoft;
  }
  else if (style == 4)
  {
    if (@available(iOS 13.0, *)) value = UIImpactFeedbackStyleRigid;
  }
  UIImpactFeedbackGenerator *generator = [[UIImpactFeedbackGenerator alloc] initWithStyle:value];
  [generator prepare];
  if (@available(iOS 13.0, *)) [generator impactOccurredWithIntensity:(CGFloat)intensity];
  else [generator impactOccurred];
  ')
  @:objc.mac('
  NSHapticFeedbackPattern pattern = style >= 2 ? NSHapticFeedbackPatternLevelChange : NSHapticFeedbackPatternGeneric;
  [[NSHapticFeedbackManager defaultPerformer] performFeedbackPattern:pattern performanceTime:NSHapticFeedbackPerformanceTimeNow];
  ')
  static function nativeImpact(style:Int, intensity:Float):Void;

  @:objc.ios('
  UINotificationFeedbackType value = type == 0 ? UINotificationFeedbackTypeSuccess : (type == 1 ? UINotificationFeedbackTypeWarning : UINotificationFeedbackTypeError);
  UINotificationFeedbackGenerator *generator = [[UINotificationFeedbackGenerator alloc] init];
  [generator prepare];
  [generator notificationOccurred:value];
  ')
  @:objc.mac('
  [[NSHapticFeedbackManager defaultPerformer] performFeedbackPattern:NSHapticFeedbackPatternGeneric performanceTime:NSHapticFeedbackPerformanceTimeNow];
  ')
  static function nativeNotification(type:Int):Void;

  @:objc.ios('
  UISelectionFeedbackGenerator *generator = [[UISelectionFeedbackGenerator alloc] init];
  [generator prepare];
  [generator selectionChanged];
  ')
  @:objc.mac('
  [[NSHapticFeedbackManager defaultPerformer] performFeedbackPattern:NSHapticFeedbackPatternAlignment performanceTime:NSHapticFeedbackPerformanceTimeNow];
  ')
  static function nativeSelection():Void;
}

enum abstract ImpactStyle(Int) to Int
{
  var LIGHT = 0;
  var MEDIUM = 1;
  var HEAVY = 2;
  var SOFT = 3;
  var RIGID = 4;
}

enum abstract NotificationType(Int) to Int
{
  var SUCCESS = 0;
  var WARNING = 1;
  var ERROR = 2;
}
