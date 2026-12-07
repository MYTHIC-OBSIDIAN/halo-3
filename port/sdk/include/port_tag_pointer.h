// Runtime representation of a four-byte cache field. C++ pointer conversions
// resolve its guest address. Pointer-sized integer casts preserve the host address.
#ifndef PORT_TAG_POINTER_H
#define PORT_TAG_POINTER_H
#include "port_tag_address.h"

template<typename T>
struct s_tag_pointer {
    unsigned int value;

    __forceinline T *get() const { return (T *)port_tag_decode(value); }
    __forceinline operator T *() const { return get(); }
    __forceinline T *get() const volatile { return (T *)port_tag_decode(value); }
    __forceinline operator T *() const volatile { return get(); }
    template<typename U> __forceinline explicit operator U *() const { return (U *)get(); }
    __forceinline explicit operator __UINTPTR_TYPE__() const { return (__UINTPTR_TYPE__)get(); }
    __forceinline explicit operator __INTPTR_TYPE__() const { return (__INTPTR_TYPE__)get(); }
    template<typename U> __forceinline explicit operator U() const { return (U)(unsigned __int64)value; }
    __forceinline T *operator->() const { return get(); }
    __forceinline bool operator!() const { return value == 0; }
    __forceinline T *operator=(T *ptr) {
        value = port_tag_encode(ptr);
        return ptr;
    }
};
static_assert(sizeof(s_tag_pointer<void>) == 4, "serialized tag address");
#endif
