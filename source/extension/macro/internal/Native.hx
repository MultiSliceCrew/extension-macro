package extension.macro.internal;

@:keep
@:build(extension.macro.ObjC.setup())
class Native
{
  public static function poll():Null<String>
  {
    #if (cpp && (ios || mac || macos))
    return untyped __cpp__('em_hx_take(em_poll())');
    #else
    return null;
    #end
  }

  public static function pending():Int
  {
    #if (cpp && (ios || mac || macos))
    return untyped __cpp__('em_pending()');
    #else
    return 0;
    #end
  }

  public static function release(handle:Int):Void
  {
    #if (cpp && (ios || mac || macos))
    untyped __cpp__('em_object_release({0})', handle);
    #end
  }

  public static function describe(handle:Int):Null<String>
  {
    #if (cpp && (ios || mac || macos))
    return untyped __cpp__('em_hx_take(em_object_describe({0}))', handle);
    #else
    return null;
    #end
  }

  public static function alive():Int
  {
    #if (cpp && (ios || mac || macos))
    return untyped __cpp__('em_object_count()');
    #else
    return 0;
    #end
  }
}
