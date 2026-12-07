// Vulkan types come from vulkan_mini.h in the renderer and the NDK in the launcher.
#pragma once
#include "../../shaders/xenos_spirv_abi.h"

struct s_device_features {
    VkPhysicalDeviceFeatures2 features;
    VkPhysicalDeviceVulkan11Features vulkan11;
    VkPhysicalDeviceVulkan12Features vulkan12;
    VkPhysicalDeviceVulkan13Features vulkan13;
};
inline void chain_features(s_device_features *f)
{
    *f = {};
    f->features.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_FEATURES_2;
    f->features.pNext = &f->vulkan11;
    f->vulkan11.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_1_FEATURES;
    f->vulkan11.pNext = &f->vulkan12;
    f->vulkan12.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_2_FEATURES;
    f->vulkan12.pNext = &f->vulkan13;
    f->vulkan13.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_3_FEATURES;
}

namespace vulkan_profile
{
inline bool graphics_compute(const VkQueueFamilyProperties &q)
{
    const uint32_t flags = VK_QUEUE_GRAPHICS_BIT | VK_QUEUE_COMPUTE_BIT;
    return q.queueCount && (q.queueFlags & flags) == flags;
}

inline VkFormat depth_format(VkPhysicalDevice gpu, PFN_vkGetPhysicalDeviceFormatProperties query)
{
    const VkFormat candidates[] = {VK_FORMAT_D32_SFLOAT_S8_UINT, VK_FORMAT_D24_UNORM_S8_UINT};
    const uint32_t required = VK_FORMAT_FEATURE_SAMPLED_IMAGE_BIT | VK_FORMAT_FEATURE_DEPTH_STENCIL_ATTACHMENT_BIT;
    for (auto format : candidates) {
        VkFormatProperties p;
        query(gpu, format, &p);
        if ((p.optimalTilingFeatures & required) == required) return format;
    }
    return VK_FORMAT_UNDEFINED;
}

inline const char *format_requirement(VkPhysicalDevice gpu, PFN_vkGetPhysicalDeviceFormatProperties query)
{
    if (!depth_format(gpu, query)) return "a sampled D32/S8 or D24/S8 depth attachment";
    constexpr uint32_t color = VK_FORMAT_FEATURE_SAMPLED_IMAGE_BIT | VK_FORMAT_FEATURE_SAMPLED_IMAGE_FILTER_LINEAR_BIT |
                               VK_FORMAT_FEATURE_COLOR_ATTACHMENT_BIT | VK_FORMAT_FEATURE_COLOR_ATTACHMENT_BLEND_BIT;
    struct RequiredFormat {
        VkFormat format;
        uint32_t features;
        const char *description;
    };
    const RequiredFormat formats[] = {
        {VK_FORMAT_B8G8R8A8_UNORM, color, "a filterable and blendable BGRA8 back buffer"},
        {VK_FORMAT_R8G8B8A8_UNORM, color | VK_FORMAT_FEATURE_STORAGE_IMAGE_BIT,
         "a filterable RGBA8 color and storage image"},
        {VK_FORMAT_R16G16B16A16_SFLOAT, color | VK_FORMAT_FEATURE_STORAGE_IMAGE_BIT,
         "a filterable RGBA16F color and storage image"},
    };
    for (const auto &format : formats) {
        VkFormatProperties p = {};
        query(gpu, format.format, &p);
        if ((p.optimalTilingFeatures & format.features) != format.features) return format.description;
    }
    return nullptr;
}

inline const char *abi5_requirement(const VkPhysicalDeviceLimits &l)
{
    constexpr unsigned samplers = 6 * XE_SAMPLER_VARIANT_STRIDE, images = XE_BINDING_SAMPLER;
    constexpr unsigned blocks = XE_BINDING_VERTEX_FETCH + 1;
    if (l.maxPerStageDescriptorSamplers < samplers || l.maxDescriptorSetSamplers < samplers)
        return "192 sampler descriptors for Original shaders";
    if (l.maxPerStageDescriptorSampledImages < images || l.maxDescriptorSetSampledImages < images)
        return "128 sampled-image descriptors for Original shaders";
    if (l.maxPerStageDescriptorUniformBuffers < blocks || l.maxDescriptorSetUniformBuffersDynamic < blocks)
        return "6 dynamic uniform buffers for Original shaders";
    return nullptr;
}

inline const char *abi6_requirement(const s_device_features &f, const VkPhysicalDeviceLimits &l,
                                    const VkPhysicalDeviceDescriptorIndexingProperties &d)
{
    const auto &v = f.vulkan12;
    if (!f.features.features.shaderSampledImageArrayDynamicIndexing) return "shaderSampledImageArrayDynamicIndexing";
    if (!v.runtimeDescriptorArray) return "runtimeDescriptorArray";
    if (!v.descriptorBindingSampledImageUpdateAfterBind) return "descriptorBindingSampledImageUpdateAfterBind";
    if (!v.descriptorBindingPartiallyBound) return "descriptorBindingPartiallyBound";
    if (!v.descriptorBindingUpdateUnusedWhilePending) return "descriptorBindingUpdateUnusedWhilePending";
    if (d.maxDescriptorSetUpdateAfterBindSampledImages < XE_V6_IMAGES ||
        d.maxPerStageDescriptorUpdateAfterBindSampledImages < XE_V6_IMAGES)
        return "6144 update-after-bind sampled images";
    if (d.maxDescriptorSetUpdateAfterBindSamplers < XE_V6_SAMPLERS ||
        d.maxPerStageDescriptorUpdateAfterBindSamplers < XE_V6_SAMPLERS)
        return "2048 update-after-bind samplers";
    if (d.maxPerStageUpdateAfterBindResources < XE_V6_IMAGES + 8) return "6152 update-after-bind stage resources";
    if (d.maxUpdateAfterBindDescriptorsInAllPools < XE_V6_IMAGES + XE_V6_SAMPLERS)
        return "8192 update-after-bind pool descriptors";
    if (l.maxDescriptorSetUniformBuffersDynamic < 4 || l.maxPerStageDescriptorUniformBuffers < 4)
        return "4 dynamic uniform buffers";
    if (l.maxPushConstantsSize < sizeof(xe_push_v6)) return "32 bytes of push constants";
    return nullptr;
}

// 0 checks the generic backend, 2 the reflected Performance pack, and 5/6 the Original ABI.
constexpr unsigned performance = 2;
inline const char *requirement(const s_device_features &f, const VkPhysicalDeviceLimits &l,
                               const VkPhysicalDeviceDescriptorIndexingProperties &d, uint32_t abi)
{
    if (!f.vulkan13.dynamicRendering) return "Vulkan 1.3 dynamic rendering (dynamicRendering)";
    if (!f.vulkan12.scalarBlockLayout) return "scalar block layout (scalarBlockLayout)";
    if (l.maxBoundDescriptorSets < 2) return "two descriptor sets";
    if (!abi) return nullptr;
    if (abi == performance) {
        if (!f.vulkan13.shaderDemoteToHelperInvocation) return "shaderDemoteToHelperInvocation";
        // The highest occupied varying is a float3 at location 22.
        if (l.maxVertexOutputComponents < 91 || l.maxFragmentInputComponents < 91)
            return "91 vertex output and fragment input components for Performance shaders";
        if (l.maxPerStageDescriptorSampledImages < 17) return "17 sampled images per Performance shader stage";
        return nullptr;
    }
    if (!f.features.features.shaderClipDistance) return "hardware clip distances (shaderClipDistance)";
    if (!f.vulkan12.bufferDeviceAddress) return "buffer device addresses (bufferDeviceAddress)";
    return abi == XE_ABI_VERSION_BINDLESS ? abi6_requirement(f, l, d) : abi5_requirement(l);
}

inline bool source_table_limits(const VkPhysicalDeviceLimits &l, const VkPhysicalDeviceDescriptorIndexingProperties &d,
                                unsigned n, unsigned push_bytes, unsigned pool_descriptors)
{
    return l.maxPushConstantsSize >= push_bytes && l.maxBoundDescriptorSets >= 2 &&
           l.maxPerStageDescriptorSampledImages >= n && l.maxPerStageDescriptorSamplers >= n &&
           d.maxPerStageDescriptorUpdateAfterBindUniformBuffers >= n &&
           d.maxPerStageDescriptorUpdateAfterBindSamplers >= n &&
           d.maxPerStageDescriptorUpdateAfterBindSampledImages >= n &&
           d.maxPerStageUpdateAfterBindResources >= 2 * n + 4 &&
           d.maxDescriptorSetUpdateAfterBindUniformBuffers >= 2 * n &&
           d.maxDescriptorSetUpdateAfterBindSamplers >= 2 * n &&
           d.maxDescriptorSetUpdateAfterBindSampledImages >= 2 * n &&
           d.maxUpdateAfterBindDescriptorsInAllPools >= pool_descriptors;
}
} // namespace vulkan_profile
