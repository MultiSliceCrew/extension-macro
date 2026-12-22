import extension.macro.Events;
import extension.macro.ObjCObject;
import extension.macro.apple.*;

enum abstract Mode(Int)
{
  var SLOW = 0;
  var FAST = 1;
}

typedef Spot =
{
  var x:Int;
  var y:Int;
}

@:build(extension.macro.ObjC.build())
@:objc.framework('Foundation')
class Main
{
  @:objc('return mode;')
  static function mode(mode:Mode):Mode
  {
    return mode;
  }

  @:objc('return data;')
  static function bytes(data:haxe.io.Bytes):haxe.io.Bytes
  {
    return data;
  }

  @:objc('return @(values.count);')
  static function count(values:Array<Int>):Null<Int>
  {
    return values.length;
  }

  @:objc('return @{@"x": spot[@"y"], @"y": spot[@"x"]};')
  static function swap(spot:Spot):Spot
  {
    return {x: spot.y, y: spot.x};
  }

  @:objc('return @[text];')
  static function keep(text:String):ObjCObject;

  @:objc('return [(NSArray *)item firstObject];')
  static function first(item:ObjCObject):String;

  @:objc.background
  @:objc('
  onNumber(1);
  onReal(0.5);
  onFlag(true);
  onSpot(@{@"x": @1, @"y": @2});
  onDone();
  ')
  static function report(onNumber:Int->Void, onReal:Float->Void, onFlag:(ok:Bool)->Void, onSpot:Spot->Void, onDone:Void->Void):Void;

  @:objc.available('iOS 99.0', 'macOS 99.0')
  @:objc('return @"new";')
  static function future():String;

  static function main():Void
  {
    Sys.println(mode(FAST) == FAST);
    Sys.println(bytes(haxe.io.Bytes.ofString('data')).toString());
    Sys.println(count([1, 2, 3]));
    Sys.println(swap({x: 1, y: 2}).x);
    final object:ObjCObject = keep('kept');
    Sys.println(first(object));
    object.release();
    report(value -> Sys.println(value), value -> Sys.println(value), value -> Sys.println(value), value -> Sys.println(value.x), () -> Sys.println('done'));
    Sys.println(future());
    Events.poll();
    Sys.println(Hardware.chipName());
  }
}
