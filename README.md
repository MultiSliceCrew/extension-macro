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
| `@:objc.main` | function | Runs a `Void` body on the main thread and waits for it |
| `@:objc.async` | function | Runs a `Void` body on the main thread without waiting |
| `@:objc.background` | function | Runs a `Void` body on a background thread |
| `@:objc.available(version, ...)` | function or class | Runs the body only on these systems or newer, such as `'iOS 14.0', 'macOS 11.0'`. Older systems get `0`, `false` or `null` |
| `@:objc.import(header, ...)` | class | Extra `#import` lines for the generated file |
| `@:objc.code(code)` | class | Shared Objective-C helpers placed before the functions |
| `@:objc.framework(name, ...)` | class | Frameworks linked on iOS and macOS, no Lime `<dependency>` needed |
| `@:objc.framework.ios(name, ...)`, `@:objc.framework.mac(name, ...)` | class | Frameworks linked on only one of them |
| `@:objc.library(name, ...)` | class | System libraries, such as `'sqlite3'` |

### Types

| Haxe | In the Objective-C body |
| --- | --- |
| `Int`, `Float`, `Bool` | `int`, `double`, `bool` |
| `String` | `NSString *` (`nil` for `null`) |
| `Null<Int>`, `Null<Float>`, `Null<Bool>` | `NSNumber *` (`nil` for `null`) |
| `Array<T>` | `NSArray *` |
| Structures, `haxe.DynamicAccess<T>` | `NSDictionary *` |
| `Dynamic` | `id` |
| `haxe.io.Bytes` | `NSData *` |
| `ObjCObject` | `id`, any object you want to keep |
| `enum abstract` and `typedef` | The type below them |
| `T->Void`, `Void->Void` | A block, `void (^)(T)` or `void (^)(void)` |

- Functions must be `static` and have explicit types.
- Arrays, structures and `Dynamic` travel as JSON, so they hold numbers, text, `true`, `false`, `null`, arrays and dictionaries.
- Blocks can be called from any thread, once. The Haxe function runs on the game thread.
- Code is compiled as Objective-C++ with ARC.

Helpers available inside every body (from `extension_macro.h`):

- `em_emit_ns(name, payload)`: sends an event to Haxe from any thread.
- `em_on_main(block)`, `em_async_main(block)` and `em_background(block)`: pick where code runs.
- `em_json_ns(object)`: turns an array or dictionary into JSON text.
- `em_key_window()`, plus `em_top_controller()` on iOS.

### Callbacks, bytes and structures

```haxe
@:build(extension.macro.ObjC.build())
class Picker
{
  @:objc.background
  @:objc('
  NSData *data = [NSData dataWithContentsOfFile:path];
  onDone(@{@"found": @(data != nil), @"size": @(data.length)});
  ')
  public static function inspect(path:String, onDone:{found:Bool, size:Int}->Void):Void;

  @:objc('return [data base64EncodedDataWithOptions:0];')
  public static function encode(data:haxe.io.Bytes):haxe.io.Bytes;
}
```

### Keeping objects

`ObjCObject` keeps an Objective-C object alive so later calls can use it. Call `release()` when you are done.

```haxe
@:objc('return [[AVAudioPlayer alloc] initWithContentsOfURL:[NSURL fileURLWithPath:path] error:nil];')
static function open(path:String):ObjCObject;

@:objc('[(AVAudioPlayer *)player play];')
static function play(player:ObjCObject):Void;
```

### Mistakes are found early

- Brackets, quotes, comments and `#if` blocks of every body are checked by Haxe on **every** target, so a missing `]` shows up in an Android or Windows build with the line it is on.
- A function that returns a value needs a `return`.
- Errors and warnings from clang point to the line in your `.hx` file. `-D extension_macro_no_lines` turns this off.
- An Objective-C exception inside a body does not close the game. The function returns `0`, `false` or `null` and the `macro.error` event says what happened.

`test/check.sh` compiles every module with the macOS and iOS SDKs. It runs on GitHub Actions for each change.

## Events

Native callbacks are queued and delivered on the game thread.

```haxe
extension.macro.Events.on('controller.connected', name -> trace(name));
```

When Lime is present, the queue is polled automatically every frame, even if you listen before the application exists. Otherwise, call `Events.poll()` yourself. `Events.onJson` parses JSON payloads for you.

## Built-in modules

All modules are in `extension.macro.apple`:

- `Haptics`: impact, notification, selection.
- `Device`: model, system version, thermal state, low power mode, memory, memory used by the game, available memory, hardware keyboard, battery level and charging.
- `Power`: performance mode (no App Nap and precise timers while it is on), thermal state, low power mode, and events for heat, low power, sleep, wake, memory warnings and switching apps.
- `Screen`: safe area in points and pixels, scale, native scale, size in points and pixels, max refresh rate, brightness, HDR headroom, keep awake, the list of screens, and events for screen changes and screen recording.
- `Files`: open files, open a folder, save a file with the system panels, move to the Trash, file size.
- `Images`: size and type without decoding, decoding of every format the system knows (HEIC, WebP, JPEG, PNG, GIF) into RGBA pixels at any size, conversion and saving.
- `Connection`: Wi-Fi, Ethernet or cellular, metered connections, and an event when it changes.
- `Secrets`: text kept in the Keychain, such as login tokens.
- `Voice`: text to speech with rate, language and the list of voices.
- `Profiler`: named intervals and marks that show up in Instruments.
- `Paths`: documents, library, caches, application support, temporary and bundle folders, free space, exclude from backup.
- `Clipboard`: text and images.
- `Url`: open, reveal in Finder.
- `Appearance`: dark mode, reduce motion, reduce transparency, increase contrast, text size, accent color, language, and an event when dark mode changes.
- `Window` (macOS only): fullscreen, title, dock badge, attention requests, minimum size, aspect ratio, always on top, opacity, hidden title bar, background color, moving to another screen, and events for visibility, fullscreen and screen changes.
- `MenuBar` (macOS only): items in the menu bar with shortcuts, check marks and Haxe callbacks.
- `Alert`: native alerts with button callbacks.
- `Notifications`: permission, schedule, cancel.
- `AudioSession`: output latency, buffer duration, sample rate, volume, output route, devices, preferred buffer duration and route events on iOS and macOS, plus other audio playing, category and interruption events on iOS.
- `Controllers`: count, names, product category, button layout, battery, charging, rumble, light color, connect and disconnect events.
- `Share`: share sheet for text, links and files.
- `Hardware`: chip name (from `machdep.cpu.brand_string` on Mac and the model identifier on iPhone and iPad), cores with the performance and efficiency split, CPU used by the game, thread count, Metal GPU name, Apple GPU family, unified memory, GPU memory budget and Metal allocations, and on macOS how busy the GPU is.

```haxe
Power.setPerformance(true, 'Playing a song');
Power.watch();
Events.on('power.thermal', state -> trace(state));

AudioSession.setCategory(AMBIENT, true);
AudioSession.watch();
Events.on('audio.route', route -> trace(route + ' ' + AudioSession.outputLatency()));
Events.on('audio.interruption', state -> trace(state));

Controllers.watch();
Events.on('controller.connected', name -> Controllers.setLight(0, 0xFF00FF));

Controllers.rumble(0, 0.8, 0.5, 0.15);

Share.file(screenshotPath, 'New high score!');

final cover = Images.load('cover.heic', 512);
trace(cover.width + 'x' + cover.height);

Files.pick(['zip', 'fnfmod'], true, paths -> trace(paths));

MenuBar.add('Mods', 'Open Mods Folder', () -> Url.reveal('mods'), 'o');

trace(Hardware.chipName() + ', ' + Hardware.coresLabel());
trace('CPU ' + Math.round(Hardware.cpuUsage()) + '% | GPU ' + Hardware.gpuName() + ' ' + Hardware.gpuUtilization() + '%');
```
