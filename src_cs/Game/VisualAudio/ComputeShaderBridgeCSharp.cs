#nullable enable
using Godot;
using System;
using System.Runtime.InteropServices;

namespace Droj.Game.VisualAudio;

/// <summary>
/// Manages local RenderingDevice compute pipelines for blizzard particles and snow footprint heightmaps.
/// Falls back cleanly to CPU buffers when running under Compatibility/OpenGL or headless mode.
/// </summary>
public sealed partial class ComputeShaderBridgeCSharp : Node
{
    public const int ParticleCount = 4096;
    public const int FootprintResolution = 256;

    [Export] public string BlizzardShaderPath { get; set; } = "res://shaders/compute/blizzard_particles.glsl";
    [Export] public string FootprintShaderPath { get; set; } = "res://shaders/compute/snow_footprint_sim.glsl";

    private RenderingDevice? _rd;
    private Rid _blizzardShader;
    private Rid _blizzardPipeline;
    private Rid _blizzardBuffer;
    private Rid _blizzardUniformSet;

    private Rid _footprintShader;
    private Rid _footprintPipeline;
    private Rid _footprintTexture;
    private Rid _footprintUniformSet;

    private bool _gpuReady;
    private readonly float[] _cpuParticles = new float[ParticleCount * 8];
    private readonly float[] _cpuFootprintGrid = new float[FootprintResolution * FootprintResolution];
    private readonly byte[] _pushConstantScratch = new byte[32];

    public bool IsGpuComputeActive => _gpuReady;

    public override void _Ready()
    {
        InitializeCpuFallback();
        TryInitializeComputeDevice();
    }

    public override void _ExitTree()
    {
        ReleaseGpuResources();
    }

    private void InitializeCpuFallback()
    {
        var rng = new Random(0x5F3759DF);
        for (int i = 0; i < ParticleCount; i++)
        {
            int idx = i * 8;
            _cpuParticles[idx + 0] = (float)(rng.NextDouble() * 40.0 - 20.0);
            _cpuParticles[idx + 1] = (float)(rng.NextDouble() * 14.0);
            _cpuParticles[idx + 2] = (float)(rng.NextDouble() * 40.0 - 20.0);
            _cpuParticles[idx + 3] = (float)(0.5 + rng.NextDouble() * 1.5);
            _cpuParticles[idx + 4] = -1.2f;
            _cpuParticles[idx + 5] = -1.8f;
            _cpuParticles[idx + 6] = 0.4f;
            _cpuParticles[idx + 7] = (float)rng.NextDouble();
        }
        Array.Fill(_cpuFootprintGrid, 0.0f);
    }

    private void TryInitializeComputeDevice()
    {
        if (DisplayServer.GetName() == "headless")
        {
            _gpuReady = false;
            return;
        }

        _rd = RenderingServer.CreateLocalRenderingDevice();
        if (_rd is null)
        {
            _gpuReady = false;
            return;
        }

        bool okBlizzard = SetupBlizzardPipeline();
        bool okFootprint = SetupFootprintPipeline();
        _gpuReady = okBlizzard && okFootprint;
        if (!_gpuReady)
        {
            ReleaseGpuResources();
        }
    }

    private bool SetupBlizzardPipeline()
    {
        if (_rd is null || !ResourceLoader.Exists(BlizzardShaderPath))
        {
            return false;
        }

        var shaderFile = ResourceLoader.Load<RDShaderFile>(BlizzardShaderPath);
        if (shaderFile is null)
        {
            return false;
        }

        RDShaderSpirV spirv = shaderFile.GetSpirV();
        _blizzardShader = _rd.ShaderCreateFromSpirV(spirv);
        if (!_blizzardShader.IsValid)
        {
            return false;
        }

        byte[] initialBytes = new byte[_cpuParticles.Length * sizeof(float)];
        Buffer.BlockCopy(_cpuParticles, 0, initialBytes, 0, initialBytes.Length);
        _blizzardBuffer = _rd.StorageBufferCreate((uint)initialBytes.Length, initialBytes);

        var uniform = new RDUniform
        {
            UniformType = RenderingDevice.UniformType.StorageBuffer,
            Binding = 0
        };
        uniform.AddId(_blizzardBuffer);

        _blizzardUniformSet = _rd.UniformSetCreate(new Godot.Collections.Array<RDUniform> { uniform }, _blizzardShader, 0);
        _blizzardPipeline = _rd.ComputePipelineCreate(_blizzardShader);
        return _blizzardPipeline.IsValid && _blizzardUniformSet.IsValid;
    }

    private bool SetupFootprintPipeline()
    {
        if (_rd is null || !ResourceLoader.Exists(FootprintShaderPath))
        {
            return false;
        }

        var shaderFile = ResourceLoader.Load<RDShaderFile>(FootprintShaderPath);
        if (shaderFile is null)
        {
            return false;
        }

        RDShaderSpirV spirv = shaderFile.GetSpirV();
        _footprintShader = _rd.ShaderCreateFromSpirV(spirv);
        if (!_footprintShader.IsValid)
        {
            return false;
        }

        var fmt = new RDTextureFormat
        {
            Width = FootprintResolution,
            Height = FootprintResolution,
            Format = RenderingDevice.DataFormat.R32Sfloat,
            UsageBits = RenderingDevice.TextureUsageBits.StorageBit |
                        RenderingDevice.TextureUsageBits.SamplingBit |
                        RenderingDevice.TextureUsageBits.CanCopyFromBit
        };
        _footprintTexture = _rd.TextureCreate(fmt, new RDTextureView());

        var uniform = new RDUniform
        {
            UniformType = RenderingDevice.UniformType.Image,
            Binding = 0
        };
        uniform.AddId(_footprintTexture);

        _footprintUniformSet = _rd.UniformSetCreate(new Godot.Collections.Array<RDUniform> { uniform }, _footprintShader, 0);
        _footprintPipeline = _rd.ComputePipelineCreate(_footprintShader);
        return _footprintPipeline.IsValid && _footprintUniformSet.IsValid;
    }

    public void DispatchStep(
        float delta,
        float elapsedSec,
        Vector3 windVelocity,
        Vector3 playerWorldPos,
        Vector2 stampUv,
        float stampRadiusUv,
        float stampDepth)
    {
        if (_gpuReady && _rd is not null)
        {
            DispatchGpuBlizzard(delta, elapsedSec, windVelocity, playerWorldPos);
            DispatchGpuFootprint(delta, stampUv, stampRadiusUv, stampDepth);
            _rd.Submit();
            _rd.Sync();
        }
        else
        {
            StepCpuFallback(delta, windVelocity, stampUv, stampRadiusUv, stampDepth);
        }
    }

    private void DispatchGpuBlizzard(float delta, float elapsedSec, Vector3 wind, Vector3 playerPos)
    {
        if (_rd is null)
        {
            return;
        }

        Span<float> pc = MemoryMarshal.Cast<byte, float>(_pushConstantScratch.AsSpan());
        pc[0] = wind.X;
        pc[1] = wind.Y;
        pc[2] = wind.Z;
        pc[3] = delta;
        pc[4] = playerPos.X;
        pc[5] = playerPos.Y;
        pc[6] = playerPos.Z;
        pc[7] = elapsedSec;

        long list = _rd.ComputeListBegin();
        _rd.ComputeListBindComputePipeline(list, _blizzardPipeline);
        _rd.ComputeListBindUniformSet(list, _blizzardUniformSet, 0);
        _rd.ComputeListSetPushConstant(list, _pushConstantScratch, (uint)_pushConstantScratch.Length);
        _rd.ComputeListDispatch(list, ParticleCount / 64, 1, 1);
        _rd.ComputeListEnd();
    }

    private void DispatchGpuFootprint(float delta, Vector2 stampUv, float radiusUv, float depth)
    {
        if (_rd is null)
        {
            return;
        }

        Span<float> pc = MemoryMarshal.Cast<byte, float>(_pushConstantScratch.AsSpan());
        pc[0] = stampUv.X;
        pc[1] = stampUv.Y;
        pc[2] = radiusUv;
        pc[3] = depth;
        pc[4] = delta * 0.045f;
        pc[5] = FootprintResolution;
        pc[6] = 0.0f;
        pc[7] = 0.0f;

        long list = _rd.ComputeListBegin();
        _rd.ComputeListBindComputePipeline(list, _footprintPipeline);
        _rd.ComputeListBindUniformSet(list, _footprintUniformSet, 0);
        _rd.ComputeListSetPushConstant(list, _pushConstantScratch, (uint)_pushConstantScratch.Length);
        _rd.ComputeListDispatch(list, FootprintResolution / 8, FootprintResolution / 8, 1);
        _rd.ComputeListEnd();
    }

    private void StepCpuFallback(float delta, Vector3 wind, Vector2 stampUv, float radiusUv, float depth)
    {
        float dt = Math.Clamp(delta, 0.0f, 0.05f);
        for (int i = 0; i < ParticleCount; i++)
        {
            int idx = i * 8;
            _cpuParticles[idx + 0] += wind.X * dt;
            _cpuParticles[idx + 1] += (wind.Y - 1.5f) * dt;
            _cpuParticles[idx + 2] += wind.Z * dt;
            if (_cpuParticles[idx + 1] < 0.0f)
            {
                _cpuParticles[idx + 1] = 14.0f;
            }
        }

        if (depth > 0.001f && radiusUv > 0.0001f)
        {
            int cx = (int)(stampUv.X * FootprintResolution);
            int cy = (int)(stampUv.Y * FootprintResolution);
            int rPx = Math.Max(1, (int)(radiusUv * FootprintResolution));
            for (int y = Math.Max(0, cy - rPx); y <= Math.Min(FootprintResolution - 1, cy + rPx); y++)
            {
                for (int x = Math.Max(0, cx - rPx); x <= Math.Min(FootprintResolution - 1, cx + rPx); x++)
                {
                    float dx = (x - cx) / (float)rPx;
                    float dy = (y - cy) / (float)rPx;
                    float d2 = dx * dx + dy * dy;
                    if (d2 < 1.0f)
                    {
                        int cell = y * FootprintResolution + x;
                        _cpuFootprintGrid[cell] = Math.Max(_cpuFootprintGrid[cell], depth * (1.0f - d2));
                    }
                }
            }
        }
    }

    private void ReleaseGpuResources()
    {
        if (_rd is null)
        {
            return;
        }
        if (_blizzardPipeline.IsValid) _rd.FreeRid(_blizzardPipeline);
        if (_blizzardUniformSet.IsValid) _rd.FreeRid(_blizzardUniformSet);
        if (_blizzardBuffer.IsValid) _rd.FreeRid(_blizzardBuffer);
        if (_blizzardShader.IsValid) _rd.FreeRid(_blizzardShader);
        if (_footprintPipeline.IsValid) _rd.FreeRid(_footprintPipeline);
        if (_footprintUniformSet.IsValid) _rd.FreeRid(_footprintUniformSet);
        if (_footprintTexture.IsValid) _rd.FreeRid(_footprintTexture);
        if (_footprintShader.IsValid) _rd.FreeRid(_footprintShader);
        _rd.Free();
        _rd = null;
        _gpuReady = false;
    }
}
