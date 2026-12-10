using System;
using Godot;

namespace Droj.Framework.Animation;

/// <summary>
/// Система Motion Warping: плавно корректирует траекторию выпада/рывка персонажа во время окна анимации,
/// чтобы атака точно достигала цели без телепортации.
/// </summary>
public sealed class MotionWarpingController
{
    public bool IsActive { get; private set; }
    private Vector3 _startPos;
    private Vector3 _targetPos;
    private float _durationSec;
    private float _elapsedSec;
    private float _stopDistance;

    public void BeginWarp(Vector3 currentPos, Vector3 targetPos, float durationSec, float stopDistance = 1.35f)
    {
        _startPos = currentPos;
        _durationSec = MathF.Max(durationSec, 0.05f);
        _elapsedSec = 0.0f;
        _stopDistance = MathF.Max(stopDistance, 0.2f);

        Vector3 toTarget = targetPos - currentPos;
        toTarget.Y = 0.0f;
        float dist = toTarget.Length();
        if (dist > _stopDistance)
        {
            _targetPos = currentPos + toTarget.Normalized() * MathF.Min(dist - _stopDistance, 4.5f);
        }
        else
        {
            _targetPos = currentPos;
        }
        IsActive = true;
    }

    public void CancelWarp()
    {
        IsActive = false;
    }

    public Vector3 StepWarp(float delta, Vector3 currentPos)
    {
        if (!IsActive) return Vector3.Zero;

        _elapsedSec += MathF.Max(delta, 0.0f);
        float t = Math.Clamp(_elapsedSec / _durationSec, 0.0f, 1.0f);
        // Кубическая кривая плавного ускорения/торможения (Smoothstep)
        float eased = t * t * (3.0f - 2.0f * t);
        Vector3 desired = _startPos.Lerp(_targetPos, eased);

        if (t >= 1.0f)
        {
            IsActive = false;
        }
        return desired - currentPos;
    }
}
