#pragma once

#include <cstdint>
#include <vector>

namespace droj::core::vfx {

enum class ParticleKind : std::uint8_t {
    SnowFlake = 0,
    ParrySpark = 1,
    FrostShard = 2,
    CampfireEmber = 3,
    BloodMist = 4
};

struct VfxParticle {
    bool alive{false};
    ParticleKind kind{ParticleKind::SnowFlake};
    float px{0.0f}, py{0.0f}, pz{0.0f};
    float vx{0.0f}, vy{0.0f}, vz{0.0f};
    float age_sec{0.0f};
    float lifetime_sec{1.0f};
    float size{0.05f};
    float r{1.0f}, g{1.0f}, b{1.0f}, a{1.0f};
};

struct ParticleBurstRequest {
    ParticleKind kind{ParticleKind::ParrySpark};
    float origin_x{0.0f}, origin_y{0.0f}, origin_z{0.0f};
    float dir_x{0.0f}, dir_y{1.0f}, dir_z{0.0f};
    std::uint32_t count{24u};
    float speed_min{2.0f};
    float speed_max{8.0f};
    float spread_rad{0.75f};
    float lifetime_sec{0.85f};
    std::uint32_t seed{0xA5A5F00Du};
};

class ParticleFieldSimulator {
public:
    explicit ParticleFieldSimulator(std::uint32_t capacity = 2048u);

    void spawn_burst(const ParticleBurstRequest& req) noexcept;
    void step(float dt, float wind_x, float wind_y, float wind_z, float ground_y = 0.0f) noexcept;
    void clear() noexcept;

    [[nodiscard]] std::uint32_t alive_count() const noexcept { return alive_count_; }
    [[nodiscard]] std::uint32_t capacity() const noexcept {
        return static_cast<std::uint32_t>(particles_.size());
    }
    [[nodiscard]] const std::vector<VfxParticle>& particles() const noexcept { return particles_; }

    void copy_packed_positions(std::vector<float>& out_xyz) const;

private:
    std::vector<VfxParticle> particles_;
    std::uint32_t cursor_{0u};
    std::uint32_t alive_count_{0u};

    [[nodiscard]] static float next_rand01(std::uint32_t& state) noexcept;
    static void eval_curl_noise(float x, float y, float z, float t,
                                              float& out_x, float& out_y, float& out_z) noexcept;
};

} // namespace droj::core::vfx
