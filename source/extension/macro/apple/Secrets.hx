package extension.macro.apple;

@:build(extension.macro.ObjC.build())
@:objc.import('<Security/Security.h>')
@:objc.framework('Security')
@:objc.code('
static NSMutableDictionary *em_secrets_query(NSString *key)
{
  return [@{
    (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
    (__bridge id)kSecAttrService: [NSBundle mainBundle].bundleIdentifier ?: @"extension-macro",
    (__bridge id)kSecAttrAccount: key ?: @""
  } mutableCopy];
}
')
class Secrets
{
  @:objc('
  NSMutableDictionary *query = em_secrets_query(key);
  if (value == nil) return SecItemDelete((__bridge CFDictionaryRef)query) == errSecSuccess;
  NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
  OSStatus status = SecItemUpdate((__bridge CFDictionaryRef)query, (__bridge CFDictionaryRef)@{(__bridge id)kSecValueData: data});
  if (status == errSecItemNotFound)
  {
    query[(__bridge id)kSecValueData] = data;
    query[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleAfterFirstUnlock;
    status = SecItemAdd((__bridge CFDictionaryRef)query, NULL);
  }
  return status == errSecSuccess;
  ')
  public static function set(key:String, value:Null<String>):Bool;

  @:objc('
  NSMutableDictionary *query = em_secrets_query(key);
  query[(__bridge id)kSecReturnData] = @YES;
  query[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
  CFTypeRef result = NULL;
  if (SecItemCopyMatching((__bridge CFDictionaryRef)query, &result) != errSecSuccess || result == NULL) return nil;
  NSData *data = (__bridge_transfer NSData *)result;
  return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
  ')
  public static function get(key:String):Null<String>;

  @:objc('return SecItemDelete((__bridge CFDictionaryRef)em_secrets_query(key)) == errSecSuccess;')
  public static function remove(key:String):Bool;

  public static function has(key:String):Bool
  {
    return get(key) != null;
  }
}
