using System;
using System.Collections.Generic;
using Godot;

namespace Droj.Framework.Animation;

/// <summary>
/// Цепочка вторичной динамики (Secondary Motion / Jiggle Chain) для хвостов,
/// кистей оружия, плащевых лент и цепей босса с аэродинамическим сопротивлением и угловым ограничением.
/// </summary>
public sealed class SecondaryMotionJiggleChain
{
    public struct ChainLink
    {
        public Vector3 Position;
        public Vector3 PreviousPosition;
        public float SegmentLength;
        public float Stiffness;
        public float Damping;
    }

    private readonly List<ChainLink> _links = new();
    private float _maxConeAngleRad = 0.95f;
    private Vector3 _gravity = new(0.0f, -9.8f, 0.0f);
    private Vector3 _windVelocity = Vector3.Zero;

    public int LinkCount => _links.Count;

    public void InitializeChain(ReadOnlySpan<Vector3> worldPositions, float baseStiffness = 0.65f, float damping = 0.92f)
    {
        _links.Clear();
        for (int i = 0; i < worldPositions.Length; i++)
        {
            float segLen = i == 0 ? 0.0f : worldPositions[i - 1].DistanceTo(worldPositions[i]);
            float t = worldPositions.Length > 1 ? (float)i / (worldPositions.Length - 1) : 0.0f;
            _links.Add(new ChainLink
            {
                Position = worldPositions[i],
                PreviousPosition = worldPositions[i],
                SegmentLength = Math.Max(0.02f, segLen),
                Stiffness = Mathf.Lerp(baseStiffness, baseStiffness * 0.45f, t),
                Damping = Mathf.Clamp(damping, 0.5f, 0.995f)
            });
        }
    }

    public void SetEnvironment(Vector3 gravity, Vector3 windVelocity, float maxConeAngleRad = 0.95f)
    {
        _gravity = gravity;
        _windVelocity = windVelocity;
        _maxConeAngleRad = Mathf.Clamp(maxConeAngleRad, 0.1f, Mathf.Pi * 0.95f);
    }

    public void Step(float delta, Vector3 anchorWorldPos, Vector3 anchorForwardDir, int solverIterations = 4)
    {
        if (_links.Count < 2 || delta <= 1e-6f) return;

        float dtSq = delta * delta;

        // Закрепляем корневой узел к якорю
        ChainLink root = _links[0];
        root.Position = anchorWorldPos;
        root.PreviousPosition = anchorWorldPos;
        _links[0] = root;

        // Интеграция Верле с гравитацией, ветром и упругим возвратом к направлению якоря
        Vector3 restDir = anchorForwardDir.LengthSquared() > 1e-6f ? anchorForwardDir.Normalized() : Vector3.Back;
        for (int i = 1; i < _links.Count; i++)
        {
            ChainLink link = _links[i];
            Vector3 velocity = (link.Position - link.PreviousPosition) * link.Damping;
            link.PreviousPosition = link.Position;

            Vector3 windDrag = (_windVelocity - velocity * 0.5f) * 1.4f;
            Vector3 desiredTarget = _links[i - 1].Position + restDir * link.SegmentLength;
            Vector3 springForce = (desiredTarget - link.Position) * (link.Stiffness * 32.0f);

            Vector3 accel = _gravity + windDrag + springForce;
            link.Position += velocity + accel * dtSq;
            _links[i] = link;
        }

        // Релаксация длин сегментов и конических угловых ограничений
        int iters = Math.Max(1, solverIterations);
        for (int iter = 0; iter < iters; iter++)
        {
            for (int i = 1; i < _links.Count; i++)
            {
                ChainLink prev = _links[i - 1];
                ChainLink curr = _links[i];

                Vector3 deltaVec = curr.Position - prev.Position;
                float dist = deltaVec.Length();
                Vector3 dir = dist > 1e-6f ? deltaVec / dist : restDir;

                // Ограничение угла отклонения относительно направления родителя
                Vector3 refDir = i == 1
                    ? restDir
                    : (prev.Position - _links[i - 2].Position).Normalized();
                float cosAngle = Mathf.Clamp(dir.Dot(refDir), -1.0f, 1.0f);
                float angle = MathF.Acos(cosAngle);
                if (angle > _maxConeAngleRad)
                {
                    Vector3 axis = refDir.Cross(dir);
                    if (axis.LengthSquared() > 1e-8f)
                    {
                        dir = refDir.Rotated(axis.Normalized(), _maxConeAngleRad);
                    }
                }

                curr.Position = prev.Position + dir * curr.SegmentLength;
                _links[i] = curr;
            }
        }
    }

    public Vector3 GetLinkPosition(int index)
    {
        if (index < 0 || index >= _links.Count) return Vector3.Zero;
        return _links[index].Position;
    }

    public void ApplyToNodes(IReadOnlyList<Node3D> boneNodes)
    {
        int count = Math.Min(boneNodes.Count, _links.Count - 1);
        for (int i = 0; i < count; i++)
        {
            Node3D node = boneNodes[i];
            if (node == null) continue;
            Vector3 p0 = _links[i].Position;
            Vector3 p1 = _links[i + 1].Position;
            Vector3 dir = p1 - p0;
            if (dir.LengthSquared() > 1e-6f)
            {
                node.GlobalPosition = p0;
                node.LookAt(p1, Vector3.Up);
            }
        }
    }
}
