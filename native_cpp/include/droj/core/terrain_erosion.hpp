#pragma once

#include <cstdint>
#include <vector>

namespace droj::core::world {

struct Point2f {
    float x{0.0f};
    float z{0.0f};
};

struct ErosionParams {
    std::uint32_t droplet_count{2500u};
    int max_lifetime{32};
    float inertia{0.12f};
    float sediment_capacity_factor{4.0f};
    float erode_speed{0.32f};
    float deposit_speed{0.28f};
    float evaporate_speed{0.02f};
    float gravity{4.0f};
};

/// Генератор рельефа биомов (FBM Noise + гидравлическая эрозия каплями + алгоритм Бридсона Poisson-Disk).
class TerrainErosionGenerator {
public:
    TerrainErosionGenerator(int width, int height, std::uint64_t world_seed);

    void generate_fbm_heightmap(float scale = 0.045f, int octaves = 4, float amplitude = 8.0f);
    void apply_hydraulic_erosion(const ErosionParams& params);

    [[nodiscard]] float sample_height(float gx, float gz) const noexcept;
    [[nodiscard]] const std::vector<float>& heightmap() const noexcept { return _heights; }
    [[nodiscard]] int width() const noexcept { return _width; }
    [[nodiscard]] int height() const noexcept { return _height; }

    /// Детерминированный алгоритм Бридсона для равномерного распределения деревьев, скал и руин.
    [[nodiscard]] static std::vector<Point2f> generate_poisson_disk(
        float area_width,
        float area_height,
        float min_radius,
        std::uint64_t seed,
        int k_attempts = 24);

private:
    [[nodiscard]] float value_noise_2d(float x, float z) const noexcept;
    [[nodiscard]] std::uint32_t hash_2d(int ix, int iz) const noexcept;
    void compute_gradient(float gx, float gz, float& out_gx, float& out_gz, float& out_h) const noexcept;

    int _width{1};
    int _height{1};
    std::uint64_t _seed{1337u};
    std::vector<float> _heights;
};

} // namespace droj::core::world
