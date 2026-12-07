#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#import <Foundation/Foundation.h>
#include "gpu_backend.h"
#include "../../shaders/shader_pack.h"
#include <memory>
extern "C" {
#include "../runtime/port_window.h"
#include "../runtime/port_runtime.h"
}

// This subset is exercised through the same frame / surface / present seam as
// the game renderer. Only the presentation probe constructs a partial ops table.
namespace {
constexpr unsigned slots = 3;
constexpr size_t slice = 64 * 1024;

struct Buffer { id<MTLBuffer> resource; };
struct Metal {
    s_gpu_backend api = {};
    id<MTLDevice> device;
    id<MTLCommandQueue> queue;
    id<MTLBuffer> upload;
    id<MTLLibrary> library;
    NSMutableDictionary<NSNumber *, id<MTLFunction>> *functions;
    id<MTLRenderPipelineState> pipeline;
    id<MTLBinaryArchive> archive;
    NSURL *archiveURL;
    CAMetalLayer *layer;
    id<CAMetalDrawable> drawable;
    id<MTLTexture> depth;
    id<MTLCommandBuffer> commands, pending[slots];
    unsigned frame = 0;
    size_t cursor = 0;
};
Metal *state(s_gpu_backend *gpu) { return reinterpret_cast<Metal *>(gpu); }

void report(NSError *error)
{
    if (error) { port_write_error(error.localizedDescription.UTF8String); port_write_error("\n"); }
}

bool make_pipeline(Metal &m, NSString *path)
{
    NSError *error = nil;
    m.library = [m.device newLibraryWithURL:[NSURL fileURLWithPath:path] error:&error];
    if (!m.library) { report(error); return false; }
    MTLRenderPipelineDescriptor *p = [MTLRenderPipelineDescriptor new];
    p.vertexFunction = [m.library newFunctionWithName:@"h3_rect"];
    p.fragmentFunction = [m.library newFunctionWithName:@"h3_rect_color"];
    if (!p.vertexFunction || !p.fragmentFunction) return false;
    p.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
    p.depthAttachmentPixelFormat = MTLPixelFormatDepth32Float;
    NSFileManager *fs = NSFileManager.defaultManager;
    NSURL *cache = [[fs URLsForDirectory:NSCachesDirectory inDomains:NSUserDomainMask].firstObject
                    URLByAppendingPathComponent:@"Halo3" isDirectory:YES];
    if ([fs createDirectoryAtURL:cache withIntermediateDirectories:YES attributes:nil error:nil]) {
        m.archiveURL = [cache URLByAppendingPathComponent:@"metal3-pipelines.bin"];
        MTLBinaryArchiveDescriptor *desc = [MTLBinaryArchiveDescriptor new];
        if ([fs fileExistsAtPath:m.archiveURL.path]) desc.url = m.archiveURL;
        m.archive = [m.device newBinaryArchiveWithDescriptor:desc error:nil];
        if (!m.archive && desc.url) { desc.url = nil; m.archive = [m.device newBinaryArchiveWithDescriptor:desc error:nil]; }
        if (m.archive && [m.archive addRenderPipelineFunctionsWithDescriptor:p error:nil]) {
            p.binaryArchives = @[m.archive];
            NSURL *tmp = [cache URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
            if ([m.archive serializeToURL:tmp error:nil]) {
                if (rename(tmp.fileSystemRepresentation, m.archiveURL.fileSystemRepresentation)) [fs removeItemAtURL:tmp error:nil];
            }
        }
    }
    m.pipeline = [m.device newRenderPipelineStateWithDescriptor:p error:&error];
    report(error);
    return m.pipeline != nil;
}

gpu_result wait_slot(s_gpu_backend *gpu, uint32_t slot)
{
    Metal &m = *state(gpu);
    if (slot >= slots) return k_gpu_error;
    [m.pending[slot] waitUntilCompleted];
    if (m.pending[slot].error) { report(m.pending[slot].error); return k_gpu_device_lost; }
    m.pending[slot] = nil;
    return k_gpu_ok;
}
gpu_result begin(s_gpu_backend *gpu)
{
    Metal &m = *state(gpu);
    if (wait_slot(gpu, m.frame) != k_gpu_ok) return k_gpu_device_lost;
    m.cursor = 0;
    m.commands = [m.queue commandBuffer];
    return m.commands ? k_gpu_ok : k_gpu_device_lost;
}
// CPU writes only the current completed frame slot. Offsets serve both
// setVertexBuffer and direct GPU pointers in Metal 3 argument buffers.
bool allocate(Metal &m, size_t n, size_t &offset)
{
    size_t start = (m.cursor + 255) & ~size_t(255);
    if (n > slice - start) return false;
    offset = slice * m.frame + start;
    m.cursor = start + n;
    return true;
}
gpu_result surface(s_gpu_backend *gpu, uint32_t system, void *, uintptr_t native)
{
    if (system != k_gpu_window_system_metal || !native) return k_gpu_unsupported;
    Metal &m = *state(gpu);
    m.layer = (__bridge CAMetalLayer *)(void *)native;
    m.layer.device = m.device;
    m.layer.pixelFormat = MTLPixelFormatBGRA8Unorm;
    m.layer.framebufferOnly = NO; // the validation pass reads one pixel
    return k_gpu_ok;
}
gpu_result acquire(s_gpu_backend *gpu, uint32_t *index)
{
    Metal &m = *state(gpu);
    m.drawable = [m.layer nextDrawable];
    if (!m.drawable) return k_gpu_not_ready;
    *index = m.frame;
    return k_gpu_ok;
}
gpu_result present(s_gpu_backend *gpu)
{
    Metal &m = *state(gpu);
    if (!m.drawable || !m.commands) return k_gpu_error;
    [m.commands presentDrawable:m.drawable];
    return k_gpu_ok;
}
gpu_result end(s_gpu_backend *gpu, uint32_t wait)
{
    Metal &m = *state(gpu);
    unsigned slot = m.frame;
    m.pending[slot] = m.commands;
    [m.commands commit];
    m.frame = (slot + 1) % slots;
    m.drawable = nil;
    m.commands = nil;
    return wait ? wait_slot(gpu,slot) : k_gpu_ok;
}
bool draw(Metal &m, size_t &readback)
{
    id<MTLTexture> color = m.drawable.texture;
    if (!m.depth || m.depth.width != color.width || m.depth.height != color.height) {
        MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatDepth32Float
            width:color.width height:color.height mipmapped:NO];
        d.storageMode = MTLStorageModeMemoryless;
        d.usage = MTLTextureUsageRenderTarget;
        m.depth = [m.device newTextureWithDescriptor:d];
        if (!m.depth) return false;
    }
    MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
    pass.colorAttachments[0].texture = color;
    pass.colorAttachments[0].loadAction = MTLLoadActionClear;
    pass.colorAttachments[0].storeAction = MTLStoreActionStore;
    pass.colorAttachments[0].clearColor = MTLClearColorMake(0.02,0.05,0.09,1);
    pass.depthAttachment.texture = m.depth;
    pass.depthAttachment.loadAction = MTLLoadActionClear;
    pass.depthAttachment.storeAction = MTLStoreActionDontCare;
    pass.depthAttachment.clearDepth = 1;
    static const float vertices[][8] = {
        {-.6f,-.5f,0,1, 0,1,0,1}, {-.6f,.5f,0,1, 0,1,0,1}, {.6f,-.5f,0,1, 0,1,0,1}
    };
    size_t v, args;
    if (!allocate(m,sizeof(vertices),v) || !allocate(m,sizeof(uint64_t),args) || !allocate(m,256,readback))
        return false;
    char *cpu = (char *)m.upload.contents;
    memcpy(cpu + v, vertices, sizeof(vertices));
    *(uint64_t *)(cpu + args) = m.upload.gpuAddress + v;
    id<MTLRenderCommandEncoder> enc = [m.commands renderCommandEncoderWithDescriptor:pass];
    if (!enc) return false;
    [enc setRenderPipelineState:m.pipeline];
    [enc useResource:m.upload usage:MTLResourceUsageRead stages:MTLRenderStageVertex];
    [enc setVertexBuffer:m.upload offset:args atIndex:0];
    [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6];
    [enc endEncoding];
    id<MTLBlitCommandEncoder> blit = [m.commands blitCommandEncoder];
    // In the synthesized corner, outside the triangle of the three inputs.
    [blit copyFromTexture:color sourceSlice:0 sourceLevel:0
        sourceOrigin:MTLOriginMake(color.width * 7/10,color.height * 3/10,0) sourceSize:MTLSizeMake(1,1,1)
        toBuffer:m.upload destinationOffset:readback destinationBytesPerRow:256 destinationBytesPerImage:256];
    [blit endEncoding];
    return true;
}

gpu_result idle(s_gpu_backend *gpu)
{
    for (unsigned i = 0; i < slots; ++i)
        if (wait_slot(gpu, i) != k_gpu_ok) return k_gpu_device_lost;
    return k_gpu_ok;
}

s_gpu_buffer *make_buffer(s_gpu_backend *gpu, uint32_t size, uint32_t, uint32_t)
{
    id<MTLBuffer> resource = [state(gpu)->device newBufferWithLength:size options:MTLResourceStorageModeShared];
    if (!resource) return nullptr;
    return reinterpret_cast<s_gpu_buffer *>(new (std::nothrow) Buffer{resource});
}
Buffer *buffer(s_gpu_buffer *b) { return reinterpret_cast<Buffer *>(b); }
id<MTLBuffer> resource(const s_gpu_buffer *b) { return reinterpret_cast<const Buffer *>(b)->resource; }

gpu_result transfer(s_gpu_buffer *b, uint32_t offset, uint32_t len, void *data, bool upload)
{
    id<MTLBuffer> r = resource(b);
    if (!r || offset > r.length || len > r.length-offset) return k_gpu_error;
    void *mapped = (char *)r.contents + offset;
    if (upload) memcpy(mapped,data,len);
    else memcpy(data,mapped,len);
    return k_gpu_ok;
}

gpu_shader load_xenos(s_gpu_backend *gpu, s_shader_pack *pack, uint32_t index)
{
    if (shader_pack_version(pack) != SHADER_PACK_VERSION_XENOS || index >= shader_pack_module_count(pack))
        return GPU_NULL_HANDLE;
    Metal &m = *state(gpu);
    uint64_t key = shader_pack_module_hash(pack, index);
    @synchronized (m.functions) {
        id<MTLFunction> shader = m.functions[@(key)];
        if (!shader) {
            NSString *name = [NSString stringWithFormat:@"h3_module_%016llx", (unsigned long long)key];
            shader = [m.library newFunctionWithName:name];
            if (!shader) return GPU_NULL_HANDLE;
            m.functions[@(key)] = shader;
        }
        return (gpu_shader)(__bridge void *)shader;
    }
}

const s_gpu_backend_ops &operations()
{
    static const s_gpu_backend_ops ops = [] {
        s_gpu_backend_ops o = {};
        o.destroy = [](s_gpu_backend *gpu) { idle(gpu); delete state(gpu); };
        o.wait_idle = idle;
        o.frame_index = [](const s_gpu_backend *g) { return reinterpret_cast<const Metal *>(g)->frame; };
        o.frame_begin = begin; o.frame_end = end; o.frame_wait = wait_slot;
        o.surface_create = surface;
        o.surface_destroy = [](s_gpu_backend *g) { state(g)->layer = nil; };
        o.swapchain_create = [](s_gpu_backend *g, uint32_t, uint32_t, uint32_t vsync) -> gpu_result {
            if (!state(g)->layer) return k_gpu_surface_lost;
            state(g)->layer.displaySyncEnabled = vsync != 0;
            return k_gpu_ok;
        };
        o.swapchain_destroy = [](s_gpu_backend *g) { state(g)->drawable = nil; };
        o.swapchain_acquire = acquire; o.swapchain_present = present;
        o.pack_xenos_module = load_xenos;
        o.buffer_create = make_buffer;
        o.buffer_destroy = [](s_gpu_backend *, s_gpu_buffer *b) { delete buffer(b); };
        o.buffer_retire = o.buffer_destroy; // normal command buffers retain referenced Metal resources
        o.buffer_mapped = [](const s_gpu_backend *, const s_gpu_buffer *b) { return resource(b).contents; };
        o.buffer_invalidate = [](s_gpu_backend *, s_gpu_buffer *) {}; // CPU/GPU shared storage is coherent
        o.buffer_download = [](s_gpu_backend *, s_gpu_buffer *b, uint32_t off, void *dst, uint32_t n) {
            return transfer(b,off,n,dst,false);
        };
        o.buffer_upload = [](s_gpu_backend *, s_gpu_buffer *b, uint32_t off, const void *src, uint32_t n) {
            return transfer(b,off,n,const_cast<void *>(src),true);
        };
        o.buffer_device_address = [](const s_gpu_backend *, const s_gpu_buffer *b, uint32_t *lo,uint32_t *hi) {
            uint64_t address = resource(b).gpuAddress;
            *lo = uint32_t(address); *hi = uint32_t(address >> 32);
        };
        return o;
    }();
    return ops;
}
}

extern "C" gpu_result metal_gpu_backend_create(const s_gpu_backend_create_info *info, s_gpu_backend **out)
{
    *out = nullptr;
    if (!info->presentation_only) {
        port_write_error("Metal: game draws require Xenos pipeline and binding translation. Use --metal-smoke for presentation.\n");
        return k_gpu_unsupported;
    }
    std::unique_ptr<Metal> m(new (std::nothrow) Metal{});
    if (!m) return k_gpu_out_of_memory;
    m->device = MTLCreateSystemDefaultDevice();
    if (![m->device supportsFamily:MTLGPUFamilyMetal3] || !m->device.hasUnifiedMemory ||
        m->device.argumentBuffersSupport < MTLArgumentBuffersTier2) return k_gpu_unsupported;
    m->queue = [m->device newCommandQueue];
    m->upload = [m->device newBufferWithLength:slice * slots options:MTLResourceStorageModeShared];
    if (!m->queue || !m->upload) return k_gpu_out_of_memory;
    m->functions = [NSMutableDictionary dictionary];
    m->api.ops = &operations();
    m->api.caps.kind = k_gpu_backend_metal;
    m->api.caps.name = "metal";
    m->api.caps.api_name = "Metal";
    m->api.caps.api_major = 3;
    m->api.caps.frames_in_flight = slots;
    snprintf(m->api.caps.device_name,sizeof(m->api.caps.device_name),"%s",m->device.name.UTF8String);
    m->api.frame_index_ptr = &m->frame;
    *out = &m.release()->api;
    return k_gpu_ok;
}

extern "C" int port_metal_smoke(const char *library, const char *pack_path)
{
    s_gpu_backend_create_info info = {};
    info.presentation_only = 1;
    s_gpu_backend *gpu;
    if (gpu_backend_create(k_gpu_backend_metal, &info, &gpu) != k_gpu_ok) return 1;
    std::unique_ptr<s_gpu_backend, decltype(&gpu_backend_destroy)> owner(gpu, gpu_backend_destroy);
    Metal &m = *state(gpu);
    if (!make_pipeline(m, [NSString stringWithUTF8String:library])) return 1;
    if (pack_path) {
        s_shader_pack *pack = shader_pack_open(pack_path);
        bool loaded = pack && gpu_pack_xenos_module(gpu, pack, 0);
        shader_pack_close(pack);
        if (!loaded) {
            port_write_error("Metal: the library did not supply module zero of the selected Xenos pack.\n");
            return 1;
        }
    }
    if (!port_window_open("Halo 3 Metal", 640, 360) ||
        gpu_surface_create(&m.api, port_window_system(), nullptr, port_window_native_window()) != k_gpu_ok) return 1;
    size_t samples[slots] = {};
    for (unsigned i = 0; i < 120; ++i) { @autoreleasepool {
        unsigned slot = m.frame, image;
        if (!port_window_pump() || gpu_frame_begin(&m.api) != k_gpu_ok) return 1;
        if (i >= slots && ((const uint8_t *)m.upload.contents)[samples[slot]+1] != 255) return 1;
        if (gpu_swapchain_acquire(&m.api,&image) != k_gpu_ok || !draw(m,samples[slot]) ||
            gpu_swapchain_present(&m.api) != k_gpu_ok || gpu_frame_end(&m.api,0) != k_gpu_ok) return 1;
    }}
    for (unsigned i = 0; i < slots; ++i)
        if (wait_slot(&m.api,i) != k_gpu_ok || ((const uint8_t *)m.upload.contents)[samples[i]+1] != 255) return 1;
    port_write_error("Metal: 120 presented frames passed rectangle expansion and color readback.\n");
    return 0;
}
