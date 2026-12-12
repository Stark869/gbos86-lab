// gbOS86: the two vendor calls of libnativewindow the importer needs. They are exported by the device's
// libnativewindow.so (version LIBNATIVEWINDOW, checked on Google's build 17068098), which is on the public library
// list, but the NDK's stub does not declare them: looked up with dlsym at first use. When the device lacks one,
// createFromHandle fails (-ENOSYS) and the importer refuses the dmabuf, as it does for any buffer it cannot import.
#pragma once
#include <android/data_space.h>
#include <android/hardware_buffer.h>
#include <cutils/native_handle.h>
#include <dlfcn.h>

enum CreateFromHandleMethod {
    AHARDWAREBUFFER_CREATE_FROM_HANDLE_METHOD_REGISTER = 0,
    AHARDWAREBUFFER_CREATE_FROM_HANDLE_METHOD_CLONE = 1,
};

namespace gbos_vndk {
inline void* findNativeWindowSymbol(const char* name) {
    static void* library = dlopen("libnativewindow.so", RTLD_NOW | RTLD_NOLOAD);
    if (!library) library = dlopen("libnativewindow.so", RTLD_NOW);
    return library ? dlsym(library, name) : nullptr;
}
}  // namespace gbos_vndk

// true when the device offers AHardwareBuffer_createFromHandle (the compositor advertises dmabufs only then).
inline bool AHardwareBuffer_canCreateFromHandle() {
    return gbos_vndk::findNativeWindowSymbol("AHardwareBuffer_createFromHandle") != nullptr;
}

inline int AHardwareBuffer_createFromHandle(const AHardwareBuffer_Desc* desc, const native_handle_t* handle,
                                            int32_t method, AHardwareBuffer** outBuffer) {
    using Fn = int (*)(const AHardwareBuffer_Desc*, const native_handle_t*, int32_t, AHardwareBuffer**);
    static Fn fn = reinterpret_cast<Fn>(gbos_vndk::findNativeWindowSymbol("AHardwareBuffer_createFromHandle"));
    return fn ? fn(desc, handle, method, outBuffer) : -38;  // -ENOSYS
}

inline int AHardwareBuffer_setDataSpace(AHardwareBuffer* buffer, ADataSpace dataSpace) {
    using Fn = int (*)(AHardwareBuffer*, ADataSpace);
    static Fn fn = reinterpret_cast<Fn>(gbos_vndk::findNativeWindowSymbol("AHardwareBuffer_setDataSpace"));
    return fn ? fn(buffer, dataSpace) : -38;
}
