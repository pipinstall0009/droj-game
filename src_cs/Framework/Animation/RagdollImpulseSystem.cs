using System;
using Godot;

namespace Droj.Framework.Animation;

/// <summary>
/// Контроллер активного рэгдолла и процедурной реакции на попадания (Physical Hit-Reaction):
/// затухающие угловые импульсы костей с пружинным возвратом в исходную позу.
/// </summary>
public sealed class RagdollImpulseSystem
{
    private readonly Vector3[] _angularVelocities;
    private readonly Vector3[] _angularOffsets;
    private readonly float _stiffness;
    private readonly float _damping;

    public RagdollImpulseSystem(int boneCount, float stiffness = 85.0f, float damping = 11.0f)
    {
        int n = Math.Max(boneCount, 1);
        _angularVelocities = new Vector3[n];
        _angularOffsets = new Vector3[n];
        _stiffness = MathF.Max(stiffness, 5.0f);
        _damping = MathF.Max(damping, 1.0f);
    }

    public void ApplyHitImpulse(int boneIndex, Vector3 worldHitDir, float strength)
    {
        if (boneIndex < 0 || boneIndex >= _angularVelocities.Length) return;
        Vector3 dir = worldHitDir.LengthSquared() > 0.0001f ? worldHitDir.Normalized() : Vector3.Back;
        // Преобразуем направление удара в ось опрокидывания кости
        var torqueAxis = new Vector3(dir.Z, 0.15f * dir.X, -dir.X);
        _angularVelocities[boneIndex] += torqueAxis * strength;
    }

    public void Step(float delta)
    {
        float dt = Math.Clamp(delta, 0.0005f, 0.033f);
        for (int i = 0; i < _angularOffsets.Length; i++)
        {
            Vector3 accel = -_stiffness * _angularOffsets[i] - _damping * _angularVelocities[i];
            _angularVelocities[i] += accel * dt;
            _angularOffsets[i] += _angularVelocities[i] * dt;
        }
    }

    public Quaternion GetBoneOffsetRotation(int boneIndex)
    {
        if (boneIndex < 0 || boneIndex >= _angularOffsets.Length) return Quaternion.Identity;
        Vector3 euler = _angularOffsets[boneIndex];
        return Quaternion.FromEuler(euler);
    }
}
