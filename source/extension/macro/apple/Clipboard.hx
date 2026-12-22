package extension.macro.apple;

@:build(extension.macro.ObjC.build())
class Clipboard
{
  @:objc.ios('return [UIPasteboard generalPasteboard].string;')
  @:objc.mac('return [[NSPasteboard generalPasteboard] stringForType:NSPasteboardTypeString];')
  public static function get():Null<String>;

  @:objc.ios('[UIPasteboard generalPasteboard].string = text == nil ? @"" : text;')
  @:objc.mac('
  NSPasteboard *pasteboard = [NSPasteboard generalPasteboard];
  [pasteboard clearContents];
  [pasteboard setString:(text == nil ? @"" : text) forType:NSPasteboardTypeString];
  ')
  public static function set(text:String):Void;

  @:objc.available('iOS 10.0')
  @:objc.ios('return [UIPasteboard generalPasteboard].hasStrings;')
  @:objc.mac('return [[NSPasteboard generalPasteboard] stringForType:NSPasteboardTypeString] != nil;')
  public static function hasText():Bool;

  @:objc.available('iOS 10.0')
  @:objc.ios('return [UIPasteboard generalPasteboard].hasImages;')
  @:objc.mac('return [[NSPasteboard generalPasteboard] canReadObjectForClasses:@[[NSImage class]] options:nil];')
  public static function hasImage():Bool;

  @:objc.ios('
  UIImage *image = path.length == 0 ? nil : [UIImage imageWithContentsOfFile:path];
  if (image == nil) return false;
  [UIPasteboard generalPasteboard].image = image;
  return true;
  ')
  @:objc.mac('
  NSImage *image = path.length == 0 ? nil : [[NSImage alloc] initWithContentsOfFile:path];
  if (image == nil) return false;
  NSPasteboard *pasteboard = [NSPasteboard generalPasteboard];
  [pasteboard clearContents];
  return [pasteboard writeObjects:@[image]];
  ')
  public static function setImage(path:String):Bool;

  @:objc.ios('
  UIImage *image = [UIPasteboard generalPasteboard].image;
  NSData *data = image == nil ? nil : UIImagePNGRepresentation(image);
  return data;
  ')
  @:objc.mac('
  NSImage *image = [[NSPasteboard generalPasteboard] readObjectsForClasses:@[[NSImage class]] options:nil].firstObject;
  NSBitmapImageRep *bitmap = image == nil ? nil : [NSBitmapImageRep imageRepWithData:image.TIFFRepresentation];
  return [bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
  ')
  public static function getImage():Null<haxe.io.Bytes>;
}
