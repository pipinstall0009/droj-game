using System;
using System.Collections.Generic;
using Godot;

namespace Droj.Framework.Animation;

/// <summary>
/// Физический симулятор ткани (плащи, знамёна, шарфы) на базе интегрирования Верле (Verlet)
/// с ограничениями растяжения, сферическими коллайдерами тела и порывами ветра.
/// </summary>
public sealed class VerletClothSimulator
{
    public struct ClothParticle
    {
        public Vector3 Position;
        public Vector3 PrevPosition;
        public Vector3 Acceleration;
        public bool Pinned;
    }

    private readonly struct DistanceConstraint
    {
        public readonly int IndexA;
        public readonly int IndexB;
        public readonly float RestLength;

        public DistanceConstraint(int a, int b, float restLen)
        {
            IndexA = a;
            IndexB = b;
            RestLength = restLen;
        }
    }

    public int Columns { get; }
    public int Rows { get; }
    public ClothParticle[] Particles { get; }
    private readonly List<DistanceConstraint> _constraints = new();

    public float Damping { get; set; } = 0.965f;
    public int SolverIterations { get; set; } = 4;

    public VerletClothSimulator(int columns, int rows, float width, float height)
    {
        Columns = Math.Max(columns, 2);
        Rows = Math.Max(rows, 2);
        Particles = new ClothParticle[Columns * Rows];

        float dx = width / (Columns - 1);
        float dy = height / (Rows - 1);

        for (int r = 0; r < Rows; r++)
        {
            for (int c = 0; c < Columns; c++)
            {
                int idx = r * Columns + c;
                var pos = new Vector3((c - (Columns - 1) * 0.5f) * dx, -r * dy, 0.0f);
                Particles[idx] = new ClothParticle
                {
                    Position = pos,
                    PrevPosition = pos,
                    Acceleration = Vector3.Zero,
                    Pinned = r == 0,
                };
            }
        }

        // Структурные и диагональные (shear) связи
        for (int r = 0; r < Rows; r++)
        {
            for (int c = 0; c < Columns; c++)
            {
                int idx = r * Columns + c;
                if (c < Columns - 1)
                {
                    _constraints.Add(new DistanceConstraint(idx, idx + 1, dx));
                }
                if (r < Rows - 1)
                {
                    _constraints.Add(new DistanceConstraint(idx, idx + Columns, dy));
                }
                if (c < Columns - 1 && r < Rows - 1)
                {
                    float diag = MathF.Sqrt(dx * dx + dy * dy);
                    _constraints.Add(new DistanceConstraint(idx, idx + Columns + 1, diag));
                    _constraints.Add(new DistanceConstraint(idx + 1, idx + Columns, diag));
                }
            }
        }
    }

    public void SetPinnedTopRow(Vector3 origin, Basis orientation, float width)
    {
        float dx = width / (Columns - 1);
        for (int c = 0; c < Columns; c++)
        {
            var local = new Vector3((c - (Columns - 1) * 0.5f) * dx, 0.0f, 0.0f);
            Vector3 world = origin + orientation * local;
            Particles[c].Position = world;
            Particles[c].PrevPosition = world;
            Particles[c].Pinned = true;
        }
    }

    public void Step(float delta, Vector3 gravity, Vector3 windForce, Vector3 bodySphereCenter, float bodySphereRadius)
    {
        float dt = Math.Clamp(delta, 0.0005f, 0.033f);
        float dtSq = dt * dt;

        for (int i = 0; i < Particles.Length; i++)
        {
            if (Particles[i].Pinned) continue;
            Vector3 cur = Particles[i].Position;
            Vector3 vel = (cur - Particles[i].PrevPosition) * Damping;
            Vector3 totalForce = gravity + windForce;
            Particles[i].PrevPosition = cur;
            Particles[i].Position = cur + vel + totalForce * dtSq;
        }

        for (int iter = 0; iter < SolverIterations; iter++)
        {
            for (int c = 0; c < _constraints.Count; c++)
            {
                var link = _constraints[c];
                Vector3 pA = Particles[link.IndexA].Position;
                Vector3 pB = Particles[link.IndexB].Position;
                Vector3 deltaVec = pB - pA;
                float dist = deltaVec.Length();
                if (dist < 0.00001f) continue;

                float diff = (dist - link.RestLength) / dist;
                bool pinA = Particles[link.IndexA].Pinned;
                bool pinB = Particles[link.IndexB].Pinned;

                if (!pinA && !pinB)
                {
                    Vector3 corr = deltaVec * (0.5f * diff);
                    Particles[link.IndexA].Position += corr;
                    Particles[link.IndexB].Position -= corr;
                }
                else if (!pinA)
                {
                    Particles[link.IndexA].Position += deltaVec * diff;
                }
                else if (!pinB)
                {
                    Particles[link.IndexB].Position -= deltaVec * diff;
                }
            }

            // Выталкивание из сферического коллайдера торса
            if (bodySphereRadius > 0.01f)
            {
                float rSq = bodySphereRadius * bodySphereRadius;
                for (int i = 0; i < Particles.Length; i++)
                {
                    if (Particles[i].Pinned) continue;
                    Vector3 toP = Particles[i].Position - bodySphereCenter;
                    float dSq = toP.LengthSquared();
                    if (dSq < rSq && dSq > 0.00001f)
                    {
                        Particles[i].Position = bodySphereCenter + toP.Normalized() * bodySphereRadius;
                    }
                }
            }
        }
    }
}
