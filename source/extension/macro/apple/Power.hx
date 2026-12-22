package extension.macro.apple;

@:build(extension.macro.ObjC.build())
@:objc.code('
static id em_power_activity = nil;

API_AVAILABLE(ios(11.0), macos(10.10.3))
static NSString *em_power_thermal_name(NSProcessInfoThermalState state)
{
  switch (state)
  {
    case NSProcessInfoThermalStateFair: return @"fair";
    case NSProcessInfoThermalStateSerious: return @"serious";
    case NSProcessInfoThermalStateCritical: return @"critical";
    default: return @"nominal";
  }
}

static bool em_power_is_low(void)
{
  if (@available(iOS 9.0, macOS 12.0, *)) return [NSProcessInfo processInfo].lowPowerModeEnabled;
  return false;
}

static void em_power_forward(NSNotificationCenter *center, NSNotificationName name, NSString *event)
{
  [center addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *note) {
    em_emit_ns(event, @"");
  }];
}
')
class Power
{
  @:objc.main
  @:objc('
  if (enabled && em_power_activity == nil)
  {
    NSActivityOptions options = NSActivityUserInitiatedAllowingIdleSystemSleep | NSActivityLatencyCritical;
    em_power_activity = [[NSProcessInfo processInfo] beginActivityWithOptions:options reason:(reason.length > 0 ? reason : @"Game")];
  }
  else if (!enabled && em_power_activity != nil)
  {
    [[NSProcessInfo processInfo] endActivity:em_power_activity];
    em_power_activity = nil;
  }
  ')
  static function nativePerformance(enabled:Bool, reason:String):Void;

  public static function setPerformance(enabled:Bool, reason:String = 'Game'):Void
  {
    nativePerformance(enabled, reason);
  }

  @:objc('return em_power_activity != nil;')
  public static function isPerformance():Bool;

  @:objc('
  if (@available(iOS 11.0, macOS 10.10.3, *)) return em_power_thermal_name([NSProcessInfo processInfo].thermalState);
  return @"nominal";
  ')
  public static function thermalState():ThermalState
  {
    return ThermalState.NOMINAL;
  }

  @:objc('return em_power_is_low();')
  public static function lowPower():Bool;

  @:objc('
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    if (@available(iOS 11.0, macOS 10.10.3, *))
    {
      em_power_thermal_name([NSProcessInfo processInfo].thermalState);
      [center addObserverForName:NSProcessInfoThermalStateDidChangeNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        em_emit_ns(@"power.thermal", em_power_thermal_name([NSProcessInfo processInfo].thermalState));
      }];
    }
    if (@available(iOS 9.0, macOS 12.0, *))
    {
      [center addObserverForName:NSProcessInfoPowerStateDidChangeNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        em_emit_ns(@"power.low", em_power_is_low() ? @"1" : @"0");
      }];
    }
#if TARGET_OS_IPHONE
    em_power_forward(center, UIApplicationDidReceiveMemoryWarningNotification, @"power.memory");
    em_power_forward(center, UIApplicationWillResignActiveNotification, @"power.inactive");
    em_power_forward(center, UIApplicationDidBecomeActiveNotification, @"power.active");
#else
    NSNotificationCenter *workspace = [NSWorkspace sharedWorkspace].notificationCenter;
    em_power_forward(workspace, NSWorkspaceWillSleepNotification, @"power.sleep");
    em_power_forward(workspace, NSWorkspaceDidWakeNotification, @"power.wake");
    em_power_forward(center, NSApplicationDidResignActiveNotification, @"power.inactive");
    em_power_forward(center, NSApplicationDidBecomeActiveNotification, @"power.active");
#endif
  });
  ')
  public static function watch():Void;
}

enum abstract ThermalState(String) to String
{
  var NOMINAL = 'nominal';
  var FAIR = 'fair';
  var SERIOUS = 'serious';
  var CRITICAL = 'critical';
}
