// shaderpack redefines these two macros to collect the Xbox register source
// for each PC buffer member. A regular shader compile needs only the fields.
#ifndef SMALL_GLOBAL_CBUFFER_FX
#define SMALL_GLOBAL_CBUFFER_FX
#define CBUFFER_CONST(buffer, type, field, reg) type field;
#define CBUFFER_CONST_ARRAY(buffer, type, field, extent, reg) type field extent;
#ifndef TPL_BIND
#define TPL_BIND(slot)
#endif
#endif
