package extension.macro.apple;

@:build(extension.macro.ObjC.build())
class Url
{
  @:objc.ios('
  NSURL *target = url == nil ? nil : [NSURL URLWithString:url];
  if (target == nil) return false;
  em_async_main(^{
    [[UIApplication sharedApplication] openURL:target options:@{} completionHandler:nil];
  });
  return true;
  ')
  @:objc.mac('
  NSURL *target = url == nil ? nil : [NSURL URLWithString:url];
  if (target == nil) return false;
  return [[NSWorkspace sharedWorkspace] openURL:target];
  ')
  public static function open(url:String):Bool;

  @:objc.mac('
  if (path == nil) return false;
  [[NSWorkspace sharedWorkspace] activateFileViewerSelectingURLs:@[[NSURL fileURLWithPath:path]]];
  return true;
  ')
  public static function reveal(path:String):Bool;
}
