#include "register_types.hpp"

#include "godot_bindings/droj_native_world_server.hpp"
#include "godot_bindings/droj_native_ai_director.hpp"
#include "godot_bindings/droj_native_combat_server.hpp"
#include "godot_bindings/droj_native_av_server.hpp"
#include "godot_bindings/droj_native_combat_anim_server.hpp"

#include <gdextension_interface.h>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

namespace droj::native {

void initialize_droj_native_module(godot::ModuleInitializationLevel p_level) {
    if (p_level != godot::MODULE_INITIALIZATION_LEVEL_SCENE) {
        return;
    }

    GDREGISTER_CLASS(DrojNativeWorldServer);
    GDREGISTER_CLASS(DrojNativeAiDirector);
    GDREGISTER_CLASS(DrojNativeCombatServer);
    GDREGISTER_CLASS(DrojNativeAvServer);
    GDREGISTER_CLASS(DrojNativeCombatAnimServer);
}

void uninitialize_droj_native_module(godot::ModuleInitializationLevel p_level) {
    if (p_level != godot::MODULE_INITIALIZATION_LEVEL_SCENE) {
        return;
    }
}

} // namespace droj::native

extern "C" {

GDExtensionBool GDE_EXPORT droj_native_library_init(
    GDExtensionInterfaceGetProcAddress p_get_proc_address,
    const GDExtensionClassLibraryPtr p_library,
    GDExtensionInitialization* r_initialization) {
    godot::GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);

    init_obj.register_initializer(droj::native::initialize_droj_native_module);
    init_obj.register_terminator(droj::native::uninitialize_droj_native_module);
    init_obj.set_minimum_library_initialization_level(godot::MODULE_INITIALIZATION_LEVEL_SCENE);

    return init_obj.init();
}

}
