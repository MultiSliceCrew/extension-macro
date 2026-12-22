package extension.macro.apple;

typedef AudioDevice =
{
  var name:String;
  var type:String;
  var current:Bool;
}

@:build(extension.macro.ObjC.build())
@:objc.import('<AVFoundation/AVFoundation.h>')
@:objc.framework('AVFoundation')
@:objc.framework.mac('CoreAudio')
@:objc.code('#if TARGET_OS_IPHONE
static NSString *em_audio_route(void)
{
  AVAudioSessionRouteDescription *route = [AVAudioSession sharedInstance].currentRoute;
  AVAudioSessionPortDescription *port = route.outputs.firstObject;
  if (port == nil) return @"none";
  NSString *type = port.portType;
  if ([type isEqualToString:AVAudioSessionPortBuiltInSpeaker]) return @"speaker";
  if ([type isEqualToString:AVAudioSessionPortBuiltInReceiver]) return @"receiver";
  if ([type isEqualToString:AVAudioSessionPortHeadphones]) return @"headphones";
  if ([type isEqualToString:AVAudioSessionPortBluetoothA2DP] || [type isEqualToString:AVAudioSessionPortBluetoothLE] || [type isEqualToString:AVAudioSessionPortBluetoothHFP]) return @"bluetooth";
  if ([type isEqualToString:AVAudioSessionPortUSBAudio]) return @"usb";
  if ([type isEqualToString:AVAudioSessionPortHDMI]) return @"hdmi";
  if ([type isEqualToString:AVAudioSessionPortAirPlay]) return @"airplay";
  if ([type isEqualToString:AVAudioSessionPortCarAudio]) return @"car";
  return @"other";
}
#else
#import <CoreAudio/CoreAudio.h>

static AudioObjectPropertyAddress em_audio_address(AudioObjectPropertySelector selector, AudioObjectPropertyScope scope)
{
  AudioObjectPropertyAddress address;
  address.mSelector = selector;
  address.mScope = scope;
  address.mElement = 0;
  return address;
}

static AudioObjectID em_audio_device(void)
{
  AudioObjectPropertyAddress address = em_audio_address(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal);
  AudioObjectID device = kAudioObjectUnknown;
  UInt32 size = sizeof(device);
  if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &address, 0, NULL, &size, &device) != noErr) return kAudioObjectUnknown;
  return device;
}

static UInt32 em_audio_number(AudioObjectID object, AudioObjectPropertySelector selector)
{
  AudioObjectPropertyAddress address = em_audio_address(selector, kAudioObjectPropertyScopeOutput);
  UInt32 value = 0;
  UInt32 size = sizeof(value);
  if (object == kAudioObjectUnknown || AudioObjectGetPropertyData(object, &address, 0, NULL, &size, &value) != noErr) return 0;
  return value;
}

static double em_audio_rate(AudioObjectID device)
{
  AudioObjectPropertyAddress address = em_audio_address(kAudioDevicePropertyNominalSampleRate, kAudioObjectPropertyScopeGlobal);
  Float64 rate = 0;
  UInt32 size = sizeof(rate);
  if (device == kAudioObjectUnknown || AudioObjectGetPropertyData(device, &address, 0, NULL, &size, &rate) != noErr) return 0;
  return rate;
}

static NSString *em_audio_device_name(AudioObjectID device)
{
  AudioObjectPropertyAddress address = em_audio_address(kAudioObjectPropertyName, kAudioObjectPropertyScopeGlobal);
  CFStringRef name = NULL;
  UInt32 size = sizeof(name);
  if (device == kAudioObjectUnknown || AudioObjectGetPropertyData(device, &address, 0, NULL, &size, &name) != noErr || name == NULL) return @"";
  return (__bridge_transfer NSString *)name;
}

static UInt32 em_audio_stream_latency(AudioObjectID device)
{
  AudioObjectPropertyAddress address = em_audio_address(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeOutput);
  UInt32 size = 0;
  if (AudioObjectGetPropertyDataSize(device, &address, 0, NULL, &size) != noErr || size < sizeof(AudioStreamID)) return 0;
  AudioStreamID *streams = (AudioStreamID *)malloc(size);
  if (streams == NULL) return 0;
  UInt32 latency = 0;
  if (AudioObjectGetPropertyData(device, &address, 0, NULL, &size, streams) == noErr && size >= sizeof(AudioStreamID))
  {
    AudioObjectPropertyAddress property = em_audio_address(kAudioStreamPropertyLatency, kAudioObjectPropertyScopeGlobal);
    UInt32 length = sizeof(latency);
    if (AudioObjectGetPropertyData(streams[0], &property, 0, NULL, &length, &latency) != noErr) latency = 0;
  }
  free(streams);
  return latency;
}

static bool em_audio_has_output(AudioObjectID device)
{
  AudioObjectPropertyAddress address = em_audio_address(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeOutput);
  UInt32 size = 0;
  return AudioObjectGetPropertyDataSize(device, &address, 0, NULL, &size) == noErr && size > 0;
}

static NSString *em_audio_kind(AudioObjectID device)
{
  AudioObjectPropertyAddress address = em_audio_address(kAudioDevicePropertyTransportType, kAudioObjectPropertyScopeGlobal);
  UInt32 transport = 0;
  UInt32 size = sizeof(transport);
  if (device == kAudioObjectUnknown) return @"none";
  if (AudioObjectGetPropertyData(device, &address, 0, NULL, &size, &transport) != noErr) return @"other";
  switch (transport)
  {
    case kAudioDeviceTransportTypeBuiltIn: return em_audio_number(device, kAudioDevicePropertyDataSource) == 0x6864706e ? @"headphones" : @"speaker";
    case kAudioDeviceTransportTypeBluetooth:
    case kAudioDeviceTransportTypeBluetoothLE: return @"bluetooth";
    case kAudioDeviceTransportTypeUSB: return @"usb";
    case kAudioDeviceTransportTypeHDMI:
    case kAudioDeviceTransportTypeDisplayPort: return @"hdmi";
    case kAudioDeviceTransportTypeAirPlay: return @"airplay";
    default: return @"other";
  }
}

static NSString *em_audio_route(void)
{
  return em_audio_kind(em_audio_device());
}
#endif
')
class AudioSession
{
  @:objc.ios('return [AVAudioSession sharedInstance].outputLatency * 1000.0;')
  @:objc.mac('
  AudioObjectID device = em_audio_device();
  double rate = em_audio_rate(device);
  if (rate <= 0) return 0;
  UInt32 frames = em_audio_number(device, kAudioDevicePropertyLatency) + em_audio_number(device, kAudioDevicePropertySafetyOffset) + em_audio_stream_latency(device);
  return (double)frames / rate * 1000.0;
  ')
  public static function outputLatency():Float
  {
    return 0;
  }

  @:objc.ios('return [AVAudioSession sharedInstance].IOBufferDuration * 1000.0;')
  @:objc.mac('
  AudioObjectID device = em_audio_device();
  double rate = em_audio_rate(device);
  return rate <= 0 ? 0 : (double)em_audio_number(device, kAudioDevicePropertyBufferFrameSize) / rate * 1000.0;
  ')
  public static function bufferDuration():Float
  {
    return 0;
  }

  @:objc.ios('return [AVAudioSession sharedInstance].sampleRate;')
  @:objc.mac('return em_audio_rate(em_audio_device());')
  public static function sampleRate():Float
  {
    return 0;
  }

  @:objc.ios('return [AVAudioSession sharedInstance].outputVolume;')
  @:objc.mac('
  AudioObjectID device = em_audio_device();
  if (device == kAudioObjectUnknown) return -1;
  for (UInt32 channel = 0; channel < 3; channel++)
  {
    AudioObjectPropertyAddress address = em_audio_address(kAudioDevicePropertyVolumeScalar, kAudioObjectPropertyScopeOutput);
    address.mElement = channel;
    Float32 volume = 0;
    UInt32 size = sizeof(volume);
    if (AudioObjectGetPropertyData(device, &address, 0, NULL, &size, &volume) == noErr) return volume;
  }
  return -1;
  ')
  public static function outputVolume():Float
  {
    return -1;
  }

  @:objc.ios('return [AVAudioSession sharedInstance].isOtherAudioPlaying;')
  public static function otherAudioPlaying():Bool;

  @:objc.ios('return em_audio_route();')
  @:objc.mac('return em_audio_route();')
  public static function route():String
  {
    return 'default';
  }

  @:objc.ios('
  NSMutableArray *list = [NSMutableArray array];
  for (AVAudioSessionPortDescription *port in [AVAudioSession sharedInstance].currentRoute.outputs)
    [list addObject:@{@"name": port.portName ?: @"", @"type": port.portType ?: @""}];
  return list;
  ')
  @:objc.mac('
  AudioObjectID device = em_audio_device();
  if (device == kAudioObjectUnknown) return @[];
  return @[@{@"name": em_audio_device_name(device), @"type": em_audio_kind(device)}];
  ')
  public static function outputs():Array<Dynamic>;

  @:objc.ios('
  NSMutableArray *list = [NSMutableArray array];
  for (AVAudioSessionPortDescription *port in [AVAudioSession sharedInstance].currentRoute.outputs)
    [list addObject:@{@"name": port.portName ?: @"", @"type": em_audio_route(), @"current": @YES}];
  return list;
  ')
  @:objc.mac('
  NSMutableArray *list = [NSMutableArray array];
  AudioObjectPropertyAddress address = em_audio_address(kAudioHardwarePropertyDevices, kAudioObjectPropertyScopeGlobal);
  UInt32 size = 0;
  if (AudioObjectGetPropertyDataSize(kAudioObjectSystemObject, &address, 0, NULL, &size) != noErr || size == 0) return list;
  AudioObjectID *devices = (AudioObjectID *)malloc(size);
  if (devices == NULL) return list;
  if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &address, 0, NULL, &size, devices) == noErr)
  {
    AudioObjectID current = em_audio_device();
    for (UInt32 i = 0; i < size / sizeof(AudioObjectID); i++)
    {
      if (!em_audio_has_output(devices[i])) continue;
      [list addObject:@{@"name": em_audio_device_name(devices[i]), @"type": em_audio_kind(devices[i]), @"current": @(devices[i] == current)}];
    }
  }
  free(devices);
  return list;
  ')
  public static function devices():Array<AudioDevice>;

  public static function isBluetooth():Bool
  {
    return route() == 'bluetooth';
  }

  public static function isHeadphones():Bool
  {
    final current:String = route();
    return current == 'headphones' || current == 'bluetooth' || current == 'usb';
  }

  public static function describe():String
  {
    final list:Null<Array<Dynamic>> = outputs();
    final latency:Float = outputLatency();
    final name:String = list != null && list.length > 0 ? Std.string(list[0].name) : route();
    return latency > 0 ? '$name (${Math.round(latency)} ms)' : name;
  }

  public static function setCategory(category:AudioCategory = AMBIENT, mixWithOthers:Bool = true):Bool
  {
    return nativeSetCategory(category, mixWithOthers);
  }

  @:objc.ios('
  AVAudioSessionCategory value = AVAudioSessionCategoryAmbient;
  if (category == 1) value = AVAudioSessionCategorySoloAmbient;
  else if (category == 2) value = AVAudioSessionCategoryPlayback;
  AVAudioSessionCategoryOptions options = (AVAudioSessionCategoryOptions)0;
  if (mixWithOthers && category != 1) options = AVAudioSessionCategoryOptionMixWithOthers;
  NSError *error = nil;
  if (![[AVAudioSession sharedInstance] setCategory:value withOptions:options error:&error]) return false;
  return [[AVAudioSession sharedInstance] setActive:YES error:&error];
  ')
  static function nativeSetCategory(category:Int, mixWithOthers:Bool):Bool;

  @:objc.ios('
  NSError *error = nil;
  return [[AVAudioSession sharedInstance] setPreferredIOBufferDuration:milliseconds / 1000.0 error:&error];
  ')
  @:objc.mac('
  AudioObjectID device = em_audio_device();
  double rate = em_audio_rate(device);
  if (rate <= 0 || milliseconds <= 0) return false;
  AudioObjectPropertyAddress range = em_audio_address(kAudioDevicePropertyBufferFrameSizeRange, kAudioObjectPropertyScopeOutput);
  AudioValueRange limits;
  limits.mMinimum = 32;
  limits.mMaximum = 4096;
  UInt32 size = sizeof(limits);
  AudioObjectGetPropertyData(device, &range, 0, NULL, &size, &limits);
  UInt32 frames = (UInt32)MIN(MAX(milliseconds / 1000.0 * rate, limits.mMinimum), limits.mMaximum);
  AudioObjectPropertyAddress address = em_audio_address(kAudioDevicePropertyBufferFrameSize, kAudioObjectPropertyScopeOutput);
  return AudioObjectSetPropertyData(device, &address, 0, NULL, sizeof(frames), &frames) == noErr;
  ')
  public static function setPreferredBufferDuration(milliseconds:Float):Bool;

  @:objc.ios('
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserverForName:AVAudioSessionRouteChangeNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
      em_emit_ns(@"audio.route", em_audio_route());
    }];
    [center addObserverForName:AVAudioSessionInterruptionNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
      NSNumber *type = note.userInfo[AVAudioSessionInterruptionTypeKey];
      em_emit_ns(@"audio.interruption", type.unsignedIntegerValue == AVAudioSessionInterruptionTypeBegan ? @"began" : @"ended");
    }];
    [center addObserverForName:AVAudioSessionMediaServicesWereResetNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
      em_emit_ns(@"audio.reset", @"");
    }];
  });
  ')
  @:objc.mac('
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    AudioObjectPropertyAddress address = em_audio_address(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal);
    AudioObjectAddPropertyListenerBlock(kAudioObjectSystemObject, &address, dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^(UInt32 count, const AudioObjectPropertyAddress *addresses) {
      em_emit_ns(@"audio.route", em_audio_route());
    });
  });
  ')
  public static function watch():Void;
}

enum abstract AudioCategory(Int) to Int
{
  var AMBIENT = 0;
  var SOLO_AMBIENT = 1;
  var PLAYBACK = 2;
}
