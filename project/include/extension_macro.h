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

#ifdef __cplusplus
}
#endif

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
  return [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingFragmentsAllowed error:nil];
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

static inline void em_on_main(void (^block)(void))
{
  if ([NSThread isMainThread]) block();
  else dispatch_sync(dispatch_get_main_queue(), block);
}

static inline void em_async_main(void (^block)(void))
{
  dispatch_async(dispatch_get_main_queue(), block);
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
