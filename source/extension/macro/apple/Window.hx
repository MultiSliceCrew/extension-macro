package extension.macro.apple;

@:build(extension.macro.ObjC.build())
class Window
{
  @:objc.mac('
  em_on_main(^{
    [em_key_window() toggleFullScreen:nil];
  });
  ')
  public static function toggleFullscreen():Void;

  @:objc.mac('
  NSWindow *window = em_key_window();
  return window != nil && (window.styleMask & NSWindowStyleMaskFullScreen) != 0;
  ')
  public static function isFullscreen():Bool;

  @:objc.mac('
  NSString *value = title == nil ? @"" : title;
  em_on_main(^{
    em_key_window().title = value;
  });
  ')
  public static function setTitle(title:String):Void;

  @:objc.mac('
  NSString *value = (text == nil || text.length == 0) ? nil : text;
  em_on_main(^{
    [[NSApp dockTile] setBadgeLabel:value];
  });
  ')
  public static function setDockBadge(text:String):Void;

  @:objc.mac('[NSApp requestUserAttention:(critical ? NSCriticalRequest : NSInformationalRequest)];')
  public static function requestAttention(critical:Bool):Void;

  @:objc.mac('
  em_on_main(^{
    [em_key_window() setContentMinSize:NSMakeSize(width, height)];
  });
  ')
  public static function setMinSize(width:Float, height:Float):Void;

  @:objc.mac('
  em_on_main(^{
    [em_key_window() setContentAspectRatio:NSMakeSize(width, height)];
  });
  ')
  public static function lockAspectRatio(width:Float, height:Float):Void;
}
