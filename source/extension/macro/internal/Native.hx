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
}
