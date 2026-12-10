#pragma once

#include <cstdint>
#include <vector>

namespace droj::core::survival {

struct HeatSource {
    std::uint32_t id{0};
    float world_x{0.0f};
    float world_z{0.0f};
    float radius{7.0f};
    float target_temp_c{38.0f};
    float intensity{1.0f};
    bool active{true};
};

struct ThermalSample {
    float temperature_c{-12.0f};
    float wind_chill_c{-16.0f};
    float snow_depth_m{0.35f};
    float hypothermia_rate{0.0f};
};

/// Термодинамическая 2D-сетка переноса тепла, адвекции метели и излучения костров для механики выживания «Дрожь».
class ThermalSimulationGrid {
public:
    ThermalSimulationGrid(int width, int height, float cell_size, float origin_x, float origin_z);

    void set_ambient_conditions(float base_temp_c, float wind_x, float wind_z, float blizzard_intensity);
    void upsert_heat_source(const HeatSource& source);
    void remove_heat_source(std::uint32_t id);

    void step(float dt_sec, int substeps = 1);
    [[nodiscard]] ThermalSample sample_at(float world_x, float world_z) const noexcept;
    [[nodiscard]] float average_temperature_c() const noexcept;

    [[nodiscard]] int width() const noexcept { return _width; }
    [[nodiscard]] int height() const noexcept { return _height; }

private:
    [[nodiscard]] int idx(int gx, int gz) const noexcept { return gz * _width + gx; }
    [[nodiscard]] bool in_bounds(int gx, int gz) const noexcept {
        return gx >= 0 && gx < _width && gz >= 0 && gz < _height;
    }

    int _width{1};
    int _height{1};
    float _cell_size{2.0f};
    float _origin_x{0.0f};
    float _origin_z{0.0f};

    float _ambient_temp_c{-14.0f};
    float _wind_x{1.5f};
    float _wind_z{0.5f};
    float _blizzard_intensity{0.35f};

    std::vector<float> _temp_field;
    std::vector<float> _temp_scratch;
    std::vector<float> _snow_field;
    std::vector<HeatSource> _sources;
};

} // namespace droj::core::survival
