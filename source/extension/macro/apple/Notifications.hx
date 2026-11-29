package extension.macro.apple;

import extension.macro.Events;
import extension.macro.Platform;

@:build(extension.macro.ObjC.build())
@:objc.import('<UserNotifications/UserNotifications.h>')
@:objc.framework('UserNotifications')
class Notifications
{
  static var nextRequest:Int = 0;

  public static function requestPermission(?onResult:Bool->Void):Void
  {
    if (!Platform.isApple)
    {
      if (onResult != null) onResult(false);
      return;
    }
    final id:Int = nextRequest++;
    if (onResult != null) Events.once('notifications.permission:$id', payload -> onResult(payload == '1'));
    nativeRequest(id);
  }

  public static function schedule(identifier:String, title:String, body:String, seconds:Float):Bool
  {
    if (identifier == null || identifier.length == 0) return false;
    return nativeSchedule(identifier, title ?? '', body ?? '', Math.max(seconds, 1));
  }

  @:objc('
  NSString *eventName = [NSString stringWithFormat:@"notifications.permission:%d", requestId];
  if (@available(iOS 10.0, macOS 10.14, *))
  {
    UNAuthorizationOptions options = UNAuthorizationOptionAlert | UNAuthorizationOptionSound | UNAuthorizationOptionBadge;
    [[UNUserNotificationCenter currentNotificationCenter] requestAuthorizationWithOptions:options completionHandler:^(BOOL granted, NSError *error) {
      em_emit_ns(eventName, granted ? @"1" : @"0");
    }];
  }
  else
  {
    em_emit_ns(eventName, @"0");
  }
  ')
  static function nativeRequest(requestId:Int):Void;

  @:objc('
  if (@available(iOS 10.0, macOS 10.14, *))
  {
    UNMutableNotificationContent *content = [[UNMutableNotificationContent alloc] init];
    content.title = title == nil ? @"" : title;
    content.body = body == nil ? @"" : body;
    content.sound = [UNNotificationSound defaultSound];
    UNTimeIntervalNotificationTrigger *trigger = [UNTimeIntervalNotificationTrigger triggerWithTimeInterval:seconds repeats:NO];
    UNNotificationRequest *request = [UNNotificationRequest requestWithIdentifier:identifier content:content trigger:trigger];
    [[UNUserNotificationCenter currentNotificationCenter] addNotificationRequest:request withCompletionHandler:nil];
    return true;
  }
  return false;
  ')
  static function nativeSchedule(identifier:String, title:String, body:String, seconds:Float):Bool;

  @:objc('
  if (identifier == nil) return;
  if (@available(iOS 10.0, macOS 10.14, *))
  {
    [[UNUserNotificationCenter currentNotificationCenter] removePendingNotificationRequestsWithIdentifiers:@[identifier]];
  }
  ')
  public static function cancel(identifier:String):Void;

  @:objc('
  if (@available(iOS 10.0, macOS 10.14, *))
  {
    [[UNUserNotificationCenter currentNotificationCenter] removeAllPendingNotificationRequests];
  }
  ')
  public static function cancelAll():Void;
}
