package extension.macro.apple;

@:build(extension.macro.ObjC.build())
@:objc.import('<sys/sysctl.h>')
@:objc.code('
static NSString *em_device_sysctl(const char *key)
{
  size_t size = 0;
  if (sysctlbyname(key, NULL, &size, NULL, 0) != 0 || size == 0) return nil;
  char *buffer = (char *)malloc(size);
  if (buffer == NULL) return nil;
  NSString *result = nil;
  if (sysctlbyname(key, buffer, &size, NULL, 0) == 0) result = [NSString stringWithUTF8String:buffer];
  free(buffer);
  return result;
}
')
class Device
{
  @:objc.ios('return em_device_sysctl("hw.machine");')
  @:objc.mac('return em_device_sysctl("hw.model");')
  public static function model():String;

  @:objc.ios('return [UIDevice currentDevice].systemName;')
  @:objc.mac('return @"macOS";')
  public static function systemName():String;

  @:objc('
  NSOperatingSystemVersion version = [[NSProcessInfo processInfo] operatingSystemVersion];
  return [NSString stringWithFormat:@"%ld.%ld.%ld", (long)version.majorVersion, (long)version.minorVersion, (long)version.patchVersion];
  ')
  public static function systemVersion():String;

  @:objc('return (int)[[NSProcessInfo processInfo] operatingSystemVersion].majorVersion;')
  public static function majorVersion():Int;

  @:objc.ios('return [UIDevice currentDevice].name;')
  @:objc.mac('return [[NSProcessInfo processInfo] hostName];')
  public static function name():String;

  @:objc('
  if (@available(iOS 11.0, macOS 10.10.3, *)) return (int)[[NSProcessInfo processInfo] thermalState];
  return 0;
  ')
  public static function thermalState():Int;

  @:objc('
  if (@available(iOS 9.0, macOS 12.0, *)) return [[NSProcessInfo processInfo] isLowPowerModeEnabled];
  return false;
  ')
  public static function lowPowerMode():Bool;

  @:objc('return (double)[NSProcessInfo processInfo].physicalMemory / 1048576.0;')
  public static function memoryMB():Float;

  @:objc('return (int)[NSProcessInfo processInfo].activeProcessorCount;')
  public static function processorCount():Int;

  @:objc('return [NSProcessInfo processInfo].systemUptime;')
  public static function uptime():Float;

  @:objc.ios('
  if (@available(iOS 14.0, *)) return [NSProcessInfo processInfo].isiOSAppOnMac;
  return false;
  ')
  public static function isAppOnMac():Bool;

  @:objc.ios('return [UIDevice currentDevice].userInterfaceIdiom == UIUserInterfaceIdiomPad;')
  public static function isTablet():Bool;

  @:objc.ios('
  UIDevice *device = [UIDevice currentDevice];
  device.batteryMonitoringEnabled = YES;
  return device.batteryLevel;
  ')
  @:objc.mac('return -1;')
  public static function batteryLevel():Float;

  @:objc.ios('
  UIDevice *device = [UIDevice currentDevice];
  device.batteryMonitoringEnabled = YES;
  return device.batteryState == UIDeviceBatteryStateCharging || device.batteryState == UIDeviceBatteryStateFull;
  ')
  public static function isCharging():Bool;
}
