/*
 * glxfix: lets the Android emulator use VirtualGL's EGL back end.
 *
 * The emulator's GLX config scan (gfxstream EglOsApi_glx.cpp) drops every
 * GLXFBConfig for which any glXGetFBConfigAttrib() query fails. VirtualGL's EGL
 * back end rejects GLX_MAX_PBUFFER_WIDTH/HEIGHT/PIXELS, so all of its configs are
 * dropped and the emulator stops with "Failed to find exactly 1 GLES 2.x config".
 *
 * This library is preloaded ahead of VirtualGL. Its glXGetFBConfigAttrib() calls
 * VirtualGL's and, only when one of those three queries fails, answers with the
 * usual NVIDIA limits instead (Mesa does the same with fixed values).
 *
 * The emulator does not call glXGetFBConfigAttrib() directly: it dlopen()s its own
 * libGL.so.1 by full path and looks the functions up with dlsym() on that handle,
 * which would bypass a preloaded symbol. So dlopen() of a libGL under the emulator's
 * folder returns the global handle instead, whose lookup order is: this library,
 * then VirtualGL, then the system libGL. Every other dlopen() is passed on unchanged.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stddef.h>
#include <string.h>

#define GLX_MAX_PBUFFER_WIDTH 0x8016
#define GLX_MAX_PBUFFER_HEIGHT 0x8017
#define GLX_MAX_PBUFFER_PIXELS 0x8018
#define MAX_PBUFFER_SIDE 16384

#ifndef GLXFIX_PATH_PREFIX
#define GLXFIX_PATH_PREFIX "/opt/android/emulator/"
#endif

typedef int (*get_attrib_fn)(void *, void *, int, int *);
typedef void *(*dlopen_fn)(const char *, int);

static int is_emulator_libgl(const char *file)
{
    return file != NULL
        && strncmp(file, GLXFIX_PATH_PREFIX, strlen(GLXFIX_PATH_PREFIX)) == 0
        && strstr(file, "/libGL.so") != NULL;
}

void *dlopen(const char *file, int flags)
{
    static dlopen_fn next_dlopen;
    if (next_dlopen == NULL)
        next_dlopen = (dlopen_fn)dlsym(RTLD_NEXT, "dlopen");
    if (next_dlopen == NULL)
        return NULL;
    if (is_emulator_libgl(file))
        return next_dlopen(NULL, flags);
    return next_dlopen(file, flags);
}

int glXGetFBConfigAttrib(void *dpy, void *config, int attribute, int *value)
{
    static get_attrib_fn next_get_attrib;
    if (next_get_attrib == NULL)
        next_get_attrib = (get_attrib_fn)dlsym(RTLD_NEXT, "glXGetFBConfigAttrib");
    if (next_get_attrib == NULL)
        return 2; /* GLX_BAD_SCREEN: no GLX implementation behind us */

    int result = next_get_attrib(dpy, config, attribute, value);
    if (result == 0 || value == NULL)
        return result;
    switch (attribute) {
    case GLX_MAX_PBUFFER_WIDTH:
    case GLX_MAX_PBUFFER_HEIGHT:
        *value = MAX_PBUFFER_SIDE;
        return 0;
    case GLX_MAX_PBUFFER_PIXELS:
        *value = MAX_PBUFFER_SIDE * MAX_PBUFFER_SIDE;
        return 0;
    default:
        return result;
    }
}
