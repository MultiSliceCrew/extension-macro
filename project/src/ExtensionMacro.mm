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
