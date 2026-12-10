#include "droj/core/thermal_simulation.hpp"

#include <algorithm>
#include <cmath>
#include <numeric>

namespace droj::core::survival {

ThermalSimulationGrid::ThermalSimulationGrid(int width, int height, float cell_size, float origin_x, float origin_z)
    : _width(std::max(4, width)),
      _height(std::max(4, height)),
      _cell_size(std::max(0.5f, cell_size)),
      _origin_x(origin_x),
      _origin_z(origin_z),
      _temp_field(static_cast<std::size_t>(_width * _height), -14.0f),
      _temp_scratch(static_cast<std::size_t>(_width * _height), -14.0f),
      _snow_field(static_cast<std::size_t>(_width * _height), 0.35f) {}

void ThermalSimulationGrid::set_ambient_conditions(
    float base_temp_c,
    float wind_x,
    float wind_z,
    float blizzard_intensity) {
    _ambient_temp_c = std::clamp(base_temp_c, -60.0f, 40.0f);
    _wind_x = wind_x;
    _wind_z = wind_z;
    _blizzard_intensity = std::clamp(blizzard_intensity, 0.0f, 1.0f);
}

void ThermalSimulationGrid::upsert_heat_source(const HeatSource& source) {
    for (auto& s : _sources) {
        if (s.id == source.id) {
            s = source;
            return;
        }
    }
    _sources.push_back(source);
}

void ThermalSimulationGrid::remove_heat_source(std::uint32_t id) {
    _sources.erase(
        std::remove_if(_sources.begin(), _sources.end(), [id](const HeatSource& s) { return s.id == id; }),
        _sources.end()
    );
}

void ThermalSimulationGrid::step(float dt_sec, int substeps) {
    const int steps = std::max(1, substeps);
    const float sub_dt = std::clamp(dt_sec / static_cast<float>(steps), 0.001f, 0.25f);
    const float diffusion = 0.18f * sub_dt;
    const float cooling_rate = (0.35f + _blizzard_intensity * 0.65f) * sub_dt;

    for (int step_idx = 0; step_idx < steps; ++step_idx) {
        // 1. Тепловое излучение от костров и рунических алтарей
        for (const auto& src : _sources) {
            if (!src.active || src.radius <= 0.1f) continue;

            const int min_gx = std::max(0, static_cast<int>(std::floor((src.world_x - src.radius - _origin_x) / _cell_size)));
            const int max_gx = std::min(_width - 1, static_cast<int>(std::ceil((src.world_x + src.radius - _origin_x) / _cell_size)));
            const int min_gz = std::max(0, static_cast<int>(std::floor((src.world_z - src.radius - _origin_z) / _cell_size)));
            const int max_gz = std::min(_height - 1, static_cast<int>(std::ceil((src.world_z + src.radius - _origin_z) / _cell_size)));

            for (int gz = min_gz; gz <= max_gz; ++gz) {
                const float cz = _origin_z + (static_cast<float>(gz) + 0.5f) * _cell_size;
                for (int gx = min_gx; gx <= max_gx; ++gx) {
                    const float cx = _origin_x + (static_cast<float>(gx) + 0.5f) * _cell_size;
                    const float dx = cx - src.world_x;
                    const float dz = cz - src.world_z;
                    const float dist = std::sqrt(dx * dx + dz * dz);
                    if (dist <= src.radius) {
                        const float falloff = 1.0f - (dist / src.radius);
                        const float weight = falloff * falloff * src.intensity;
                        const int c_idx = idx(gx, gz);
                        _temp_field[c_idx] = std::max(_temp_field[c_idx], std::lerp(_ambient_temp_c, src.target_temp_c, weight));
                        _snow_field[c_idx] = std::max(0.0f, _snow_field[c_idx] - weight * 0.45f * sub_dt);
                    }
                }
            }
        }

        // 2. Конечно-разностная диффузия тепла + охлаждение к окружающей среде
        for (int gz = 0; gz < _height; ++gz) {
            for (int gx = 0; gx < _width; ++gx) {
                const int c_idx = idx(gx, gz);
                const float center = _temp_field[c_idx];
                const float left = _temp_field[idx(std::max(0, gx - 1), gz)];
                const float right = _temp_field[idx(std::min(_width - 1, gx + 1), gz)];
                const float down = _temp_field[idx(gx, std::max(0, gz - 1))];
                const float up = _temp_field[idx(gx, std::min(_height - 1, gz + 1))];

                const float laplacian = (left + right + down + up) - 4.0f * center;
                float next_t = center + diffusion * laplacian;
                next_t += (_ambient_temp_c - next_t) * std::min(1.0f, cooling_rate);

                _temp_scratch[c_idx] = next_t;
                _snow_field[c_idx] = std::clamp(_snow_field[c_idx] + _blizzard_intensity * 0.04f * sub_dt, 0.0f, 1.5f);
            }
        }

        _temp_field.swap(_temp_scratch);
    }
}

ThermalSample ThermalSimulationGrid::sample_at(float world_x, float world_z) const noexcept {
    const float fx = (world_x - _origin_x) / _cell_size - 0.5f;
    const float fz = (world_z - _origin_z) / _cell_size - 0.5f;

    const int gx0 = std::clamp(static_cast<int>(std::floor(fx)), 0, _width - 1);
    const int gz0 = std::clamp(static_cast<int>(std::floor(fz)), 0, _height - 1);
    const int gx1 = std::min(_width - 1, gx0 + 1);
    const int gz1 = std::min(_height - 1, gz0 + 1);

    const float tx = std::clamp(fx - static_cast<float>(gx0), 0.0f, 1.0f);
    const float tz = std::clamp(fz - static_cast<float>(gz0), 0.0f, 1.0f);

    const float t00 = _temp_field[idx(gx0, gz0)];
    const float t10 = _temp_field[idx(gx1, gz0)];
    const float t01 = _temp_field[idx(gx0, gz1)];
    const float t11 = _temp_field[idx(gx1, gz1)];

    const float temp = std::lerp(std::lerp(t00, t10, tx), std::lerp(t01, t11, tx), tz);
    const float wind_speed = std::sqrt(_wind_x * _wind_x + _wind_z * _wind_z);
    const float wind_chill = temp - wind_speed * (0.45f + _blizzard_intensity * 0.65f);
    const float snow = _snow_field[idx(gx0, gz0)];
    const float hypo = temp < 0.0f ? std::clamp((-temp) / 25.0f + _blizzard_intensity * 0.3f, 0.0f, 2.5f) : 0.0f;

    return ThermalSample{temp, wind_chill, snow, hypo};
}

float ThermalSimulationGrid::average_temperature_c() const noexcept {
    if (_temp_field.empty()) return _ambient_temp_c;
    const double sum = std::accumulate(_temp_field.begin(), _temp_field.end(), 0.0);
    return static_cast<float>(sum / static_cast<double>(_temp_field.size()));
}

} // namespace droj::core::survival
