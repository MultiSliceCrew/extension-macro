package extension.macro.apple;

@:build(extension.macro.ObjC.build())
@:objc.code('#if TARGET_OS_OSX
@interface EMMenuTarget : NSObject
+ (instancetype)shared;
- (void)choose:(NSMenuItem *)item;
@end

@implementation EMMenuTarget

+ (instancetype)shared
{
  static EMMenuTarget *target = nil;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    target = [[EMMenuTarget alloc] init];
  });
  return target;
}

- (void)choose:(NSMenuItem *)item
{
  em_emit_ns([NSString stringWithFormat:@"menu.%ld", (long)item.tag], @"");
}

@end

static NSMenu *em_menu_named(NSString *title, bool create)
{
  NSMenu *bar = NSApp.mainMenu;
  if (bar == nil)
  {
    if (!create) return nil;
    bar = [[NSMenu alloc] init];
    NSApp.mainMenu = bar;
  }
  for (NSMenuItem *item in bar.itemArray)
    if (item.submenu != nil && [item.submenu.title isEqualToString:title]) return item.submenu;
  if (!create) return nil;
  NSMenuItem *holder = [[NSMenuItem alloc] initWithTitle:title action:nil keyEquivalent:@""];
  NSMenu *menu = [[NSMenu alloc] initWithTitle:title];
  menu.autoenablesItems = NO;
  holder.submenu = menu;
  [bar addItem:holder];
  return menu;
}

static NSMenuItem *em_menu_item(int identifier)
{
  for (NSMenuItem *holder in NSApp.mainMenu.itemArray)
  {
    NSMenuItem *item = [holder.submenu itemWithTag:identifier];
    if (item != nil) return item;
  }
  return nil;
}
#endif
')
class MenuBar
{
  static final FIRST_ID:Int = 7000;

  static var next:Int = FIRST_ID;

  public static function add(menu:String, title:String, onChoose:Void->Void, key:String = ''):Int
  {
    final id:Int = next++;
    Events.on('menu.' + id, _ -> onChoose());
    nativeAdd(menu, title, key, id);
    return id;
  }

  public static function remove(id:Int):Void
  {
    Events.off('menu.' + id);
    nativeRemove(id);
  }

  @:objc.main
  @:objc.mac('
  NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:(title ?: @"") action:@selector(choose:) keyEquivalent:(key ?: @"")];
  item.target = [EMMenuTarget shared];
  item.tag = identifier;
  item.enabled = YES;
  [em_menu_named(menu ?: @"", true) addItem:item];
  ')
  static function nativeAdd(menu:String, title:String, key:String, identifier:Int):Void;

  @:objc.main
  @:objc.mac('
  NSMenuItem *item = em_menu_item(identifier);
  [item.menu removeItem:item];
  ')
  static function nativeRemove(identifier:Int):Void;

  @:objc.main
  @:objc.mac('[em_menu_named(menu ?: @"", true) addItem:[NSMenuItem separatorItem]];')
  public static function addSeparator(menu:String):Void;

  @:objc.main
  @:objc.mac('em_menu_item(id).enabled = enabled;')
  public static function setEnabled(id:Int, enabled:Bool):Void;

  @:objc.main
  @:objc.mac('em_menu_item(id).state = checked ? NSControlStateValueOn : NSControlStateValueOff;')
  public static function setChecked(id:Int, checked:Bool):Void;

  @:objc.main
  @:objc.mac('em_menu_item(id).title = title ?: @"";')
  public static function setTitle(id:Int, title:String):Void;
}
