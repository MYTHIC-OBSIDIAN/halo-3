// Mach-O coalesces weak definitions by name. Clang's Microsoft C++ ABI also
// attaches COFF COMDAT groups to strings, vtables and inline functions.
#include "llvm/IR/Module.h"
#include "llvm/Passes/PassBuilder.h"
#include "llvm/Plugins/PassPlugin.h"

using namespace llvm;

namespace {
class MachOGamePass : public PassInfoMixin<MachOGamePass> {
public:
  PreservedAnalyses run(Module &module, ModuleAnalysisManager &) {
    for (GlobalObject &global : module.global_objects()) {
      global.setComdat(nullptr);
      if (global.getSection() == "BINK")
        global.setSection(""); // retail code_seg pragma
    }
    return PreservedAnalyses::none();
  }
  static bool isRequired() { return true; }
};
}

extern "C" LLVM_ATTRIBUTE_WEAK PassPluginLibraryInfo llvmGetPassPluginInfo() {
  return {LLVM_PLUGIN_API_VERSION, "halo3-macho", LLVM_VERSION_STRING,
          [](PassBuilder &builder) {
            builder.registerOptimizerLastEPCallback(
                [](ModulePassManager &manager, OptimizationLevel, ThinOrFullLTOPhase) {
                  manager.addPass(MachOGamePass());
                });
          }};
}
