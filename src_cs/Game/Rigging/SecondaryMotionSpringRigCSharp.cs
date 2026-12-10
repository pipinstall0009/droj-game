#nullable enable
using System.Collections.Generic;
using Godot;

namespace Droj.Game.Rigging;

public sealed class VerletSpringBone
{
    public int BoneIndex { get; init; }
    public Vector3 WorldPos { get; set; }
    public Vector3 PrevWorldPos { get; set; }
    public float RestLength { get; set; }
    public float Stiffness { get; set; } = 0.80f;
    public float Damping { get; set; } = 0.92f;
    public float GravityScale { get; set; } = 1.0f;
    public bool Pinned { get; set; }
}

public readonly record struct BodyCapsuleCollider(
    string BoneA,
    string BoneB,
    float Radius);

/// <summary>
/// Secondary motion Verlet spring-bone simulator for AAA cloaks, hair, armor tassets,
/// and weapon scabbards with capsule body collision pushout.
/// </summary>
public partial class SecondaryMotionSpringRigCSharp : SkeletonModifier3D
{
    [Export] public float GravityMps2 { get; set; } = 9.81f;
    [Export] public Vector3 WindAcceleration { get; set; } = new(0.6f, 0.0f, 0.2f);
    [Export] public int ConstraintIterations { get; set; } = 3;

    private readonly List<List<VerletSpringBone>> _chains = new();
    private readonly List<BodyCapsuleCollider> _colliders = new();
    public RigLodTier CurrentLod { get; set; } = RigLodTier.FullAaaRig;

    public void RegisterChain(Skeleton3D skeleton, string[] boneNames, float stiffness = 0.80f, float damping = 0.92f)
    {
        if (boneNames.Length < 2)
        {
            return;
        }
        var chain = new List<VerletSpringBone>(boneNames.Length);
        Transform3D skelGlobal = skeleton.GlobalTransform;
        Vector3 prevPos = Vector3.Zero;

        for (int i = 0; i < boneNames.Length; ++i)
        {
            int idx = skeleton.FindBone(boneNames[i]);
            if (idx < 0)
            {
                return;
            }
            Vector3 worldPos = (skelGlobal * skeleton.GetBoneGlobalPose(idx)).Origin;
            float rest = i == 0 ? 0.0f : Mathf.Max(0.04f, worldPos.DistanceTo(prevPos));
            chain.Add(new VerletSpringBone
            {
                BoneIndex = idx,
                WorldPos = worldPos,
                PrevWorldPos = worldPos,
                RestLength = rest,
                Stiffness = stiffness,
                Damping = damping,
                Pinned = i == 0
            });
            prevPos = worldPos;
        }
        _chains.Add(chain);
    }

    public void AddBodyCapsuleCollider(string boneA, string boneB, float radius)
    {
        _colliders.Add(new BodyCapsuleCollider(boneA, boneB, radius));
    }

    public override void _ProcessModificationWithDelta(double delta)
    {
        var skeleton = GetSkeleton();
        if (skeleton is null || CurrentLod != RigLodTier.FullAaaRig || _chains.Count == 0)
        {
            return;
        }

        float dt = Mathf.Clamp((float)delta, 0.0005f, 0.0333f);
        float dtSq = dt * dt;
        Transform3D skelGlobal = skeleton.GlobalTransform;

        var resolvedCapsules = new List<(Vector3 A, Vector3 B, float R)>(_colliders.Count);
        foreach (var c in _colliders)
        {
            int ia = skeleton.FindBone(c.BoneA);
            int ib = skeleton.FindBone(c.BoneB);
            if (ia >= 0 && ib >= 0)
            {
                Vector3 wa = (skelGlobal * skeleton.GetBoneGlobalPose(ia)).Origin;
                Vector3 wb = (skelGlobal * skeleton.GetBoneGlobalPose(ib)).Origin;
                resolvedCapsules.Add((wa, wb, c.Radius));
            }
        }

        foreach (var chain in _chains)
        {
            var root = chain[0];
            Vector3 rootGlobal = (skelGlobal * skeleton.GetBoneGlobalPose(root.BoneIndex)).Origin;
            root.WorldPos = rootGlobal;
            root.PrevWorldPos = rootGlobal;

            for (int i = 1; i < chain.Count; ++i)
            {
                var node = chain[i];
                Vector3 vel = (node.WorldPos - node.PrevWorldPos) * node.Damping;
                node.PrevWorldPos = node.WorldPos;
                Vector3 accel = WindAcceleration + new Vector3(0.0f, -GravityMps2 * node.GravityScale, 0.0f);
                node.WorldPos += vel + accel * dtSq;
            }

            for (int iter = 0; iter < ConstraintIterations; ++iter)
            {
                for (int i = 1; i < chain.Count; ++i)
                {
                    var parent = chain[i - 1];
                    var child = chain[i];
                    Vector3 d = child.WorldPos - parent.WorldPos;
                    float len = d.Length();
                    if (len > 1e-5f)
                    {
                        float diff = (len - child.RestLength) / len;
                        Vector3 corr = d * (diff * child.Stiffness);
                        if (parent.Pinned)
                        {
                            child.WorldPos -= corr;
                        }
                        else
                        {
                            parent.WorldPos += corr * 0.25f;
                            child.WorldPos -= corr * 0.75f;
                        }
                    }

                    foreach (var cap in resolvedCapsules)
                    {
                        Vector3 ab = cap.B - cap.A;
                        float abSq = ab.LengthSquared();
                        float t = abSq > 1e-6f ? Mathf.Clamp((child.WorldPos - cap.A).Dot(ab) / abSq, 0.0f, 1.0f) : 0.0f;
                        Vector3 closest = cap.A + ab * t;
                        Vector3 push = child.WorldPos - closest;
                        float dist = push.Length();
                        if (dist < cap.R)
                        {
                            Vector3 dir = dist > 1e-5f ? push / dist : Vector3.Up;
                            child.WorldPos = closest + dir * cap.R;
                        }
                    }
                }
            }

            ApplyChainToSkeleton(skeleton, skelGlobal, chain);
        }
    }

    private void ApplyChainToSkeleton(Skeleton3D skeleton, Transform3D skelGlobal, List<VerletSpringBone> chain)
    {
        Transform3D invSkel = skelGlobal.AffineInverse();
        for (int i = 0; i < chain.Count - 1; ++i)
        {
            var curr = chain[i];
            var next = chain[i + 1];
            Vector3 currLocal = invSkel * curr.WorldPos;
            Vector3 nextLocal = invSkel * next.WorldPos;
            Vector3 dir = (nextLocal - currLocal).Normalized();
            if (dir.LengthSquared() < 1e-5f)
            {
                continue;
            }
            Basis targetBasis = Basis.LookingAt(dir, Vector3.Up);
            Transform3D globalPose = skeleton.GetBoneGlobalPose(curr.BoneIndex);
            globalPose.Basis = globalPose.Basis.Slerp(targetBasis, Influence);
            skeleton.SetBoneGlobalPose(curr.BoneIndex, globalPose);
        }
    }
}
