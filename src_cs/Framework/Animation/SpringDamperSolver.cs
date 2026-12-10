using System;
using Godot;

namespace Droj.Framework.Animation;

/// <summary>
/// Решатель пружинно-демпферной динамики 2-го порядка (Second-Order Dynamics)
/// для плавной инерции головы, оружия, плеч и камеры без линейного затухания.
/// </summary>
public sealed class SpringDamperSolver
{
    private Vector3 _xp;
    private Vector3 _y;
    private Vector3 _yd;

    private float _k1;
    private float _k2;
    private float _k3;

    public Vector3 CurrentValue => _y;
    public Vector3 Velocity => _yd;

    public SpringDamperSolver(float frequencyHz, float dampingZeta, float responseR, Vector3 initialPos)
    {
        _xp = initialPos;
        _y = initialPos;
        _yd = Vector3.Zero;
        Configure(frequencyHz, dampingZeta, responseR);
    }

    public void Configure(float frequencyHz, float dampingZeta, float responseR)
    {
        float f = MathF.Max(frequencyHz, 0.05f);
        float z = MathF.Max(dampingZeta, 0.01f);
        float piF = MathF.PI * f;
        _k1 = z / piF;
        _k2 = 1.0f / ((2.0f * piF) * (2.0f * piF));
        _k3 = (responseR * z) / (2.0f * piF);
    }

    public void Reset(Vector3 pos)
    {
        _xp = pos;
        _y = pos;
        _yd = Vector3.Zero;
    }

    public Vector3 Update(float delta, Vector3 targetPos)
    {
        float dt = Math.Clamp(delta, 0.0001f, 0.05f);
        Vector3 xd = (targetPos - _xp) / dt;
        _xp = targetPos;

        float k2Stable = MathF.Max(_k2, MathF.Max(dt * dt * 0.5f + dt * _k1 * 0.5f, dt * _k1));
        _y += dt * _yd;
        _yd += dt * (targetPos + _k3 * xd - _y - _k1 * _yd) / k2Stable;
        return _y;
    }
}
