package extension.macro.apple;

import extension.macro.Events;
import extension.macro.Platform;

@:build(extension.macro.ObjC.build())
class Alert
{
  static var nextId:Int = 0;

  public static function show(title:String, message:String, ?buttons:Array<String>, ?onResult:Int->Void):Void
  {
    final labels:Array<String> = buttons == null || buttons.length == 0 ? ['OK'] : buttons;
    if (!Platform.isApple)
    {
      if (onResult != null) onResult(-1);
      return;
    }
    final id:Int = nextId++;
    if (onResult != null) Events.once('alert:$id', payload -> onResult(Std.parseInt(payload) ?? -1));
    nativeShow(id, title ?? '', message ?? '', labels.join('\n'));
  }

  @:objc.ios('
  NSString *eventName = [NSString stringWithFormat:@"alert:%d", alertId];
  NSArray<NSString *> *labels = [buttons componentsSeparatedByString:@"\\n"];
  UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
  for (NSUInteger i = 0; i < labels.count; i++)
  {
    NSString *payload = [NSString stringWithFormat:@"%lu", (unsigned long)i];
    [alert addAction:[UIAlertAction actionWithTitle:labels[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
      em_emit_ns(eventName, payload);
    }]];
  }
  em_async_main(^{
    UIViewController *top = em_top_controller();
    if (top == nil)
    {
      em_emit_ns(eventName, @"-1");
      return;
    }
    [top presentViewController:alert animated:YES completion:nil];
  });
  ')
  @:objc.mac('
  NSString *eventName = [NSString stringWithFormat:@"alert:%d", alertId];
  NSArray<NSString *> *labels = [buttons componentsSeparatedByString:@"\\n"];
  NSAlert *alert = [[NSAlert alloc] init];
  alert.messageText = title == nil ? @"" : title;
  alert.informativeText = message == nil ? @"" : message;
  for (NSString *label in labels) [alert addButtonWithTitle:label];
  NSWindow *window = em_key_window();
  if (window != nil)
  {
    [alert beginSheetModalForWindow:window completionHandler:^(NSModalResponse response) {
      em_emit_ns(eventName, [NSString stringWithFormat:@"%ld", (long)(response - NSAlertFirstButtonReturn)]);
    }];
  }
  else
  {
    NSModalResponse response = [alert runModal];
    em_emit_ns(eventName, [NSString stringWithFormat:@"%ld", (long)(response - NSAlertFirstButtonReturn)]);
  }
  ')
  static function nativeShow(alertId:Int, title:String, message:String, buttons:String):Void;
}
