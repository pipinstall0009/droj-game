#include "droj/core/terrain_erosion.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::world {

namespace {
struct XorShift64 {
    std::uint64_t state;
    explicit XorShift64(std::uint64_t s) noexcept : state(s ? s : 0x9e3779b97f4a7c15ULL) {}
    std::uint64_t next() noexcept {
        std::uint64_t x = state;
        x ^= x >> 12;
        x ^= x << 25;
        x ^= x >> 27;
        state = x;
        return x * 0x2545F4914F6CDD1DULL;
    }
    float next_unit() noexcept {
        return static_cast<float>(next() & 0xFFFFFFu) / static_cast<float>(0x1000000u);
    }
};
} // namespace

TerrainErosionGenerator::TerrainErosionGenerator(int width, int height, std::uint64_t world_seed)
    : _width(std::max(8, width)),
      _height(std::max(8, height)),
      _seed(world_seed),
      _heights(static_cast<std::size_t>(_width * _height), 0.0f) {}

std::uint32_t TerrainErosionGenerator::hash_2d(int ix, int iz) const noexcept {
    std::uint64_t h = static_cast<std::uint64_t>(ix) * 374761393ULL +
                      static_cast<std::uint64_t>(iz) * 668265263ULL +
                      _seed * 1442695040888963407ULL;
    h = (h ^ (h >> 13)) * 1274126177ULL;
    return static_cast<std::uint32_t>(h ^ (h >> 16));
}

float TerrainErosionGenerator::value_noise_2d(float x, float z) const noexcept {
    const int ix = static_cast<int>(std::floor(x));
    const int iz = static_cast<int>(std::floor(z));
    const float fx = x - static_cast<float>(ix);
    const float fz = z - static_cast<float>(iz);

    const float u = fx * fx * (3.0f - 2.0f * fx);
    const float v = fz * fz * (3.0f - 2.0f * fz);

    auto val_at = [this](int x0, int z0) -> float {
        return static_cast<float>(hash_2d(x0, z0) & 0xFFFFu) / 65535.0f;
    };

    const float a = val_at(ix, iz);
    const float b = val_at(ix + 1, iz);
    const float c = val_at(ix, iz + 1);
    const float d = val_at(ix + 1, iz + 1);

    return std::lerp(std::lerp(a, b, u), std::lerp(c, d, u), v);
}

void TerrainErosionGenerator::generate_fbm_heightmap(float scale, int octaves, float amplitude) {
    const int oct = std::clamp(octaves, 1, 8);
    for (int gz = 0; gz < _height; ++gz) {
        for (int gx = 0; gx < _width; ++gx) {
            float sum = 0.0f;
            float amp = 1.0f;
            float freq = scale;
            float norm = 0.0f;

            for (int o = 0; o < oct; ++o) {
                sum += value_noise_2d(static_cast<float>(gx) * freq, static_cast<float>(gz) * freq) * amp;
                norm += amp;
                amp *= 0.5f;
                freq *= 2.04f;
            }
            const float normalized = norm > 1e-5f ? (sum / norm) : 0.0f;
            _heights[static_cast<std::size_t>(gz * _width + gx)] = (normalized - 0.5f) * 2.0f * amplitude;
        }
    }
}

void TerrainErosionGenerator::compute_gradient(float gx, float gz, float& out_gx, float& out_gz, float& out_h) const noexcept {
    const int x0 = std::clamp(static_cast<int>(std::floor(gx)), 0, _width - 2);
    const int z0 = std::clamp(static_cast<int>(std::floor(gz)), 0, _height - 2);
    const float u = std::clamp(gx - static_cast<float>(x0), 0.0f, 1.0f);
    const float v = std::clamp(gz - static_cast<float>(z0), 0.0f, 1.0f);

    const float h00 = _heights[static_cast<std::size_t>(z0 * _width + x0)];
    const float h10 = _heights[static_cast<std::size_t>(z0 * _width + x0 + 1)];
    const float h01 = _heights[static_cast<std::size_t>((z0 + 1) * _width + x0)];
    const float h11 = _heights[static_cast<std::size_t>((z0 + 1) * _width + x0 + 1)];

    out_gx = (h10 - h00) * (1.0f - v) + (h11 - h01) * v;
    out_gz = (h01 - h00) * (1.0f - u) + (h11 - h10) * u;
    out_h = h00 * (1.0f - u) * (1.0f - v) + h10 * u * (1.0f - v) + h01 * (1.0f - u) * v + h11 * u * v;
}

void TerrainErosionGenerator::apply_hydraulic_erosion(const ErosionParams& params) {
    XorShift64 rng(_seed ^ 0xA5A5A5A5ULL);

    for (std::uint32_t d = 0; d < params.droplet_count; ++d) {
        float px = rng.next_unit() * static_cast<float>(_width - 2);
        float pz = rng.next_unit() * static_cast<float>(_height - 2);
        float dir_x = 0.0f;
        float dir_z = 0.0f;
        float speed = 1.0f;
        float water = 1.0f;
        float sediment = 0.0f;

        for (int step = 0; step < params.max_lifetime; ++step) {
            const int cell_x = std::clamp(static_cast<int>(px), 0, _width - 2);
            const int cell_z = std::clamp(static_cast<int>(pz), 0, _height - 2);
            const float cell_u = px - static_cast<float>(cell_x);
            const float cell_v = pz - static_cast<float>(cell_z);

            float grad_x = 0.0f;
            float grad_z = 0.0f;
            float h_old = 0.0f;
            compute_gradient(px, pz, grad_x, grad_z, h_old);

            dir_x = dir_x * params.inertia - grad_x * (1.0f - params.inertia);
            dir_z = dir_z * params.inertia - grad_z * (1.0f - params.inertia);
            const float len = std::sqrt(dir_x * dir_x + dir_z * dir_z);
            if (len < 1e-5f) break;
            dir_x /= len;
            dir_z /= len;

            px += dir_x;
            pz += dir_z;
            if (px < 0.0f || px >= static_cast<float>(_width - 2) || pz < 0.0f || pz >= static_cast<float>(_height - 2)) {
                break;
            }

            float unused_gx = 0.0f;
            float unused_gz = 0.0f;
            float h_new = 0.0f;
            compute_gradient(px, pz, unused_gx, unused_gz, h_new);

            const float delta_h = h_new - h_old;
            const float capacity = std::max(-delta_h * speed * water * params.sediment_capacity_factor, 0.01f);

            auto add_at = [this](int x, int z, float amount) {
                _heights[static_cast<std::size_t>(z * _width + x)] += amount;
            };

            if (sediment > capacity || delta_h > 0.0f) {
                const float deposit = (delta_h > 0.0f)
                    ? std::min(delta_h, sediment)
                    : (sediment - capacity) * params.deposit_speed;
                sediment -= deposit;
                add_at(cell_x, cell_z, deposit * (1.0f - cell_u) * (1.0f - cell_v));
                add_at(cell_x + 1, cell_z, deposit * cell_u * (1.0f - cell_v));
                add_at(cell_x, cell_z + 1, deposit * (1.0f - cell_u) * cell_v);
                add_at(cell_x + 1, cell_z + 1, deposit * cell_u * cell_v);
            } else {
                const float erode = std::min((capacity - sediment) * params.erode_speed, -delta_h);
                sediment += erode;
                add_at(cell_x, cell_z, -erode * (1.0f - cell_u) * (1.0f - cell_v));
                add_at(cell_x + 1, cell_z, -erode * cell_u * (1.0f - cell_v));
                add_at(cell_x, cell_z + 1, -erode * (1.0f - cell_u) * cell_v);
                add_at(cell_x + 1, cell_z + 1, -erode * cell_u * cell_v);
            }

            speed = std::sqrt(std::max(0.0f, speed * speed + (-delta_h) * params.gravity));
            water *= (1.0f - params.evaporate_speed);
        }
    }
}

float TerrainErosionGenerator::sample_height(float gx, float gz) const noexcept {
    float unused_gx = 0.0f;
    float unused_gz = 0.0f;
    float h = 0.0f;
    compute_gradient(gx, gz, unused_gx, unused_gz, h);
    return h;
}

std::vector<Point2f> TerrainErosionGenerator::generate_poisson_disk(
    float area_width,
    float area_height,
    float min_radius,
    std::uint64_t seed,
    int k_attempts) {
    std::vector<Point2f> points;
    if (area_width <= 0.0f || area_height <= 0.0f || min_radius <= 0.01f) return points;

    const float cell_size = min_radius / std::sqrt(2.0f);
    const int grid_w = std::max(1, static_cast<int>(std::ceil(area_width / cell_size)));
    const int grid_h = std::max(1, static_cast<int>(std::ceil(area_height / cell_size)));
    std::vector<int> grid(static_cast<std::size_t>(grid_w * grid_h), -1);
    std::vector<int> active;

    XorShift64 rng(seed);
    Point2f first{rng.next_unit() * area_width, rng.next_unit() * area_height};
    points.push_back(first);
    active.push_back(0);
    grid[static_cast<std::size_t>(static_cast<int>(first.z / cell_size) * grid_w + static_cast<int>(first.x / cell_size))] = 0;

    const float r_sq = min_radius * min_radius;
    constexpr float TWO_PI = 6.28318530718f;

    while (!active.empty()) {
        const std::size_t pick = static_cast<std::size_t>(rng.next() % active.size());
        const Point2f origin = points[active[pick]];
        bool found = false;

        for (int attempt = 0; attempt < k_attempts; ++attempt) {
            const float angle = rng.next_unit() * TWO_PI;
            const float dist = min_radius * (1.0f + rng.next_unit());
            const Point2f cand{origin.x + std::cos(angle) * dist, origin.z + std::sin(angle) * dist};

            if (cand.x < 0.0f || cand.x >= area_width || cand.z < 0.0f || cand.z >= area_height) continue;

            const int gx = static_cast<int>(cand.x / cell_size);
            const int gz = static_cast<int>(cand.z / cell_size);
            bool ok = true;

            for (int nz = std::max(0, gz - 2); nz <= std::min(grid_h - 1, gz + 2) && ok; ++nz) {
                for (int nx = std::max(0, gx - 2); nx <= std::min(grid_w - 1, gx + 2); ++nx) {
                    const int p_idx = grid[static_cast<std::size_t>(nz * grid_w + nx)];
                    if (p_idx >= 0) {
                        const float dx = points[p_idx].x - cand.x;
                        const float dz = points[p_idx].z - cand.z;
                        if (dx * dx + dz * dz < r_sq) {
                            ok = false;
                            break;
                        }
                    }
                }
            }

            if (ok) {
                const int new_idx = static_cast<int>(points.size());
                points.push_back(cand);
                active.push_back(new_idx);
                grid[static_cast<std::size_t>(gz * grid_w + gx)] = new_idx;
                found = true;
                break;
            }
        }

        if (!found) {
            active[pick] = active.back();
            active.pop_back();
        }
    }

    return points;
}

} // namespace droj::core::world
