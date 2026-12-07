#ifndef FX_VK_BINDING
#define FX_VK_BINDING
#ifdef __spirv__
#define FX_VK(slot) [[vk::binding(slot, 0)]]
#else
#define FX_VK(slot)
#endif
#endif
