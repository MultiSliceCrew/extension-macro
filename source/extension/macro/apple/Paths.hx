package extension.macro.apple;

@:build(extension.macro.ObjC.build())
@:objc.code('
static NSString *em_paths_directory(NSSearchPathDirectory directory)
{
  NSArray<NSString *> *paths = NSSearchPathForDirectoriesInDomains(directory, NSUserDomainMask, YES);
  return paths.firstObject ?: @"";
}
')
class Paths
{
  @:objc('return em_paths_directory(NSDocumentDirectory);')
  public static function documents():String;

  @:objc('return em_paths_directory(NSLibraryDirectory);')
  public static function library():String;

  @:objc('return em_paths_directory(NSCachesDirectory);')
  public static function caches():String;

  @:objc('
  NSString *path = em_paths_directory(NSApplicationSupportDirectory);
  if (path.length > 0) [[NSFileManager defaultManager] createDirectoryAtPath:path withIntermediateDirectories:YES attributes:nil error:nil];
  return path;
  ')
  public static function applicationSupport():String;

  @:objc('return NSTemporaryDirectory() ?: @"";')
  public static function temporary():String;

  @:objc('return [NSBundle mainBundle].bundlePath ?: @"";')
  public static function bundle():String;

  @:objc('
  NSDictionary *attributes = [[NSFileManager defaultManager] attributesOfFileSystemForPath:NSHomeDirectory() error:nil];
  return [attributes[NSFileSystemFreeSize] doubleValue];
  ')
  public static function freeSpace():Float;

  @:objc('
  NSURL *url = [NSURL fileURLWithPath:path];
  return [url setResourceValue:@(exclude) forKey:NSURLIsExcludedFromBackupKey error:nil];
  ')
  public static function excludeFromBackup(path:String, exclude:Bool):Bool;
}
