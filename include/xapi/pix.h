#ifndef XAPI_PIX_H
#define XAPI_PIX_H

#include <stddef.h>
#include <stdarg.h>

typedef int (*pix_debug_monitor_callback)(int event, int value);

extern "C" {
int RtlVsnprintf(char *destination, size_t count, const char *format, va_list arguments);
#if defined(_XBOX) && !defined(__clang__)
__declspec(dllimport) extern pix_debug_monitor_callback *KeDebugMonitorData;
#else
extern pix_debug_monitor_callback *KeDebugMonitorData;
#endif
void pix_set_marker(const char *format, va_list *arguments);
}

#endif // XAPI_PIX_H
