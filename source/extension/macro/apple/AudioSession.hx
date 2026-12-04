package extension.macro.apple;

@:build(extension.macro.ObjC.build())
@:objc.import('<AVFoundation/AVFoundation.h>')
@:objc.framework('AVFoundation')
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
#endif
')
class AudioSession
{
  @:objc.ios('return [AVAudioSession sharedInstance].outputLatency * 1000.0;')
  public static function outputLatency():Float
  {
    return 0;
  }

  @:objc.ios('return [AVAudioSession sharedInstance].IOBufferDuration * 1000.0;')
  public static function bufferDuration():Float
  {
    return 0;
  }

  @:objc.ios('return [AVAudioSession sharedInstance].sampleRate;')
  public static function sampleRate():Float
  {
    return 0;
  }

  @:objc.ios('return [AVAudioSession sharedInstance].outputVolume;')
  public static function outputVolume():Float
  {
    return -1;
  }

  @:objc.ios('return [AVAudioSession sharedInstance].isOtherAudioPlaying;')
  public static function otherAudioPlaying():Bool;

  @:objc.ios('return em_audio_route();')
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
  public static function outputs():Array<Dynamic>;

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
  public static function watch():Void;
}

enum abstract AudioCategory(Int) to Int
{
  var AMBIENT = 0;
  var SOLO_AMBIENT = 1;
  var PLAYBACK = 2;
}
