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
| `@:objc.main` | function | Runs a `Void` body on the main thread |

Rules:

- Functions must be `static` and have explicit types.
- Supported types are `Int`, `Float`, `Bool`, `String`, `Void`, `Array<T>`, `Dynamic`, anonymous structures, `String->Void` and `Void->Void`.
- `String` arguments arrive as `NSString *` and `String` returns expect an `NSString *`.
- `Array`, `Dynamic` and anonymous structures travel as JSON: arguments arrive as `id` (`NSArray` or `NSDictionary`) and returns take any JSON object.
- `String->Void` and `Void->Void` arguments arrive as blocks (`void (^)(NSString *)` and `void (^)(void)`). Call them from any thread, once; the Haxe callback runs on the game thread.
- Code is compiled as Objective-C++ with ARC.

Helpers available inside every body (from `extension_macro.h`):

- `em_emit_ns(name, payload)`: sends an event to Haxe from any thread.
- `em_on_main(block)` and `em_async_main(block)`: run on the main thread.
- `em_key_window()`, plus `em_top_controller()` on iOS.

### Callbacks and JSON

```haxe
@:build(extension.macro.ObjC.build())
class Picker
{
  @:objc.ios('
  em_async_main(^{
    onResult([UIPasteboard generalPasteboard].string ?: @"");
  });
  ')
  public static function readLater(onResult:String->Void):Void;

  @:objc('return @{@"files": files, @"count": @(files.count)};')
  public static function describe(files:Array<String>):Dynamic;
}
```

## Events

Native callbacks are queued and delivered on the game thread.

```haxe
extension.macro.Events.on('controller.connected', name -> trace(name));
```

When Lime is present, the queue is polled automatically every frame, even if you listen before the application exists. Otherwise, call `Events.poll()` yourself. `Events.onJson` parses JSON payloads for you.

## Built-in modules

All modules are in `extension.macro.apple`:

- `Haptics`: impact, notification, selection.
- `Device`: model, system version, thermal state, low power mode, memory, memory used by the game, available memory, hardware keyboard, battery.
- `Screen`: safe area in points and pixels, scale, native scale, size in points and pixels, max refresh rate, brightness, keep awake.
- `Paths`: documents, library, caches, application support, temporary and bundle folders, free space, exclude from backup.
- `Clipboard`: get, set, hasText.
- `Url`: open, reveal in Finder.
- `Appearance`: dark mode, reduce motion, language.
- `Window` (macOS only): fullscreen, title, dock badge, attention requests, minimum size, aspect ratio.
- `Alert`: native alerts with button callbacks.
- `Notifications`: permission, schedule, cancel.
- `AudioSession` (iOS): output latency, buffer duration, sample rate, output route and devices, other audio playing, category, preferred buffer duration, route and interruption events.
- `Controllers`: count, names, product category, battery, charging, haptics support, light color, connect and disconnect events.
- `Share`: share sheet for text, links and files.
- `Hardware`: chip name (from `machdep.cpu.brand_string` on Mac and the model identifier on iPhone and iPad), cores with the performance and efficiency split, CPU used by the game, thread count, Metal GPU name, Apple GPU family, unified memory, GPU memory budget and Metal allocations, and on macOS how busy the GPU is.

```haxe
AudioSession.setCategory(AMBIENT, true);
AudioSession.watch();
Events.on('audio.route', route -> trace(route + ' ' + AudioSession.outputLatency()));
Events.on('audio.interruption', state -> trace(state));

Controllers.watch();
Events.on('controller.connected', name -> Controllers.setLight(0, 0xFF00FF));

Share.file(screenshotPath, 'New high score!');

trace(Hardware.chipName() + ', ' + Hardware.coresLabel());
trace('CPU ' + Math.round(Hardware.cpuUsage()) + '% | GPU ' + Hardware.gpuName() + ' ' + Hardware.gpuUtilization() + '%');
```
