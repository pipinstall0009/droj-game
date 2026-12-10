#include "godot_bindings/droj_native_world_server.hpp"

#include <godot_cpp/core/class_db.hpp>
#include <algorithm>

namespace droj::native {

DrojNativeWorldServer::DrojNativeWorldServer()
    : _job_system(std::make_unique<droj::core::jobs::JobSystem>(0)),
      _thermal_grid(std::make_unique<droj::core::survival::ThermalSimulationGrid>(64, 64, 4.0f, -128.0f, -128.0f)),
      _spatial_grid(std::make_unique<droj::core::spatial::SpatialHashGrid>(4.0f)),
      _bvh(std::make_unique<droj::core::spatial::DynamicBvh>()) {}

void DrojNativeWorldServer::initialize_world(int grid_w, int grid_h, float cell_size, int64_t world_seed) {
    const float half_w = static_cast<float>(grid_w) * cell_size * 0.5f;
    const float half_h = static_cast<float>(grid_h) * cell_size * 0.5f;
    _thermal_grid = std::make_unique<droj::core::survival::ThermalSimulationGrid>(
        grid_w, grid_h, cell_size, -half_w, -half_h);
    (void)world_seed;
}

void DrojNativeWorldServer::set_weather(float ambient_temp_c, godot::Vector2 wind_dir, float blizzard_intensity) {
    if (_thermal_grid) {
        _thermal_grid->set_ambient_conditions(ambient_temp_c, wind_dir.x, wind_dir.y, blizzard_intensity);
    }
}

void DrojNativeWorldServer::upsert_campfire(int32_t source_id, godot::Vector3 world_pos, float radius, float target_temp_c) {
    if (!_thermal_grid) return;
    droj::core::survival::HeatSource src;
    src.id = static_cast<std::uint32_t>(source_id);
    src.world_x = world_pos.x;
    src.world_z = world_pos.z;
    src.radius = radius;
    src.target_temp_c = target_temp_c;
    src.intensity = 1.0f;
    src.active = true;
    _thermal_grid->upsert_heat_source(src);
}

void DrojNativeWorldServer::remove_campfire(int32_t source_id) {
    if (_thermal_grid) {
        _thermal_grid->remove_heat_source(static_cast<std::uint32_t>(source_id));
    }
}

void DrojNativeWorldServer::step_thermal(float dt_sec, int substeps) {
    if (_thermal_grid) {
        _thermal_grid->step(dt_sec, substeps);
    }
}

godot::Dictionary DrojNativeWorldServer::query_thermal_at(godot::Vector3 world_pos) const {
    godot::Dictionary out;
    if (!_thermal_grid) return out;
    const auto sample = _thermal_grid->sample_at(world_pos.x, world_pos.z);
    out["temperature_c"] = sample.temperature_c;
    out["wind_chill_c"] = sample.wind_chill_c;
    out["snow_depth_m"] = sample.snow_depth_m;
    out["hypothermia_rate"] = sample.hypothermia_rate;
    return out;
}

godot::PackedFloat32Array DrojNativeWorldServer::generate_eroded_heightmap(int width, int height, int64_t seed, int droplets) {
    droj::core::world::TerrainErosionGenerator gen(width, height, static_cast<std::uint64_t>(seed));
    gen.generate_fbm_heightmap(0.045f, 4, 8.5f);
    droj::core::world::ErosionParams params;
    params.droplet_count = static_cast<std::uint32_t>(std::max(0, droplets));
    gen.apply_hydraulic_erosion(params);

    const auto& data = gen.heightmap();
    godot::PackedFloat32Array arr;
    arr.resize(static_cast<int64_t>(data.size()));
    for (std::size_t i = 0; i < data.size(); ++i) {
        arr.set(static_cast<int64_t>(i), data[i]);
    }
    return arr;
}

godot::PackedVector2Array DrojNativeWorldServer::sample_poisson_points(float area_w, float area_h, float min_radius, int64_t seed) {
    const auto pts = droj::core::world::TerrainErosionGenerator::generate_poisson_disk(
        area_w, area_h, min_radius, static_cast<std::uint64_t>(seed), 24);
    godot::PackedVector2Array out;
    out.resize(static_cast<int64_t>(pts.size()));
    for (std::size_t i = 0; i < pts.size(); ++i) {
        out.set(static_cast<int64_t>(i), godot::Vector2(pts[i].x, pts[i].z));
    }
    return out;
}

void DrojNativeWorldServer::rebuild_spatial_grid(float cell_size) {
    _spatial_grid = std::make_unique<droj::core::spatial::SpatialHashGrid>(cell_size);
}

void DrojNativeWorldServer::register_spatial_entity(int32_t entity_id, godot::Vector3 pos) {
    if (_spatial_grid) {
        _spatial_grid->insert(static_cast<std::uint32_t>(entity_id), {pos.x, pos.y, pos.z});
    }
}

godot::PackedInt32Array DrojNativeWorldServer::query_spatial_radius(godot::Vector3 center, float radius) const {
    godot::PackedInt32Array out;
    if (!_spatial_grid) return out;
    std::vector<std::uint32_t> hits;
    _spatial_grid->query_radius({center.x, center.y, center.z}, radius, hits);
    out.resize(static_cast<int64_t>(hits.size()));
    for (std::size_t i = 0; i < hits.size(); ++i) {
        out.set(static_cast<int64_t>(i), static_cast<int32_t>(hits[i]));
    }
    return out;
}

void DrojNativeWorldServer::_bind_methods() {
    using namespace godot;
    ClassDB::bind_method(D_METHOD("initialize_world", "grid_w", "grid_h", "cell_size", "world_seed"), &DrojNativeWorldServer::initialize_world);
    ClassDB::bind_method(D_METHOD("set_weather", "ambient_temp_c", "wind_dir", "blizzard_intensity"), &DrojNativeWorldServer::set_weather);
    ClassDB::bind_method(D_METHOD("upsert_campfire", "source_id", "world_pos", "radius", "target_temp_c"), &DrojNativeWorldServer::upsert_campfire);
    ClassDB::bind_method(D_METHOD("remove_campfire", "source_id"), &DrojNativeWorldServer::remove_campfire);
    ClassDB::bind_method(D_METHOD("step_thermal", "dt_sec", "substeps"), &DrojNativeWorldServer::step_thermal);
    ClassDB::bind_method(D_METHOD("query_thermal_at", "world_pos"), &DrojNativeWorldServer::query_thermal_at);
    ClassDB::bind_method(D_METHOD("generate_eroded_heightmap", "width", "height", "seed", "droplets"), &DrojNativeWorldServer::generate_eroded_heightmap);
    ClassDB::bind_method(D_METHOD("sample_poisson_points", "area_w", "area_h", "min_radius", "seed"), &DrojNativeWorldServer::sample_poisson_points);
    ClassDB::bind_method(D_METHOD("rebuild_spatial_grid", "cell_size"), &DrojNativeWorldServer::rebuild_spatial_grid);
    ClassDB::bind_method(D_METHOD("register_spatial_entity", "entity_id", "pos"), &DrojNativeWorldServer::register_spatial_entity);
    ClassDB::bind_method(D_METHOD("query_spatial_radius", "center", "radius"), &DrojNativeWorldServer::query_spatial_radius);
}

} // namespace droj::native
