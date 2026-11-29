# extension-macro

Haxe macros for writing native game features for **iOS** and **macOS** with Objective-C, straight from Haxe/Lime code.

Write the Objective-C body inside metadata and the build macro generates the `.mm` file, the C bridge, the hxcpp build rules and the Haxe call for you. On every other platform the function falls back to its Haxe body, or to a default value.

## Install

```bash
haxelib git extension-macro https://github.com/MultiSliceCrew/extension-macro
```

```xml
<haxelib name="extension-macro" if="ios || mac" />
```

## Writing native code

```haxe
@:build(extension.macro.ObjC.build())
@:objc.import('<GameController/GameController.h>')
@:objc.framework('GameController')
class Controllers
{
  @:objc('return (int)[GCController controllers].count;')
  public static function count():Int;

  @:objc.ios('return [UIDevice currentDevice].model;')
  @:objc.mac('return @"Mac";')
  public static function deviceKind():String
  {
    return 'Unknown';
  }
}
```

| Metadata | Where | What it does |
| --- | --- | --- |
| `@:objc(code)` | function | Objective-C body used on iOS and macOS |
| `@:objc.ios(code)` | function | Body used only on iOS (wins over `@:objc`) |
| `@:objc.mac(code)` | function | Body used only on macOS (wins over `@:objc`) |
| `@:objc.import(header, ...)` | class | Extra `#import` lines for the generated file |
| `@:objc.code(code)` | class | Shared Objective-C helpers placed before the functions |
| `@:objc.framework(name, ...)` | class | Frameworks linked on macOS (add a Lime `<dependency>` for iOS) |

Rules:

- Functions must be `static` and have explicit types.
- Supported types are `Int`, `Float`, `Bool`, `String` and `Void`.
- `String` arguments arrive as `NSString *` and `String` returns expect an `NSString *`.
- Code is compiled as Objective-C++ with ARC.

Helpers available inside every body (from `extension_macro.h`):

- `em_emit_ns(name, payload)`: sends an event to Haxe from any thread.
- `em_on_main(block)` and `em_async_main(block)`: run on the main thread.
- `em_key_window()`, plus `em_top_controller()` on iOS.

## Events

Native callbacks are queued and delivered on the game thread.

```haxe
extension.macro.Events.on('controller.connected', name -> trace(name));
```

When Lime is present, the queue is polled automatically every frame. Otherwise, call `Events.poll()` yourself.

## Built-in modules

All modules are in `extension.macro.apple`:

- `Haptics`: impact, notification, selection.
- `Device`: model, system version, thermal state, low power mode, memory, battery.
- `Screen`: safe area, scale, max refresh rate, brightness, keep awake.
- `Clipboard`: get, set, hasText.
- `Url`: open, reveal in Finder.
- `Appearance`: dark mode, reduce motion, language.
- `Window` (macOS only): fullscreen, title, dock badge, attention requests, minimum size, aspect ratio.
- `Alert`: native alerts with button callbacks.
- `Notifications`: permission, schedule, cancel.
