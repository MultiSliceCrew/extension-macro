package extension.macro.apple;

@:build(extension.macro.ObjC.build())
@:objc.import('<os/log.h>', '<os/signpost.h>')
@:objc.available('iOS 12.0', 'macOS 10.14')
@:objc.code('
API_AVAILABLE(ios(12.0), macos(10.14))
static os_log_t em_profiler_log(void)
{
  static os_log_t log = nil;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    log = os_log_create("extension.macro", OS_LOG_CATEGORY_POINTS_OF_INTEREST);
  });
  return log;
}
')
class Profiler
{
  static var next:Int = 0;

  @:objc('return os_signpost_enabled(em_profiler_log());')
  public static function enabled():Bool;

  public static function begin(name:String):Int
  {
    if (!enabled()) return 0;
    next++;
    nativeBegin(next, name);
    return next;
  }

  public static function end(id:Int):Void
  {
    if (id > 0) nativeEnd(id);
  }

  public static function measure<T>(name:String, job:Void->T):T
  {
    final id:Int = begin(name);
    try
    {
      final result:T = job();
      end(id);
      return result;
    }
    catch (e:haxe.Exception)
    {
      end(id);
      throw e;
    }
  }

  @:objc('os_signpost_interval_begin(em_profiler_log(), (os_signpost_id_t)id, "Game", "%{public}s", name.UTF8String ?: "");')
  static function nativeBegin(id:Int, name:String):Void;

  @:objc('os_signpost_interval_end(em_profiler_log(), (os_signpost_id_t)id, "Game");')
  static function nativeEnd(id:Int):Void;

  @:objc('os_signpost_event_emit(em_profiler_log(), OS_SIGNPOST_ID_EXCLUSIVE, "Mark", "%{public}s", name.UTF8String ?: "");')
  public static function mark(name:String):Void;
}
