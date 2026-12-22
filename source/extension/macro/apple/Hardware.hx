package extension.macro.apple;

/**
 * Processor and GPU information and usage on iOS and macOS: chip name, performance and efficiency cores,
 * the Metal GPU and its memory, how much CPU the game uses and, on macOS, how busy the GPU is.
 */
@:build(extension.macro.ObjC.build())
@:objc.import('<sys/sysctl.h>', '<mach/mach.h>', '<Metal/Metal.h>')
@:objc.framework('Metal')
@:objc.framework.mac('IOKit')
@:objc.code('#if TARGET_OS_OSX
#import <IOKit/IOKitLib.h>
#endif

static NSString *em_hardware_sysctl_string(const char *key)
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

static int em_hardware_sysctl_int(const char *key)
{
  int value = 0;
  size_t size = sizeof(value);
  if (sysctlbyname(key, &value, &size, NULL, 0) != 0) return -1;
  return value;
}

static id<MTLDevice> em_hardware_gpu(void)
{
  static id<MTLDevice> device = nil;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    device = MTLCreateSystemDefaultDevice();
  });
  return device;
}
')
class Hardware
{
  /**
   * The model identifier, such as "iPhone15,2" or "MacBookPro18,3".
   */
  @:objc.ios('return em_hardware_sysctl_string("hw.machine") ?: @"";')
  @:objc.mac('return em_hardware_sysctl_string("hw.model") ?: @"";')
  public static function modelIdentifier():String;

  @:objc.mac('return em_hardware_sysctl_string("machdep.cpu.brand_string") ?: @"";')
  static function brandString():String;

  /**
   * The chip name, such as "Apple A16 Bionic" or "Apple M2 Pro". Falls back to the model identifier for unknown iPhones and iPads.
   */
  public static function chipName():String
  {
    final brand:Null<String> = brandString();
    if (brand != null && brand.length > 0) return brand;
    final model:Null<String> = modelIdentifier();
    if (model == null || model.length == 0) return 'Apple';
    final chip:Null<String> = chipForModel(model);
    return chip != null ? 'Apple $chip' : 'Apple $model';
  }

  /**
   * The chip of an iPhone, iPad or iPod model identifier, or null when unknown.
   */
  public static function chipForModel(model:String):Null<String>
  {
    final match:EReg = ~/^(iPhone|iPad|iPod)(\d+),(\d+)$/;
    if (!match.match(model)) return null;
    final family:String = match.matched(1);
    final major:Int = Std.parseInt(match.matched(2));
    final minor:Int = Std.parseInt(match.matched(3));
    if (family == 'iPhone')
    {
      return switch (major)
      {
        case 9: 'A10 Fusion';
        case 10: 'A11 Bionic';
        case 11: 'A12 Bionic';
        case 12: 'A13 Bionic';
        case 13: 'A14 Bionic';
        case 14: 'A15 Bionic';
        case 15: 'A16 Bionic';
        case 16: 'A17 Pro';
        case 17: minor <= 2 ? 'A18 Pro' : 'A18';
        case 18: minor <= 2 || minor == 4 ? 'A19 Pro' : 'A19';
        default: null;
      };
    }
    if (family == 'iPod') return major == 9 ? 'A10 Fusion' : null;
    return switch (major)
    {
      case 7: minor >= 5 ? 'A10 Fusion' : 'A10X Fusion';
      case 8: minor >= 9 ? 'A12Z Bionic' : 'A12X Bionic';
      case 11: 'A12 Bionic';
      case 12: 'A13 Bionic';
      case 13: minor <= 2 || minor >= 18 ? 'A14 Bionic' : 'M1';
      case 14: minor <= 2 ? 'A15 Bionic' : 'M2';
      case 15: minor <= 6 ? 'M3' : 'A16';
      case 16: minor <= 2 ? 'A17 Pro' : 'M4';
      case 17: 'M5';
      default: null;
    };
  }

  /**
   * Logical cores, and the performance and efficiency cores on chips that have both (`-1` when the system does not say).
   */
  @:objc('return (int)[NSProcessInfo processInfo].processorCount;')
  public static function cores():Int;

  @:objc('return em_hardware_sysctl_int("hw.perflevel0.logicalcpu");')
  public static function performanceCores():Int;

  @:objc('return em_hardware_sysctl_int("hw.perflevel1.logicalcpu");')
  public static function efficiencyCores():Int;

  /**
   * The cores as text, such as "6 cores (2P + 4E)".
   */
  public static function coresLabel():String
  {
    final total:Int = cores();
    final performance:Int = performanceCores();
    final efficiency:Int = efficiencyCores();
    if (performance > 0 && efficiency > 0) return '$total cores (${performance}P + ${efficiency}E)';
    return '$total cores';
  }

  /**
   * How much CPU the game uses right now, added across cores, so 250 means two and a half cores are busy.
   */
  @:objc('
  thread_array_t threads = NULL;
  mach_msg_type_number_t count = 0;
  if (task_threads(mach_task_self(), &threads, &count) != KERN_SUCCESS) return -1;
  double total = 0;
  for (mach_msg_type_number_t i = 0; i < count; i++)
  {
    thread_basic_info_data_t info;
    mach_msg_type_number_t infoCount = THREAD_BASIC_INFO_COUNT;
    if (thread_info(threads[i], THREAD_BASIC_INFO, (thread_info_t)&info, &infoCount) == KERN_SUCCESS && (info.flags & TH_FLAGS_IDLE) == 0)
    {
      total += (double)info.cpu_usage / (double)TH_USAGE_SCALE * 100.0;
    }
    mach_port_deallocate(mach_task_self(), threads[i]);
  }
  vm_deallocate(mach_task_self(), (vm_address_t)threads, count * sizeof(thread_t));
  return total;
  ')
  public static function cpuUsageTotal():Float;

  /**
   * How much of the whole processor the game uses, 0 to 100.
   */
  public static function cpuUsage():Float
  {
    final total:Float = cpuUsageTotal();
    if (total < 0) return -1;
    final count:Int = cores();
    return count <= 0 ? total : Math.min(100, total / count);
  }

  @:objc('
  thread_array_t threads = NULL;
  mach_msg_type_number_t count = 0;
  if (task_threads(mach_task_self(), &threads, &count) != KERN_SUCCESS) return -1;
  for (mach_msg_type_number_t i = 0; i < count; i++) mach_port_deallocate(mach_task_self(), threads[i]);
  vm_deallocate(mach_task_self(), (vm_address_t)threads, count * sizeof(thread_t));
  return (int)count;
  ')
  public static function threadCount():Int;

  /**
   * The Metal GPU name, such as "Apple A16 GPU" or "Apple M2 Pro".
   */
  @:objc('
  id<MTLDevice> device = em_hardware_gpu();
  return device == nil ? @"" : device.name;
  ')
  public static function gpuName():String;

  /**
   * The newest Apple GPU family the GPU supports, such as 8 for A15 and M2, or 0 when unknown.
   */
  @:objc('
  id<MTLDevice> device = em_hardware_gpu();
  if (device == nil) return 0;
  if (@available(iOS 13.0, macOS 10.15, *))
  {
    for (int family = 10; family >= 1; family--)
    {
      if ([device supportsFamily:(MTLGPUFamily)(MTLGPUFamilyApple1 + family - 1)]) return family;
    }
  }
  return 0;
  ')
  public static function gpuFamily():Int;

  @:objc('
  id<MTLDevice> device = em_hardware_gpu();
  if (device == nil) return false;
  if (@available(iOS 13.0, macOS 10.15, *)) return device.hasUnifiedMemory;
  return true;
  ')
  public static function unifiedMemory():Bool;

  /**
   * Bytes of memory the GPU can use well before performance drops, or `-1` when unknown.
   */
  @:objc('
  id<MTLDevice> device = em_hardware_gpu();
  if (device == nil) return -1;
  if (@available(iOS 16.0, macOS 10.12, *)) return (double)device.recommendedMaxWorkingSetSize;
  return -1;
  ')
  public static function gpuMemoryBudget():Float;

  /**
   * Bytes the game has allocated through Metal, or `-1` when unknown.
   */
  @:objc('
  id<MTLDevice> device = em_hardware_gpu();
  if (device == nil) return -1;
  if (@available(iOS 11.0, macOS 10.13, *)) return (double)device.currentAllocatedSize;
  return -1;
  ')
  public static function gpuAllocatedMemory():Float;

  /**
   * How busy the GPU is, 0 to 100, for every app together. macOS only, `-1` elsewhere.
   */
  @:objc.mac('
  io_iterator_t iterator = 0;
  if (IOServiceGetMatchingServices(0, IOServiceMatching("IOAccelerator"), &iterator) != KERN_SUCCESS) return -1;
  double result = -1;
  io_registry_entry_t entry = 0;
  while ((entry = IOIteratorNext(iterator)) != 0)
  {
    CFMutableDictionaryRef properties = NULL;
    if (IORegistryEntryCreateCFProperties(entry, &properties, kCFAllocatorDefault, 0) == KERN_SUCCESS && properties != NULL)
    {
      NSDictionary *values = (__bridge_transfer NSDictionary *)properties;
      NSDictionary *stats = values[@"PerformanceStatistics"];
      if ([stats isKindOfClass:[NSDictionary class]])
      {
        NSNumber *busy = stats[@"Device Utilization %"] ?: stats[@"GPU Activity(%)"];
        if ([busy isKindOfClass:[NSNumber class]]) result = MAX(result, busy.doubleValue);
      }
    }
    IOObjectRelease(entry);
  }
  IOObjectRelease(iterator);
  return result;
  ')
  public static function gpuUtilization():Float
  {
    return -1;
  }
}
