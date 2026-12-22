package extension.macro;

abstract ObjCObject(Int)
{
  public var valid(get, never):Bool;

  public inline function new(handle:Int)
  {
    this = handle;
  }

  public function release():Void
  {
    if (this != 0) extension.macro.internal.Native.release(this);
  }

  public function describe():String
  {
    return this == 0 ? 'nil' : extension.macro.internal.Native.describe(this) ?? 'nil';
  }

  public static function alive():Int
  {
    return extension.macro.internal.Native.alive();
  }

  inline function get_valid():Bool
  {
    return this != 0;
  }
}
