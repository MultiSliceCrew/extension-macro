package extension.macro;

class Events
{
  static var listeners:Map<String, Array<String->Void>> = new Map();

  static var hooked:Bool = false;

  static var retrying:Bool = false;

  static var nextCallback:Int = 0;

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

  public static function onJson(name:String, listener:Dynamic->Void):Void
  {
    on(name, payload -> listener(parse(payload)));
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

  public static function has(name:String):Bool
  {
    return listeners.exists(name);
  }

  public static function callback(listener:Null<String->Void>):String
  {
    if (listener == null) return '';
    final name:String = 'em.callback:' + (nextCallback++);
    once(name, listener);
    return name;
  }

  public static function callback0(listener:Null<Void->Void>):String
  {
    if (listener == null) return '';
    return callback(_ -> listener());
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

  public static function parse(payload:Null<String>):Dynamic
  {
    if (payload == null || payload.length == 0) return null;
    try
    {
      return haxe.Json.parse(payload);
    }
    catch (e:Dynamic)
    {
      return payload;
    }
  }

  static function hook():Void
  {
    if (hooked) return;
    #if lime
    final app:Null<lime.app.Application> = lime.app.Application.current;
    if (app == null)
    {
      if (!retrying)
      {
        retrying = true;
        haxe.Timer.delay(() ->
        {
          retrying = false;
          hook();
        }, 16);
      }
      return;
    }
    app.onUpdate.add(_ -> poll());
    hooked = true;
    #end
  }
}
