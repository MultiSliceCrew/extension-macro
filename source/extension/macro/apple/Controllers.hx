package extension.macro.apple;

@:build(extension.macro.ObjC.build())
@:objc.import('<GameController/GameController.h>')
@:objc.framework('GameController')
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
