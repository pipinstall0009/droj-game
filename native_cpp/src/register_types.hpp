#pragma once

#include <godot_cpp/core/class_db.hpp>

namespace droj::native {

void initialize_droj_native_module(godot::ModuleInitializationLevel p_level);
void uninitialize_droj_native_module(godot::ModuleInitializationLevel p_level);

} // namespace droj::native
