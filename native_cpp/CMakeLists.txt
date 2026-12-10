cmake_minimum_required(VERSION 3.22)
project(droj_native LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

option(DROJ_BUILD_GDEXTENSION "Build Godot 4 GDExtension shared library (requires godot-cpp)" OFF)
option(DROJ_BUILD_CORE_TESTS "Build standalone C++20 core unit tests" ON)

add_library(droj_core STATIC
    src/core/ecs_registry.cpp
    src/core/job_system.cpp
    src/core/memory_arenas.cpp
    src/core/goap_utility_ai.cpp
    src/core/flow_field_nav.cpp
    src/core/spatial_bvh.cpp
    src/core/thermal_simulation.cpp
    src/core/combat_frame_engine.cpp
    src/core/terrain_erosion.cpp
    src/core/telemetry_replay.cpp
    src/core/audio_dsp_engine.cpp
    src/core/loot_and_economy_graph.cpp
    src/core/quest_fsm_and_dialogue.cpp
    src/core/verlet_rope_and_cloth_sim.cpp
    src/core/squad_tactical_blackboard.cpp
    src/core/lighting_atmosphere.cpp
    src/core/audio_foley_synth.cpp
    src/core/vfx_particle_field.cpp
    src/core/lod_and_culling_grid.cpp
    src/core/acoustic_ray_occlusion.cpp
    src/core/procedural_music_sequencer.cpp
    src/core/camera_shake_and_dof.cpp
    src/core/volumetric_cloud_and_snow_sim.cpp
    src/core/ribbon_and_trail_mesh_sim.cpp
    src/core/binaural_hrtf_panner.cpp
    src/core/lightning_and_thunder_sim.cpp
    src/core/swept_melee_collision.cpp
    src/core/posture_and_deflect_fsm.cpp
    src/core/combo_dag_and_buffer.cpp
    src/core/procedural_combat_ik.cpp
    src/core/lockon_and_telegraph_ai.cpp
    src/core/projectile_ballistics_and_parry.cpp
    src/core/boss_phase_and_finisher_fsm.cpp
    src/core/aaa_character_rig_solver.cpp
    src/core/quest_dag_validator.cpp
)

target_include_directories(droj_core PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}/include
)

if(MSVC)
    target_compile_options(droj_core PRIVATE /W4 /WX /permissive-)
else()
    target_compile_options(droj_core PRIVATE -Wall -Wextra -Wpedantic -Werror)
endif()

find_package(Threads REQUIRED)
target_link_libraries(droj_core PUBLIC Threads::Threads)

if(DROJ_BUILD_CORE_TESTS)
    enable_testing()
    add_executable(droj_core_tests
        tests/test_native_core.cpp
        tests/test_native_extended.cpp
        tests/test_native_av_systems.cpp
        tests/test_native_combat_anim.cpp
    )
    target_link_libraries(droj_core_tests PRIVATE droj_core Threads::Threads)
    if(MSVC)
        target_compile_options(droj_core_tests PRIVATE /W4 /WX)
    else()
        target_compile_options(droj_core_tests PRIVATE -Wall -Wextra -Werror)
    endif()
    add_test(NAME droj_core_tests COMMAND droj_core_tests)
endif()

if(DROJ_BUILD_GDEXTENSION)
    set(GODOT_CPP_DIR "${CMAKE_CURRENT_SOURCE_DIR}/godot-cpp" CACHE PATH "Path to godot-cpp")
    add_subdirectory(${GODOT_CPP_DIR} godot-cpp EXCLUDE_FROM_ALL)

    add_library(droj_native SHARED
        src/register_types.cpp
        src/godot_bindings/droj_native_world_server.cpp
        src/godot_bindings/droj_native_ai_director.cpp
        src/godot_bindings/droj_native_combat_server.cpp
        src/godot_bindings/droj_native_av_server.cpp
        src/godot_bindings/droj_native_combat_anim_server.cpp
    )

    target_include_directories(droj_native PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}/include
        ${CMAKE_CURRENT_SOURCE_DIR}/src
    )

    target_link_libraries(droj_native PRIVATE droj_core godot::cpp)
    set_target_properties(droj_native PROPERTIES
        CXX_VISIBILITY_PRESET hidden
        VISIBILITY_INLINES_HIDDEN ON
    )
endif()
