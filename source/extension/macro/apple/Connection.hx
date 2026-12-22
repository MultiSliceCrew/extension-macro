package extension.macro.apple;

typedef ConnectionInfo =
{
  var connected:Bool;
  var type:String;
  var expensive:Bool;
  var constrained:Bool;
}

@:build(extension.macro.ObjC.build())
@:objc.import('<Network/Network.h>')
@:objc.framework('Network')
@:objc.available('iOS 12.0', 'macOS 10.14')
@:objc.code('
static NSDictionary *em_connection_last = nil;

API_AVAILABLE(ios(12.0), macos(10.14))
static NSString *em_connection_type(nw_path_t path)
{
  if (nw_path_uses_interface_type(path, nw_interface_type_wifi)) return @"wifi";
  if (nw_path_uses_interface_type(path, nw_interface_type_wired)) return @"ethernet";
  if (nw_path_uses_interface_type(path, nw_interface_type_cellular)) return @"cellular";
  return @"other";
}

API_AVAILABLE(ios(12.0), macos(10.14))
static void em_connection_start(void)
{
  static nw_path_monitor_t monitor = nil;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    dispatch_semaphore_t first = dispatch_semaphore_create(0);
    monitor = nw_path_monitor_create();
    nw_path_monitor_set_queue(monitor, dispatch_queue_create("extension.macro.connection", DISPATCH_QUEUE_SERIAL));
    nw_path_monitor_set_update_handler(monitor, ^(nw_path_t path) {
      bool connected = nw_path_get_status(path) == nw_path_status_satisfied;
      bool constrained = false;
      if (@available(iOS 13.0, macOS 10.15, *)) constrained = nw_path_is_constrained(path);
      NSDictionary *value = @{
        @"connected": @(connected),
        @"type": connected ? em_connection_type(path) : @"none",
        @"expensive": @(nw_path_is_expensive(path)),
        @"constrained": @(constrained)
      };
      bool changed = false;
      @synchronized([NSProcessInfo processInfo])
      {
        changed = em_connection_last != nil && ![em_connection_last isEqualToDictionary:value];
        em_connection_last = value;
      }
      if (changed) em_emit_ns(@"connection.change", em_json_ns(value));
      dispatch_semaphore_signal(first);
    });
    nw_path_monitor_start(monitor);
    dispatch_semaphore_wait(first, dispatch_time(DISPATCH_TIME_NOW, 200 * NSEC_PER_MSEC));
  });
}
')
class Connection
{
  @:objc('em_connection_start();')
  public static function watch():Void;

  @:objc('
  em_connection_start();
  @synchronized([NSProcessInfo processInfo])
  {
    return em_connection_last;
  }
  ')
  public static function current():Null<ConnectionInfo>;

  public static function connected():Bool
  {
    final info:Null<ConnectionInfo> = current();
    return info != null && info.connected;
  }

  public static function isMetered():Bool
  {
    final info:Null<ConnectionInfo> = current();
    return info != null && (info.expensive || info.constrained);
  }
}
