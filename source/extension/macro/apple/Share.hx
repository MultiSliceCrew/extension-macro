package extension.macro.apple;

@:build(extension.macro.ObjC.build())
@:objc.code('#if !TARGET_OS_IPHONE
static NSSharingServicePicker *em_share_picker = nil;
#endif
')
class Share
{
  public static function text(text:String, ?url:String):Void
  {
    nativeShare(text ?? '', url ?? '', '');
  }

  public static function file(path:String, ?text:String):Void
  {
    nativeShare(text ?? '', '', path ?? '');
  }

  @:objc.main
  @:objc.ios('
  NSMutableArray *items = [NSMutableArray array];
  if (text != nil && text.length > 0) [items addObject:text];
  if (url != nil && url.length > 0)
  {
    NSURL *link = [NSURL URLWithString:url];
    if (link != nil) [items addObject:link];
  }
  if (path != nil && path.length > 0) [items addObject:[NSURL fileURLWithPath:path]];
  if (items.count == 0) return;
  UIViewController *top = em_top_controller();
  if (top == nil) return;
  UIActivityViewController *controller = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
  if (controller.popoverPresentationController != nil)
  {
    controller.popoverPresentationController.sourceView = top.view;
    controller.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(top.view.bounds), CGRectGetMidY(top.view.bounds), 1, 1);
    controller.popoverPresentationController.permittedArrowDirections = 0;
  }
  [top presentViewController:controller animated:YES completion:nil];
  ')
  @:objc.mac('
  NSMutableArray *items = [NSMutableArray array];
  if (text != nil && text.length > 0) [items addObject:text];
  if (url != nil && url.length > 0)
  {
    NSURL *link = [NSURL URLWithString:url];
    if (link != nil) [items addObject:link];
  }
  if (path != nil && path.length > 0) [items addObject:[NSURL fileURLWithPath:path]];
  if (items.count == 0) return;
  NSView *view = em_key_window().contentView;
  if (view == nil) return;
  NSSharingServicePicker *picker = [[NSSharingServicePicker alloc] initWithItems:items];
  em_share_picker = picker;
  [picker showRelativeToRect:NSMakeRect(NSMidX(view.bounds), NSMidY(view.bounds), 1, 1) ofView:view preferredEdge:NSMinYEdge];
  ')
  static function nativeShare(text:String, url:String, path:String):Void;
}
