package extension.macro.apple;

typedef VoiceInfo =
{
  var id:String;
  var name:String;
  var language:String;
}

@:build(extension.macro.ObjC.build())
@:objc.import('<AVFoundation/AVFoundation.h>')
@:objc.framework('AVFoundation')
@:objc.available('iOS 7.0', 'macOS 10.14')
@:objc.code('
API_AVAILABLE(ios(7.0), macos(10.14))
static AVSpeechSynthesizer *em_voice_synthesizer(void)
{
  static AVSpeechSynthesizer *synthesizer = nil;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    synthesizer = [[AVSpeechSynthesizer alloc] init];
  });
  return synthesizer;
}
')
class Voice
{
  public static function say(text:String, rate:Float = 1, ?language:String, interrupt:Bool = true):Void
  {
    nativeSay(text, rate, language, interrupt);
  }

  @:objc.async
  @:objc('
  if (text.length == 0) return;
  AVSpeechSynthesizer *synthesizer = em_voice_synthesizer();
  if (interrupt && synthesizer.speaking) [synthesizer stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
  AVSpeechUtterance *utterance = [AVSpeechUtterance speechUtteranceWithString:text];
  utterance.rate = (float)MIN(MAX(AVSpeechUtteranceDefaultSpeechRate * rate, AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate);
  if (language.length > 0) utterance.voice = [AVSpeechSynthesisVoice voiceWithLanguage:language];
  [synthesizer speakUtterance:utterance];
  ')
  static function nativeSay(text:String, rate:Float, language:Null<String>, interrupt:Bool):Void;

  @:objc.async
  @:objc('[em_voice_synthesizer() stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];')
  public static function stop():Void;

  @:objc('return em_voice_synthesizer().speaking;')
  public static function speaking():Bool;

  @:objc('
  NSMutableArray *list = [NSMutableArray array];
  for (AVSpeechSynthesisVoice *voice in [AVSpeechSynthesisVoice speechVoices])
    [list addObject:@{@"id": voice.identifier ?: @"", @"name": voice.name ?: @"", @"language": voice.language ?: @""}];
  return list;
  ')
  public static function voices():Array<VoiceInfo>;
}
