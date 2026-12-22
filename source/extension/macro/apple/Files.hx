package extension.macro.apple;

@:build(extension.macro.ObjC.build())
@:objc.import('<UniformTypeIdentifiers/UniformTypeIdentifiers.h>')
@:objc.framework('UniformTypeIdentifiers')
@:objc.code('
API_AVAILABLE(ios(14.0), macos(11.0))
static NSArray<UTType *> *em_files_types(NSArray *extensions)
{
  NSMutableArray<UTType *> *types = [NSMutableArray array];
  for (id extension in extensions)
  {
    UTType *type = [extension isKindOfClass:[NSString class]] ? [UTType typeWithFilenameExtension:extension] : nil;
    if (type != nil) [types addObject:type];
  }
  return types;
}

static NSArray *em_files_paths(NSArray<NSURL *> *urls)
{
  NSMutableArray *paths = [NSMutableArray array];
  for (NSURL *url in urls)
    if (url.path != nil) [paths addObject:url.path];
  return paths;
}

#if TARGET_OS_IPHONE
@interface EMFilePicker : NSObject <UIDocumentPickerDelegate>
@property (nonatomic, copy) void (^finish)(NSArray *paths);
@end

static NSMutableSet<EMFilePicker *> *em_files_pickers = nil;

@implementation EMFilePicker

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls
{
  [self close:em_files_paths(urls)];
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller
{
  [self close:@[]];
}

- (void)close:(NSArray *)paths
{
  if (self.finish != nil) self.finish(paths);
  self.finish = nil;
  [em_files_pickers removeObject:self];
}

@end

static void em_files_present(UIDocumentPickerViewController *controller, void (^finish)(NSArray *))
{
  UIViewController *top = em_top_controller();
  if (top == nil)
  {
    finish(@[]);
    return;
  }
  EMFilePicker *picker = [[EMFilePicker alloc] init];
  picker.finish = finish;
  if (em_files_pickers == nil) em_files_pickers = [NSMutableSet set];
  [em_files_pickers addObject:picker];
  controller.delegate = picker;
  [top presentViewController:controller animated:YES completion:nil];
}
#endif
')
class Files
{
  @:objc.async
  @:objc.ios('
  if (@available(iOS 14.0, *))
  {
    NSArray<UTType *> *types = em_files_types(extensions);
    UIDocumentPickerViewController *controller = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:(types.count > 0 ? types : @[UTTypeItem]) asCopy:YES];
    controller.allowsMultipleSelection = multiple;
    em_files_present(controller, onResult);
    return;
  }
  onResult(@[]);
  ')
  @:objc.mac('
  NSOpenPanel *panel = [NSOpenPanel openPanel];
  panel.canChooseFiles = YES;
  panel.canChooseDirectories = NO;
  panel.allowsMultipleSelection = multiple;
  if (@available(macOS 11.0, *))
  {
    NSArray<UTType *> *types = em_files_types(extensions);
    if (types.count > 0) panel.allowedContentTypes = types;
  }
  [panel beginWithCompletionHandler:^(NSModalResponse response) {
    onResult(response == NSModalResponseOK ? em_files_paths(panel.URLs) : @[]);
  }];
  ')
  public static function pick(extensions:Array<String>, multiple:Bool, onResult:Array<String>->Void):Void
  {
    onResult([]);
  }

  @:objc.async
  @:objc.ios('
  if (@available(iOS 14.0, *))
  {
    UIDocumentPickerViewController *controller = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeFolder] asCopy:NO];
    em_files_present(controller, ^(NSArray *paths) {
      onResult(paths.firstObject);
    });
    return;
  }
  onResult(nil);
  ')
  @:objc.mac('
  NSOpenPanel *panel = [NSOpenPanel openPanel];
  panel.canChooseFiles = NO;
  panel.canChooseDirectories = YES;
  panel.canCreateDirectories = YES;
  [panel beginWithCompletionHandler:^(NSModalResponse response) {
    onResult(response == NSModalResponseOK ? panel.URL.path : nil);
  }];
  ')
  public static function pickFolder(onResult:String->Void):Void
  {
    onResult('');
  }

  @:objc.async
  @:objc.ios('
  if (@available(iOS 14.0, *))
  {
    if (path.length > 0 && [[NSFileManager defaultManager] fileExistsAtPath:path])
    {
      UIDocumentPickerViewController *controller = [[UIDocumentPickerViewController alloc] initForExportingURLs:@[[NSURL fileURLWithPath:path]] asCopy:YES];
      em_files_present(controller, ^(NSArray *paths) {
        onResult(paths.count > 0);
      });
      return;
    }
  }
  onResult(false);
  ')
  @:objc.mac('
  NSSavePanel *panel = [NSSavePanel savePanel];
  panel.nameFieldStringValue = name.length > 0 ? name : (path.lastPathComponent ?: @"");
  panel.canCreateDirectories = YES;
  [panel beginWithCompletionHandler:^(NSModalResponse response) {
    NSURL *target = panel.URL;
    if (response != NSModalResponseOK || target == nil || path.length == 0)
    {
      onResult(false);
      return;
    }
    NSFileManager *manager = [NSFileManager defaultManager];
    [manager removeItemAtURL:target error:nil];
    onResult([manager copyItemAtURL:[NSURL fileURLWithPath:path] toURL:target error:nil]);
  }];
  ')
  public static function save(path:String, name:String, onResult:Bool->Void):Void
  {
    onResult(false);
  }

  @:objc.available('iOS 11.0', 'macOS 10.8')
  @:objc('
  if (path.length == 0) return false;
  return [[NSFileManager defaultManager] trashItemAtURL:[NSURL fileURLWithPath:path] resultingItemURL:nil error:nil];
  ')
  public static function trash(path:String):Bool;

  @:objc('
  if (path.length == 0) return -1;
  NSNumber *size = nil;
  [[NSURL fileURLWithPath:path] getResourceValue:&size forKey:NSURLFileSizeKey error:nil];
  return size == nil ? -1 : size.doubleValue;
  ')
  public static function size(path:String):Float
  {
    return -1;
  }
}
