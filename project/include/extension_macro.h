#pragma once

#include <TargetConditionals.h>
#include <stdlib.h>
#include <string.h>
#import <Foundation/Foundation.h>

#if TARGET_OS_IPHONE
#import <UIKit/UIKit.h>
#else
#import <AppKit/AppKit.h>
#endif

#ifdef __cplusplus
extern "C" {
#endif

void em_emit(const char *name, const char *payload);
char *em_poll(void);
int em_pending(void);
void em_object_release(int handle);
char *em_object_describe(int handle);
int em_object_count(void);

#ifdef __cplusplus
}
#endif

id em_object(int handle);
int em_object_keep(id value);

static inline char *em_cstr(NSString *value)
{
  if (value == nil) return NULL;
  const char *utf8 = [value UTF8String];
  return utf8 == NULL ? NULL : strdup(utf8);
}

static inline void em_emit_ns(NSString *name, NSString *payload)
{
  em_emit(name == nil ? "" : [name UTF8String], payload == nil ? "" : [payload UTF8String]);
}

static inline id em_json_parse(const char *value)
{
  if (value == NULL || value[0] == 0) return nil;
  NSData *data = [NSData dataWithBytes:value length:strlen(value)];
  id result = [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingFragmentsAllowed error:nil];
  return result == [NSNull null] ? nil : result;
}

static inline char *em_json_string(id value)
{
  if (value == nil || value == [NSNull null]) return NULL;
  if (![NSJSONSerialization isValidJSONObject:value])
  {
    if ([value isKindOfClass:[NSString class]] || [value isKindOfClass:[NSNumber class]]) value = @[value];
    else return NULL;
    NSData *wrapped = [NSJSONSerialization dataWithJSONObject:value options:0 error:nil];
    if (wrapped == nil) return NULL;
    NSString *text = [[NSString alloc] initWithData:wrapped encoding:NSUTF8StringEncoding];
    return em_cstr([text substringWithRange:NSMakeRange(1, text.length - 2)]);
  }
  NSData *data = [NSJSONSerialization dataWithJSONObject:value options:0 error:nil];
  if (data == nil) return NULL;
  return em_cstr([[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding]);
}

static inline NSString *em_json_ns(id value)
{
  char *text = em_json_string(value);
  if (text == NULL) return @"";
  NSString *result = [NSString stringWithUTF8String:text];
  free(text);
  return result ?: @"";
}

static inline char *em_bytes(NSData *value)
{
  if (value == nil || value.length > (NSUInteger)0x7ffffff0) return NULL;
  int length = (int)value.length;
  char *result = (char *)malloc((size_t)length + 8);
  if (result == NULL) return NULL;
  memset(result, 0, 8);
  memcpy(result, &length, sizeof(length));
  if (length > 0) memcpy(result + 8, value.bytes, (size_t)length);
  return result;
}

static inline void em_report_exception(NSString *place, NSException *error)
{
  NSLog(@"%@: %@ (%@)", place, error.name, error.reason);
  em_emit_ns(@"macro.error", em_json_ns(@{@"place": place ?: @"", @"name": error.name ?: @"", @"reason": error.reason ?: @""}));
}

static inline void em_on_main(void (^block)(void))
{
  if ([NSThread isMainThread]) block();
  else dispatch_sync(dispatch_get_main_queue(), block);
}

static inline void em_async_main(void (^block)(void))
{
  dispatch_async(dispatch_get_main_queue(), block);
}

static inline void em_background(void (^block)(void))
{
  dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_HIGH, 0), ^{
    @autoreleasepool
    {
      block();
    }
  });
}

#if TARGET_OS_IPHONE
static inline UIWindow *em_key_window(void)
{
  UIWindow *found = nil;
  if (@available(iOS 13.0, *))
  {
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes)
    {
      if (![scene isKindOfClass:[UIWindowScene class]]) continue;
      for (UIWindow *window in ((UIWindowScene *)scene).windows)
      {
        if (window.isKeyWindow) return window;
        if (found == nil) found = window;
      }
    }
  }
  if (found == nil)
  {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    found = [UIApplication sharedApplication].keyWindow;
    if (found == nil) found = [[UIApplication sharedApplication].windows firstObject];
#pragma clang diagnostic pop
  }
  return found;
}

static inline UIViewController *em_top_controller(void)
{
  UIViewController *controller = em_key_window().rootViewController;
  while (controller != nil)
  {
    if (controller.presentedViewController != nil && !controller.presentedViewController.isBeingDismissed)
      controller = controller.presentedViewController;
    else if ([controller isKindOfClass:[UINavigationController class]] && ((UINavigationController *)controller).visibleViewController != nil)
      controller = ((UINavigationController *)controller).visibleViewController;
    else if ([controller isKindOfClass:[UITabBarController class]] && ((UITabBarController *)controller).selectedViewController != nil)
      controller = ((UITabBarController *)controller).selectedViewController;
    else
      break;
  }
  return controller;
}
#else
static inline NSWindow *em_key_window(void)
{
  NSWindow *window = [NSApp keyWindow];
  if (window == nil) window = [NSApp mainWindow];
  if (window == nil && [[NSApp windows] count] > 0) window = [[NSApp windows] firstObject];
  return window;
}
#endif
