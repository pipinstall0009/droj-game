#nullable enable
using System;
using System.Collections.Generic;
using Godot;

namespace Droj.Game.CombatAnim;

public enum ProjectileType : byte
{
    Arrow = 0,
    HeavyBolt = 1,
    ThrowingKnife = 2,
    AshShard = 3,
    SiegeJavelin = 4
}

public enum ProjectileResolutionKind : byte
{
    InFlight = 0,
    Impacted = 1,
    DeflectedByBlade = 2,
    BlockedByShield = 3,
    Ricocheted = 4,
    Expired = 5
}

public readonly record struct ProjectileBallisticConfig(
    ProjectileType Kind,
    float MassKg,
    float DragCoefficient,
    float CrossSectionM2,
    float GravityMps2,
    float BaseDamage,
    float ArmorPenetration,
    float PoiseDamage,
    float MaxLifetimeSec,
    float RicochetMaxGrazingDeg,
    bool CanBeBladeDeflected);

public sealed class ActiveProjectileInstance
{
    public ulong Id { get; init; }
    public ulong OwnerInstanceId { get; set; }
    public ProjectileBallisticConfig Config { get; init; }
    public Vector3 Position { get; set; }
    public Vector3 PrevPosition { get; set; }
    public Vector3 Velocity { get; set; }
    public Vector3 SpinAxis { get; set; } = Vector3.Up;
    public float SpinRadPerSec { get; set; }
    public float ElapsedSec { get; set; }
    public byte BounceCount { get; set; }
    public bool Active { get; set; } = true;
    public Node3D? VisualNode { get; set; }
}

/// <summary>
/// C# RK4 aerodynamic projectile manager with swept PhysicsDirectSpaceState3D raycasts,
/// blade-deflection reflection along camera aim, grazing ricochet, and bone-pinning.
/// </summary>
public partial class ProjectileBallisticsAndDeflectCSharp : Node
{
    [Export] public float AirDensityKgM3 { get; set; } = 1.225f;
    [Export] public Vector3 WindVelocity { get; set; } = Vector3.Zero;
    [Export] public uint WorldCollisionMask { get; set; } = 0xFFFFu;
    [Export] public int MaxActiveProjectiles { get; set; } = 128;

    private readonly List<ActiveProjectileInstance> _active = new(64);
    private readonly Queue<ActiveProjectileInstance> _pool = new(64);
    private ulong _nextId = 1;

    public event Action<ActiveProjectileInstance, Vector3, Vector3, ulong>? OnProjectileDeflected;
    public event Action<ActiveProjectileInstance, Node3D?, Vector3, float, float>? OnProjectileImpacted;

    public override void _PhysicsProcess(double delta)
    {
        var dt = Mathf.Clamp((float)delta, 0.0005f, 0.05f);
        var world3D = GetViewport()?.World3D;
        var space = world3D?.DirectSpaceState;

        for (int i = _active.Count - 1; i >= 0; --i)
        {
            var p = _active[i];
            if (!p.Active)
            {
                RecycleAt(i);
                continue;
            }

            IntegrateRk4(p, dt);
            if (!p.Active)
            {
                RecycleAt(i);
                continue;
            }

            if (space is not null)
            {
                var outcome = SweptRaycastStep(space, p);
                if (outcome == ProjectileResolutionKind.Expired ||
                    outcome == ProjectileResolutionKind.Impacted ||
                    outcome == ProjectileResolutionKind.BlockedByShield)
                {
                    RecycleAt(i);
                    continue;
                }
            }

            UpdateVisualTransform(p);
        }
    }

    public ulong SpawnProjectile(
        ulong ownerInstanceId,
        Vector3 origin,
        Vector3 initialVelocity,
        ProjectileBallisticConfig config,
        Node3D? visualNode = null)
    {
        if (_active.Count >= MaxActiveProjectiles && _active.Count > 0)
        {
            RecycleAt(0);
        }

        var inst = _pool.Count > 0 ? _pool.Dequeue() : new ActiveProjectileInstance();
        var spawned = new ActiveProjectileInstance
        {
            Id = _nextId++,
            OwnerInstanceId = ownerInstanceId,
            Config = config,
            Position = origin,
            PrevPosition = origin,
            Velocity = initialVelocity,
            SpinAxis = initialVelocity.Normalized().Cross(Vector3.Right).Normalized(),
            SpinRadPerSec = config.Kind == ProjectileType.Arrow ? 28.0f : 6.0f,
            ElapsedSec = 0.0f,
            BounceCount = 0,
            Active = true,
            VisualNode = visualNode ?? inst.VisualNode
        };

        _active.Add(spawned);
        UpdateVisualTransform(spawned);
        return spawned.Id;
    }

    public static Vector3 ComputeLeadLaunchVelocity(
        Vector3 muzzle,
        Vector3 targetPos,
        Vector3 targetVel,
        float launchSpeed,
        float gravityMps2)
    {
        float v = Mathf.Max(5.0f, launchSpeed);
        Vector3 aim = targetPos;
        for (int pass = 0; pass < 2; ++pass)
        {
            float dist = (aim - muzzle).Length();
            float tof = dist / v;
            aim = targetPos + targetVel * tof + new Vector3(0.0f, 0.5f * gravityMps2 * tof * tof, 0.0f);
        }
        Vector3 dir = aim - muzzle;
        return (dir.LengthSquared() > 1e-6f ? dir.Normalized() : Vector3.Forward) * v;
    }

    private Vector3 ComputeAcceleration(ActiveProjectileInstance p, Vector3 vel)
    {
        Vector3 relVel = vel - WindVelocity;
        float speed = relVel.Length();
        float dragFactor =
            (0.5f * AirDensityKgM3 * p.Config.DragCoefficient * p.Config.CrossSectionM2) /
            Mathf.Max(0.005f, p.Config.MassKg);

        Vector3 accel = new Vector3(0.0f, -p.Config.GravityMps2, 0.0f);
        if (speed > 1e-4f)
        {
            accel -= relVel * (dragFactor * speed);
        }
        if (Mathf.Abs(p.SpinRadPerSec) > 1e-3f)
        {
            accel += p.SpinAxis.Cross(relVel) * (0.004f * p.SpinRadPerSec);
        }
        return accel;
    }

    private void IntegrateRk4(ActiveProjectileInstance p, float dt)
    {
        p.PrevPosition = p.Position;
        Vector3 x1 = p.Position;
        Vector3 v1 = p.Velocity;
        Vector3 a1 = ComputeAcceleration(p, v1);

        Vector3 v2 = v1 + a1 * (0.5f * dt);
        Vector3 a2 = ComputeAcceleration(p, v2);

        Vector3 v3 = v1 + a2 * (0.5f * dt);
        Vector3 a3 = ComputeAcceleration(p, v3);

        Vector3 v4 = v1 + a3 * dt;
        Vector3 a4 = ComputeAcceleration(p, v4);

        p.Position = x1 + (v1 + v2 * 2.0f + v3 * 2.0f + v4) * (dt / 6.0f);
        p.Velocity = v1 + (a1 + a2 * 2.0f + a3 * 2.0f + a4) * (dt / 6.0f);
        p.ElapsedSec += dt;
        if (p.ElapsedSec >= p.Config.MaxLifetimeSec)
        {
            p.Active = false;
        }
    }

    private ProjectileResolutionKind SweptRaycastStep(
        PhysicsDirectSpaceState3D space,
        ActiveProjectileInstance p)
    {
        var query = PhysicsRayQueryParameters3D.Create(p.PrevPosition, p.Position, WorldCollisionMask);
        query.CollideWithAreas = true;
        query.CollideWithBodies = true;

        var hit = space.IntersectRay(query);
        if (hit.Count == 0)
        {
            return ProjectileResolutionKind.InFlight;
        }

        var hitPos = hit["position"].AsVector3();
        var hitNormal = hit["normal"].AsVector3().Normalized();
        var colliderObj = hit["collider"].AsGodotObject();
        var colliderNode = colliderObj as Node3D;

        if (colliderNode is not null && (ulong)colliderNode.GetInstanceId() == p.OwnerInstanceId)
        {
            return ProjectileResolutionKind.InFlight;
        }

        // Check blade-deflect Area3D or metadata flag
        bool isBladeDeflect = colliderNode is not null &&
                              colliderNode.HasMeta("is_deflect_window_active") &&
                              colliderNode.GetMeta("is_deflect_window_active").AsBool();
        if (isBladeDeflect && p.Config.CanBeBladeDeflected && colliderNode is not null)
        {
            Vector3 redirect = colliderNode.HasMeta("deflect_aim_dir")
                ? colliderNode.GetMeta("deflect_aim_dir").AsVector3().Normalized()
                : -p.Velocity.Normalized();
            float speed = Mathf.Max(p.Velocity.Length() * 1.15f, 24.0f);
            p.Position = hitPos + redirect * 0.14f;
            p.PrevPosition = hitPos;
            p.Velocity = redirect * speed;
            p.OwnerInstanceId = colliderNode.GetInstanceId();
            p.ElapsedSec = 0.0f;
            p.BounceCount++;
            OnProjectileDeflected?.Invoke(p, hitPos, redirect, p.OwnerInstanceId);
            return ProjectileResolutionKind.DeflectedByBlade;
        }

        // Grazing ricochet check
        Vector3 incomingDir = p.Velocity.Normalized();
        float cosGrazing = Mathf.Clamp(Mathf.Abs(incomingDir.Dot(hitNormal)), 0.0f, 1.0f);
        float grazingDeg = Mathf.RadToDeg(Mathf.Asin(cosGrazing));
        if (grazingDeg <= p.Config.RicochetMaxGrazingDeg && p.BounceCount < 2 && p.Velocity.Length() > 12.0f)
        {
            Vector3 reflected = incomingDir - hitNormal * (2.0f * incomingDir.Dot(hitNormal));
            p.Position = hitPos + hitNormal * 0.04f;
            p.PrevPosition = hitPos;
            p.Velocity = reflected * (p.Velocity.Length() * 0.62f);
            p.BounceCount++;
            return ProjectileResolutionKind.Ricocheted;
        }

        float armorThickness = colliderNode is not null && colliderNode.HasMeta("armor_thickness_m")
            ? (float)colliderNode.GetMeta("armor_thickness_m").AsDouble()
            : 0.0f;
        float zoneMult = colliderNode is not null && colliderNode.HasMeta("hit_zone_mult")
            ? (float)colliderNode.GetMeta("hit_zone_mult").AsDouble()
            : 1.0f;

        float effArmor = Mathf.Max(0.0f, armorThickness * (1.0f - p.Config.ArmorPenetration));
        float mitigation = 1.0f / (1.0f + effArmor * 14.0f);
        float speedRatio = Mathf.Clamp(p.Velocity.Length() / 35.0f, 0.35f, 1.45f);
        float damage = p.Config.BaseDamage * zoneMult * mitigation * speedRatio;
        float poiseDmg = p.Config.PoiseDamage * mitigation * speedRatio;

        p.Position = hitPos;
        p.Active = false;
        OnProjectileImpacted?.Invoke(p, colliderNode, hitPos, damage, poiseDmg);
        return ProjectileResolutionKind.Impacted;
    }

    private static void UpdateVisualTransform(ActiveProjectileInstance p)
    {
        if (p.VisualNode is null || !GodotObject.IsInstanceValid(p.VisualNode))
        {
            return;
        }
        p.VisualNode.GlobalPosition = p.Position;
        if (p.Velocity.LengthSquared() > 1e-4f)
        {
            p.VisualNode.LookAt(p.Position + p.Velocity.Normalized(), Vector3.Up);
        }
    }

    private void RecycleAt(int index)
    {
        var item = _active[index];
        if (item.VisualNode is not null && GodotObject.IsInstanceValid(item.VisualNode))
        {
            item.VisualNode.Visible = false;
        }
        _active.RemoveAt(index);
        _pool.Enqueue(item);
    }
}
