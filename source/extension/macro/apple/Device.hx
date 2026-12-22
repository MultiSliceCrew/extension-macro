package extension.macro.apple;

@:build(extension.macro.ObjC.build())
@:objc.import('<sys/sysctl.h>', '<mach/mach.h>', '<GameController/GameController.h>')
@:objc.code('#if TARGET_OS_IPHONE
#include <os/proc.h>
#endif
')
@:objc.framework('GameController')
@:objc.framework.mac('IOKit')
@:objc.code('#if TARGET_OS_OSX
#import <IOKit/ps/IOPowerSources.h>
#import <IOKit/ps/IOPSKeys.h>

static NSDictionary *em_device_battery(void)
{
  CFTypeRef info = IOPSCopyPowerSourcesInfo();
  if (info == NULL) return nil;
  NSDictionary *result = nil;
  CFArrayRef sources = IOPSCopyPowerSourcesList(info);
  if (sources != NULL)
  {
    for (CFIndex i = 0; i < CFArrayGetCount(sources) && result == nil; i++)
    {
      NSDictionary *source = (__bridge NSDictionary *)IOPSGetPowerSourceDescription(info, CFArrayGetValueAtIndex(sources, i));
      if ([source[@kIOPSTypeKey] isEqual:@kIOPSInternalBatteryType]) result = [source copy];
    }
    CFRelease(sources);
  }
  CFRelease(info);
  return result;
}
#endif
')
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

  @:objc('
  task_vm_info_data_t info;
  mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
  if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &count) == KERN_SUCCESS) return (double)info.phys_footprint;
  struct task_basic_info basic;
  mach_msg_type_number_t basicCount = TASK_BASIC_INFO_COUNT;
  if (task_info(mach_task_self(), TASK_BASIC_INFO, (task_info_t)&basic, &basicCount) == KERN_SUCCESS) return (double)basic.resident_size;
  return 0;
  ')
  public static function memoryUsage():Float;

  @:objc.ios('
  if (@available(iOS 13.0, *)) return (double)os_proc_available_memory();
  return -1;
  ')
  @:objc.mac('return -1;')
  public static function availableMemory():Float;

  @:objc.ios('
  if (@available(iOS 14.0, *)) return GCKeyboard.coalescedKeyboard != nil;
  return false;
  ')
  @:objc.mac('return true;')
  public static function hardwareKeyboard():Bool;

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
  @:objc.mac('
  NSDictionary *battery = em_device_battery();
  double capacity = [battery[@kIOPSMaxCapacityKey] doubleValue];
  return capacity <= 0 ? -1 : [battery[@kIOPSCurrentCapacityKey] doubleValue] / capacity;
  ')
  public static function batteryLevel():Float;

  @:objc.ios('
  UIDevice *device = [UIDevice currentDevice];
  device.batteryMonitoringEnabled = YES;
  return device.batteryState == UIDeviceBatteryStateCharging || device.batteryState == UIDeviceBatteryStateFull;
  ')
  @:objc.mac('
  NSDictionary *battery = em_device_battery();
  return battery != nil && [battery[@kIOPSPowerSourceStateKey] isEqual:@kIOPSACPowerValue];
  ')
  public static function isCharging():Bool;
}
