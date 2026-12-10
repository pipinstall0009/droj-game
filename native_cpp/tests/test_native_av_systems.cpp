#include "droj/core/audio_foley_synth.hpp"
#include "droj/core/lighting_atmosphere.hpp"
#include "droj/core/lod_and_culling_grid.hpp"
#include "droj/core/vfx_particle_field.hpp"
#include "droj/core/acoustic_ray_occlusion.hpp"
#include "droj/core/procedural_music_sequencer.hpp"
#include "droj/core/camera_shake_and_dof.hpp"
#include "droj/core/volumetric_cloud_and_snow_sim.hpp"
#include "droj/core/ribbon_and_trail_mesh_sim.hpp"
#include "droj/core/binaural_hrtf_panner.hpp"
#include "droj/core/lightning_and_thunder_sim.hpp"

#include <cassert>
#include <cmath>
#include <iostream>
#include <vector>

namespace droj::tests {

void run_av_cpp_tests() {
    // 1. NordicAtmosphereSolver: Kelvin, day vs night, aurora visibility
    {
        droj::core::visual::NordicAtmosphereSolver solver;
        const auto noon = solver.evaluate({12.5f, 0.1f, -8.0f, 66.5f, 150.0f});
        const auto midnight = solver.evaluate({0.5f, 0.05f, -26.0f, 66.5f, 150.0f});
        const auto blizzard = solver.evaluate({12.5f, 0.95f, -20.0f, 66.5f, 150.0f});

        assert(noon.sun_energy > midnight.sun_energy);
        assert(midnight.aurora_visibility > 0.4f);
        assert(noon.aurora_visibility < 0.05f);
        assert(blizzard.volumetric_fog_density > noon.volumetric_fog_density);
        assert(midnight.starfield_intensity > 0.5f);

        const auto warm = droj::core::visual::NordicAtmosphereSolver::kelvin_to_rgb(2200.0f);
        const auto cool = droj::core::visual::NordicAtmosphereSolver::kelvin_to_rgb(9000.0f);
        assert(warm.r > warm.b);
        assert(cool.b >= cool.r);
    }

    // 2. FoleyModalSynthesizer: snow steps, parry clang, Karplus-Strong bow twang
    {
        droj::core::audio::FoleyModalSynthesizer synth(44100.0f);
        synth.trigger_event(droj::core::audio::FoleyEventType::SnowFootstep, 0.9f, -0.3f, 1.0f, 101u);
        synth.trigger_event(droj::core::audio::FoleyEventType::ParryClang, 1.1f, 0.25f, 1.05f, 202u);
        synth.trigger_event(droj::core::audio::FoleyEventType::BowTwang, 0.8f, 0.0f, 0.95f, 303u);
        assert(synth.active_voice_count() == 3u);

        std::vector<float> left(1024, 0.0f);
        std::vector<float> right(1024, 0.0f);
        synth.render_stereo(left.data(), right.data(), 1024u);

        assert(synth.last_rms_level() > 0.005f);
        for (std::size_t i = 0; i < 1024u; ++i) {
            assert(std::isfinite(left[i]) && std::isfinite(right[i]));
            assert(std::abs(left[i]) <= 1.0f && std::abs(right[i]) <= 1.0f);
        }
    }

    // 3. ParticleFieldSimulator: burst spawn, curl wind, ground bounce, lifetime expiry
    {
        droj::core::vfx::ParticleFieldSimulator sim(256u);
        sim.spawn_burst({
            droj::core::vfx::ParticleKind::ParrySpark,
            0.0f, 1.2f, 0.0f,
            0.0f, 1.0f, 0.2f,
            48u, 3.0f, 7.0f, 0.7f, 0.5f, 777u
        });
        for (int i = 0; i < 10; ++i) {
            sim.step(0.016f, 2.5f, 0.0f, -1.0f, 0.0f);
        }
        assert(sim.alive_count() == 48u);

        std::vector<float> packed;
        sim.copy_packed_positions(packed);
        assert(packed.size() == 48u * 3u);

        for (int i = 0; i < 40; ++i) {
            sim.step(0.02f, 0.0f, 0.0f, 0.0f, 0.0f);
        }
        assert(sim.alive_count() == 0u);
    }

    // 4. LodAndLightBudgeter: hysteresis stability + top-K light/shadow budgeting
    {
        droj::core::visual::LodAndLightBudgeter budgeter;
        const droj::core::visual::LodThresholds th{14.0f, 34.0f, 75.0f, 130.0f, 2.5f};

        // Hysteresis keeps LOD0 at 15.0m (< 14 + 2.5) and switches at 17.0m
        assert(budgeter.select_lod_with_hysteresis(0u, 15.0f, th) == 0u);
        assert(budgeter.select_lod_with_hysteresis(0u, 17.0f, th) == 1u);
        assert(budgeter.select_lod_with_hysteresis(1u, 13.0f, th) == 1u);
        assert(budgeter.select_lod_with_hysteresis(1u, 11.0f, th) == 0u);
        assert(budgeter.select_lod_with_hysteresis(2u, 140.0f, th) == 255u);

        std::vector<droj::core::visual::LightCandidate> lights;
        for (std::uint32_t i = 0; i < 20u; ++i) {
            lights.push_back({
                i + 1u,
                static_cast<float>(i) * 2.0f, 1.5f, 0.0f,
                2.0f, 10.0f, 1.0f, true
            });
        }
        const auto active = budgeter.select_active_lights(lights, 0.0f, 1.5f, 0.0f, 8u, 3u);
        assert(active.size() == 8u);
        std::uint32_t shadow_cnt = 0u;
        for (const auto& l : active) {
            if (l.shadow_enabled) {
                ++shadow_cnt;
            }
        }
        assert(shadow_cnt == 3u);
    }


    // 5. AcousticRayEstimator: wall occlusion, cold-air HF loss, Sabine RT60
    {
        droj::core::audio::AcousticRayEstimator est;
        est.set_obstacles({
            {-1.0f, 0.0f, 4.0f, 1.0f, 4.0f, 5.0f, 0.15f, 18.0f}
        });
        const auto occluded = est.evaluate_source_to_listener(0.0f, 1.5f, 0.0f, 0.0f, 1.5f, 8.0f, -25.0f, 0.4f);
        assert(occluded.direct_occlusion_01 > 0.5f);
        assert(occluded.lowpass_cutoff_hz < 9000.0f);
        assert(occluded.air_hf_atten_db > 0.2f);
        const float rt60 = droj::core::audio::AcousticRayEstimator::compute_sabine_rt60(400.0f, 340.0f, 0.25f);
        assert(rt60 > 0.3f && rt60 < 2.0f);
    }

    // 6. NordicMusicSynthesizer: Dorian/Aeolian sequencer + war drums + tagelharpa
    {
        droj::core::audio::NordicMusicSynthesizer seq(44100.0f);
        seq.set_context({92.0f, 0.85f, 0.6f, droj::core::audio::NordicScaleMode::DDorian});
        std::vector<float> l(2048, 0.0f), r(2048, 0.0f);
        for (int blk = 0; blk < 12; ++blk) {
            seq.render_stereo_block(l.data(), r.data(), 2048u);
        }
        assert(seq.current_step() >= 1u);
        assert(seq.last_peak_level() > 0.05f && seq.last_peak_level() <= 1.0f);
    }


    // 7. CameraShakeAndDofSolver: trauma shake, FOV spring kick, DOF focal rack
    {
        droj::core::visual::CameraShakeAndDofSolver cam;
        cam.add_trauma(0.75f);
        cam.trigger_fov_kick(-5.0f);
        cam.set_target_focus_distance(32.0f);
        cam.step(0.016f);
        assert(cam.state().trauma_01 > 0.6f);
        assert(cam.state().fov_offset_deg < 0.0f);
        assert(cam.state().focus_distance_m > 12.0f);
    }

    // 8. SnowAccumulationGrid: footprint carving and snowfall refill
    {
        droj::core::visual::SnowAccumulationGrid snow(32u, 32u, 0.5f);
        const float before = snow.sample_snow_depth(4.0f, 4.0f);
        snow.carve_footprint(4.0f, 4.0f, 0.6f, 0.2f);
        const float after = snow.sample_snow_depth(4.0f, 4.0f);
        assert(after < before);
        snow.deposit_snowfall(0.1f, 1.0f, 2.0f, 1.0f);
        assert(snow.sample_snow_depth(4.0f, 4.0f) > after);
    }


    // 9. WeaponTrailSplineBuilder: Catmull-Rom sword trail vertices & fade
    {
        droj::core::visual::WeaponTrailSplineBuilder trail(16u, 0.3f);
        for (int i = 0; i < 6; ++i) {
            const float x = static_cast<float>(i) * 0.4f;
            trail.push_sample(x, 1.0f, 0.0f, x, 2.1f, 0.2f);
        }
        std::vector<droj::core::visual::RibbonVertex> verts;
        trail.build_triangle_strip_vertices(verts, 3u);
        assert(verts.size() > 20u);
        for (int s = 0; s < 7; ++s) { trail.step(0.05f); }
        assert(trail.sample_count() == 0u);
    }

    // 10. BinauralHrtfPanner: ITD delay, ILD gain, head-shadow filtering
    {
        droj::core::audio::BinauralHrtfPanner panner(44100.0f);
        const auto right_cue = panner.compute_binaural_params(1.2f, 4.0f);
        assert(right_cue.right_gain > right_cue.left_gain);
        assert(right_cue.left_delay_samples > right_cue.right_delay_samples);
        assert(right_cue.left_head_shadow_hz < right_cue.right_head_shadow_hz);

        std::vector<float> mono(128, 0.5f), out_l(128, 0.0f), out_r(128, 0.0f);
        panner.process_mono_to_stereo(mono.data(), out_l.data(), out_r.data(), 128u, 1.2f, 4.0f);
        assert(out_r[127] > out_l[127]);
    }


    // 11. ArcticStormFxScheduler: cold-air thunder delay & flash decay
    {
        droj::core::visual::ArcticStormFxScheduler storm;
        const float delay = storm.trigger_lightning(324.0f, 1.0f);
        assert(std::abs(delay - 1.0f) < 0.02f);
        assert(storm.pending_thunder_count() == 1u);
        for (int i = 0; i < 12; ++i) {
            storm.step(0.1f);
        }
        assert(storm.pending_thunder_count() == 0u);
        assert(storm.arrived_thunder_count() == 1u);
    }

    std::cout << "ALL 11 AUDIO/VISUAL C++20 SYSTEM SUITES PASSED!" << std::endl;
}

} // namespace droj::tests
