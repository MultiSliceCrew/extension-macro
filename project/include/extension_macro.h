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
  while (controller.presentedViewController != nil) controller = controller.presentedViewController;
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
