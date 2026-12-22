package extension.macro.apple;

@:build(extension.macro.ObjC.build())
@:objc.code('#if TARGET_OS_OSX
static void em_window_forward(NSNotificationName name, NSString *event, NSString *(^payload)(NSWindow *window))
{
  [[NSNotificationCenter defaultCenter] addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *note) {
    em_emit_ns(event, payload((NSWindow *)note.object));
  }];
}
#endif
')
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

  @:objc.main
  @:objc.mac('em_key_window().level = enabled ? NSFloatingWindowLevel : NSNormalWindowLevel;')
  public static function setAlwaysOnTop(enabled:Bool):Void;

  @:objc.main
  @:objc.mac('em_key_window().alphaValue = (CGFloat)MIN(MAX(opacity, 0), 1);')
  public static function setOpacity(opacity:Float):Void;

  @:objc.main
  @:objc.mac('
  NSWindow *window = em_key_window();
  if (window == nil) return;
  window.titlebarAppearsTransparent = hidden;
  window.titleVisibility = hidden ? NSWindowTitleHidden : NSWindowTitleVisible;
  if (hidden) window.styleMask |= NSWindowStyleMaskFullSizeContentView;
  else window.styleMask &= ~NSWindowStyleMaskFullSizeContentView;
  ')
  public static function setTitleBarHidden(hidden:Bool):Void;

  @:objc.main
  @:objc.mac('
  em_key_window().backgroundColor = [NSColor colorWithSRGBRed:((color >> 16) & 0xFF) / 255.0 green:((color >> 8) & 0xFF) / 255.0 blue:(color & 0xFF) / 255.0 alpha:1.0];
  ')
  public static function setBackgroundColor(color:Int):Void;

  @:objc.main
  @:objc.mac('
  NSWindow *window = em_key_window();
  NSArray<NSScreen *> *screens = [NSScreen screens];
  if (window == nil || index < 0 || index >= (int)screens.count) return;
  NSRect area = screens[index].visibleFrame;
  NSRect frame = window.frame;
  frame.size.width = MIN(frame.size.width, area.size.width);
  frame.size.height = MIN(frame.size.height, area.size.height);
  frame.origin.x = NSMidX(area) - frame.size.width / 2;
  frame.origin.y = NSMidY(area) - frame.size.height / 2;
  [window setFrame:frame display:YES];
  ')
  public static function moveToScreen(index:Int):Void;

  @:objc.main
  @:objc.mac('[em_key_window() center];')
  public static function center():Void;

  @:objc.main
  @:objc.available('macOS 10.12')
  @:objc.mac('
  NSWindow *window = em_key_window();
  window.tabbingMode = NSWindowTabbingModeDisallowed;
  [NSWindow setAllowsAutomaticWindowTabbing:NO];
  ')
  public static function disableTabs():Void;

  @:objc.mac('return (em_key_window().occlusionState & NSWindowOcclusionStateVisible) != 0;')
  public static function isVisible():Bool
  {
    return true;
  }

  @:objc.mac('
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    em_window_forward(NSWindowDidChangeOcclusionStateNotification, @"window.visible", ^NSString *(NSWindow *window) {
      return (window.occlusionState & NSWindowOcclusionStateVisible) != 0 ? @"1" : @"0";
    });
    em_window_forward(NSWindowDidEnterFullScreenNotification, @"window.fullscreen", ^NSString *(NSWindow *window) {
      return @"1";
    });
    em_window_forward(NSWindowDidExitFullScreenNotification, @"window.fullscreen", ^NSString *(NSWindow *window) {
      return @"0";
    });
    em_window_forward(NSWindowDidChangeScreenNotification, @"window.screen", ^NSString *(NSWindow *window) {
      return @"";
    });
  });
  ')
  public static function watch():Void;
}
