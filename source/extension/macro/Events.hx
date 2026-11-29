package extension.macro;

class Events
{
  static var listeners:Map<String, Array<String->Void>> = new Map();

  static var hooked:Bool = false;

  public static function on(name:String, listener:String->Void):Void
  {
    hook();
    var list:Null<Array<String->Void>> = listeners.get(name);
    if (list == null)
    {
      list = [];
      listeners.set(name, list);
    }
    if (!list.contains(listener)) list.push(listener);
  }

  public static function once(name:String, listener:String->Void):Void
  {
    var wrapper:Null<String->Void> = null;
    wrapper = function(payload:String):Void
    {
      off(name, wrapper);
      listener(payload);
    };
    on(name, wrapper);
  }

  public static function off(name:String, ?listener:String->Void):Void
  {
    if (listener == null)
    {
      listeners.remove(name);
      return;
    }
    final list:Null<Array<String->Void>> = listeners.get(name);
    if (list == null) return;
    list.remove(listener);
    if (list.length == 0) listeners.remove(name);
  }

  public static function dispatch(name:String, payload:String):Void
  {
    final list:Null<Array<String->Void>> = listeners.get(name);
    if (list == null) return;
    for (listener in list.copy()) listener(payload);
  }

  public static function poll():Void
  {
    if (!Platform.isApple) return;
    var raw:Null<String> = extension.macro.internal.Native.poll();
    while (raw != null)
    {
      final split:Int = raw.indexOf('\x1F');
      if (split < 0) dispatch(raw, '');
      else dispatch(raw.substr(0, split), raw.substr(split + 1));
      raw = extension.macro.internal.Native.poll();
    }
  }

  static function hook():Void
  {
    if (hooked) return;
    #if lime
    final app:Null<lime.app.Application> = lime.app.Application.current;
    if (app == null) return;
    app.onUpdate.add(_ -> poll());
    hooked = true;
    #end
  }
}
