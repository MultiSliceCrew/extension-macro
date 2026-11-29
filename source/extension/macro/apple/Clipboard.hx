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

  @:objc.ios('return [UIPasteboard generalPasteboard].hasStrings;')
  @:objc.mac('return [[NSPasteboard generalPasteboard] stringForType:NSPasteboardTypeString] != nil;')
  public static function hasText():Bool;
}
