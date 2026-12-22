package extension.macro.apple;

@:build(extension.macro.ObjC.build())
@:objc.import('<GameController/GameController.h>', '<CoreHaptics/CoreHaptics.h>')
@:objc.framework('GameController', 'CoreHaptics')
@:objc.code('
static GCController *em_controller_at(int index)
{
  NSArray<GCController *> *list = [GCController controllers];
  if (index < 0 || index >= (int)list.count) return nil;
  return list[index];
}

static NSString *em_controller_name(GCController *controller)
{
  if (controller == nil) return @"";
  return controller.vendorName ?: @"Controller";
}

API_AVAILABLE(ios(14.0), macos(11.0))
static CHHapticEngine *em_controller_engine(GCController *controller, bool create)
{
  static NSMapTable<GCController *, CHHapticEngine *> *engines = nil;
  if (controller.haptics == nil) return nil;
  if (engines == nil) engines = [NSMapTable weakToStrongObjectsMapTable];
  CHHapticEngine *engine = [engines objectForKey:controller];
  if (engine != nil || !create) return engine;
  engine = [controller.haptics createEngineWithLocality:GCHapticsLocalityDefault];
  if (engine == nil) return nil;
  engine.playsHapticsOnly = YES;
  engine.autoShutdownEnabled = YES;
  [engines setObject:engine forKey:controller];
  return engine;
}
')
class Controllers
{
  @:objc('return (int)[GCController controllers].count;')
  public static function count():Int;

  @:objc('
  NSMutableArray *list = [NSMutableArray array];
  for (GCController *controller in [GCController controllers]) [list addObject:em_controller_name(controller)];
  return list;
  ')
  public static function names():Array<String>;

  @:objc('return em_controller_name(em_controller_at(index));')
  public static function name(index:Int):String;

  @:objc('
  GCController *controller = em_controller_at(index);
  if (controller == nil) return @"";
  if (@available(iOS 13.0, macOS 10.15, *)) return controller.productCategory ?: @"";
  return @"";
  ')
  public static function category(index:Int):String;

  @:objc('
  GCController *controller = em_controller_at(index);
  if (controller == nil) return -1;
  if (@available(iOS 14.0, macOS 11.0, *))
  {
    GCDeviceBattery *battery = controller.battery;
    if (battery != nil) return battery.batteryLevel;
  }
  return -1;
  ')
  public static function batteryLevel(index:Int):Float;

  @:objc('
  GCController *controller = em_controller_at(index);
  if (controller == nil) return false;
  if (@available(iOS 14.0, macOS 11.0, *))
  {
    GCDeviceBattery *battery = controller.battery;
    return battery != nil && battery.batteryState == GCDeviceBatteryStateCharging;
  }
  return false;
  ')
  public static function isCharging(index:Int):Bool;

  @:objc('
  GCController *controller = em_controller_at(index);
  if (controller == nil) return false;
  if (@available(iOS 14.0, macOS 11.0, *)) return controller.haptics != nil;
  return false;
  ')
  public static function hasHaptics(index:Int):Bool;

  public static function layout(index:Int):ControllerLayout
  {
    final text:String = ((category(index) ?? '') + ' ' + (name(index) ?? '')).toLowerCase();
    if (text.indexOf('dualshock') >= 0 || text.indexOf('dualsense') >= 0 || text.indexOf('playstation') >= 0) return PLAYSTATION;
    if (text.indexOf('switch') >= 0 || text.indexOf('joy-con') >= 0 || text.indexOf('nintendo') >= 0) return NINTENDO;
    if (text.indexOf('xbox') >= 0) return XBOX;
    return GENERIC;
  }

  public static function rumble(index:Int, intensity:Float = 1, sharpness:Float = 0.5, seconds:Float = 0.2):Bool
  {
    return nativeRumble(index, intensity, sharpness, seconds);
  }

  @:objc.available('iOS 14.0', 'macOS 11.0')
  @:objc('
  CHHapticEngine *engine = em_controller_engine(em_controller_at(index), true);
  NSError *error = nil;
  if (engine == nil || seconds <= 0 || ![engine startAndReturnError:&error]) return false;
  CHHapticEventParameter *strength = [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticIntensity value:(float)MIN(MAX(intensity, 0), 1)];
  CHHapticEventParameter *edge = [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticSharpness value:(float)MIN(MAX(sharpness, 0), 1)];
  CHHapticEvent *event = [[CHHapticEvent alloc] initWithEventType:CHHapticEventTypeHapticContinuous parameters:@[strength, edge] relativeTime:0 duration:seconds];
  CHHapticPattern *pattern = [[CHHapticPattern alloc] initWithEvents:@[event] parameters:@[] error:&error];
  id<CHHapticPatternPlayer> player = pattern == nil ? nil : [engine createPlayerWithPattern:pattern error:&error];
  return player != nil && [player startAtTime:CHHapticTimeImmediate error:&error];
  ')
  static function nativeRumble(index:Int, intensity:Float, sharpness:Float, seconds:Float):Bool;

  @:objc.available('iOS 14.0', 'macOS 11.0')
  @:objc('[em_controller_engine(em_controller_at(index), false) stopWithCompletionHandler:nil];')
  public static function stopRumble(index:Int):Void;

  public static function setLight(index:Int, color:Int):Bool
  {
    return nativeSetLight(index, ((color >> 16) & 0xFF) / 255, ((color >> 8) & 0xFF) / 255, (color & 0xFF) / 255);
  }

  @:objc('
  GCController *controller = em_controller_at(index);
  if (controller == nil) return false;
  if (@available(iOS 14.0, macOS 11.0, *))
  {
    GCDeviceLight *light = controller.light;
    if (light == nil) return false;
    light.color = [[GCColor alloc] initWithRed:(float)red green:(float)green blue:(float)blue];
    return true;
  }
  return false;
  ')
  static function nativeSetLight(index:Int, red:Float, green:Float, blue:Float):Bool;

  @:objc('
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserverForName:GCControllerDidConnectNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
      em_emit_ns(@"controller.connected", em_controller_name((GCController *)note.object));
    }];
    [center addObserverForName:GCControllerDidDisconnectNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
      em_emit_ns(@"controller.disconnected", em_controller_name((GCController *)note.object));
    }];
  });
  ')
  public static function watch():Void;
}

enum abstract ControllerLayout(String) to String
{
  var XBOX = 'xbox';
  var PLAYSTATION = 'playstation';
  var NINTENDO = 'nintendo';
  var GENERIC = 'generic';
}
