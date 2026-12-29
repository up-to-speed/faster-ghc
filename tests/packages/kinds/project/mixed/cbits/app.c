#ifdef __APPLE__
#include <CoreFoundation/CoreFoundation.h>

int length_of(const char *text)
{
    CFStringRef s = CFStringCreateWithCString(NULL, text, kCFStringEncodingUTF8);
    int n = (int)CFStringGetLength(s);
    CFRelease(s);
    return n;
}
#else
#include <string.h>

int length_of(const char *text) { return (int)strlen(text); }
#endif
