#pragma once

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/vector3.hpp>

#include "droj/core/job_system.hpp"
#include "droj/core/spatial_bvh.hpp"
#include "droj/core/terrain_erosion.hpp"
#include "droj/core/thermal_simulation.hpp"

#include <memory>

namespace droj::native {

/// GDExtension-сервер мира: объединяет многопоточный JobSystem, термодинамическую сетку метели,
/// генератор эродированного рельефа и пространственный индекс BVH/HashGrid.
class DrojNativeWorldServer : public godot::Node {
    GDCLASS(DrojNativeWorldServer, godot::Node)

public:
    DrojNativeWorldServer();
    ~DrojNativeWorldServer() override = default;

    void initialize_world(int grid_w, int grid_h, float cell_size, int64_t world_seed);
    void set_weather(float ambient_temp_c, godot::Vector2 wind_dir, float blizzard_intensity);
    void upsert_campfire(int32_t source_id, godot::Vector3 world_pos, float radius, float target_temp_c);
    void remove_campfire(int32_t source_id);
    void step_thermal(float dt_sec, int substeps);

    [[nodiscard]] godot::Dictionary query_thermal_at(godot::Vector3 world_pos) const;
    [[nodiscard]] godot::PackedFloat32Array generate_eroded_heightmap(int width, int height, int64_t seed, int droplets);
    [[nodiscard]] godot::PackedVector2Array sample_poisson_points(float area_w, float area_h, float min_radius, int64_t seed);

    void rebuild_spatial_grid(float cell_size);
    void register_spatial_entity(int32_t entity_id, godot::Vector3 pos);
    [[nodiscard]] godot::PackedInt32Array query_spatial_radius(godot::Vector3 center, float radius) const;

protected:
    static void _bind_methods();

private:
    std::unique_ptr<droj::core::jobs::JobSystem> _job_system;
    std::unique_ptr<droj::core::survival::ThermalSimulationGrid> _thermal_grid;
    std::unique_ptr<droj::core::spatial::SpatialHashGrid> _spatial_grid;
    std::unique_ptr<droj::core::spatial::DynamicBvh> _bvh;
};

} // namespace droj::native
