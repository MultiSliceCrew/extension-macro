#import "extension_macro.h"

#include <deque>
#include <mutex>
#include <string>

static std::mutex em_queue_mutex;
static std::deque<std::string> em_queue;

extern "C" void em_emit(const char *name, const char *payload)
{
  std::string entry(name == NULL ? "" : name);
  entry.push_back('\x1f');
  entry.append(payload == NULL ? "" : payload);
  std::lock_guard<std::mutex> lock(em_queue_mutex);
  em_queue.push_back(entry);
}

extern "C" char *em_poll(void)
{
  std::lock_guard<std::mutex> lock(em_queue_mutex);
  if (em_queue.empty()) return NULL;
  std::string entry = em_queue.front();
  em_queue.pop_front();
  return strdup(entry.c_str());
}

extern "C" int em_pending(void)
{
  std::lock_guard<std::mutex> lock(em_queue_mutex);
  return (int)em_queue.size();
}

static std::mutex em_object_mutex;
static NSMutableDictionary<NSNumber *, id> *em_objects = nil;
static int em_object_next = 0;

int em_object_keep(id value)
{
  if (value == nil) return 0;
  std::lock_guard<std::mutex> lock(em_object_mutex);
  if (em_objects == nil) em_objects = [NSMutableDictionary dictionary];
  int handle = ++em_object_next;
  em_objects[@(handle)] = value;
  return handle;
}

id em_object(int handle)
{
  if (handle == 0) return nil;
  std::lock_guard<std::mutex> lock(em_object_mutex);
  return em_objects[@(handle)];
}

extern "C" void em_object_release(int handle)
{
  @autoreleasepool
  {
    id value = em_object(handle);
    std::lock_guard<std::mutex> lock(em_object_mutex);
    if (value != nil) [em_objects removeObjectForKey:@(handle)];
  }
}

extern "C" char *em_object_describe(int handle)
{
  @autoreleasepool
  {
    return em_cstr([em_object(handle) description]);
  }
}

extern "C" int em_object_count(void)
{
  std::lock_guard<std::mutex> lock(em_object_mutex);
  return (int)em_objects.count;
}
