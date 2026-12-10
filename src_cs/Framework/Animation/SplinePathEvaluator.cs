using System;
using System.Collections.Generic;
using Godot;

namespace Droj.Framework.Animation;

/// <summary>
/// Высокоточный оценщик 3D-сплайнов (Catmull-Rom и Cubic Hermite) с таблицей дуговых длин (LUT)
/// для равномерного движения кинематографических камер, траекторий полёта босса и снарядов.
/// </summary>
public sealed class SplinePathEvaluator
{
    public readonly struct SplineSample
    {
        public Vector3 Position { get; }
        public Vector3 Tangent { get; }
        public Vector3 Normal { get; }
        public Vector3 Binormal { get; }
        public float Distance { get; }

        public SplineSample(Vector3 position, Vector3 tangent, Vector3 normal, Vector3 binormal, float distance)
        {
            Position = position;
            Tangent = tangent;
            Normal = normal;
            Binormal = binormal;
            Distance = distance;
        }

        public Basis ToBasis() => new(Binormal, Normal, -Tangent);
        public Transform3D ToTransform() => new(ToBasis(), Position);
    }

    private readonly List<Vector3> _controlPoints = new();
    private readonly List<float> _arcLengths = new();
    private readonly List<float> _normalizedParams = new();
    private bool _closedLoop;
    private float _tension = 0.5f;
    private float _totalLength;
    private int _lutSamplesPerSegment = 24;

    public float TotalLength => _totalLength;
    public int ControlPointCount => _controlPoints.Count;
    public bool IsClosedLoop => _closedLoop;

    public SplinePathEvaluator(bool closedLoop = false, float tension = 0.5f, int lutSamplesPerSegment = 24)
    {
        _closedLoop = closedLoop;
        _tension = Mathf.Clamp(tension, 0.0f, 1.0f);
        _lutSamplesPerSegment = Math.Max(4, lutSamplesPerSegment);
    }

    public void SetControlPoints(IEnumerable<Vector3> points, bool closedLoop = false, float tension = 0.5f)
    {
        _controlPoints.Clear();
        _controlPoints.AddRange(points);
        _closedLoop = closedLoop;
        _tension = Mathf.Clamp(tension, 0.0f, 1.0f);
        RebuildArcLengthLut();
    }

    public void AddControlPoint(Vector3 point)
    {
        _controlPoints.Add(point);
        if (_controlPoints.Count >= 2)
        {
            RebuildArcLengthLut();
        }
    }

    public Vector3 EvaluatePosition(float t)
    {
        if (_controlPoints.Count == 0) return Vector3.Zero;
        if (_controlPoints.Count == 1) return _controlPoints[0];

        GetSegmentAndLocalT(t, out int seg, out float localT);
        GetFourControlPoints(seg, out Vector3 p0, out Vector3 p1, out Vector3 p2, out Vector3 p3);
        return EvaluateCatmullRom(p0, p1, p2, p3, localT, _tension);
    }

    public Vector3 EvaluateTangent(float t)
    {
        if (_controlPoints.Count < 2) return Vector3.Forward;

        GetSegmentAndLocalT(t, out int seg, out float localT);
        GetFourControlPoints(seg, out Vector3 p0, out Vector3 p1, out Vector3 p2, out Vector3 p3);
        Vector3 derivative = EvaluateCatmullRomDerivative(p0, p1, p2, p3, localT, _tension);
        return derivative.LengthSquared() > 1e-8f ? derivative.Normalized() : Vector3.Forward;
    }

    public SplineSample EvaluateByDistance(float distance, Vector3? upReference = null)
    {
        if (_controlPoints.Count < 2 || _totalLength <= 1e-6f)
        {
            Vector3 p = _controlPoints.Count > 0 ? _controlPoints[0] : Vector3.Zero;
            return new SplineSample(p, Vector3.Forward, Vector3.Up, Vector3.Right, 0.0f);
        }

        float clampedDist = _closedLoop
            ? Mathf.PosMod(distance, _totalLength)
            : Mathf.Clamp(distance, 0.0f, _totalLength);

        float t = DistanceToParam(clampedDist);
        return EvaluateSampleAtParam(t, clampedDist, upReference ?? Vector3.Up);
    }

    public SplineSample EvaluateSampleAtParam(float t, float? precomputedDist = null, Vector3? upReference = null)
    {
        Vector3 pos = EvaluatePosition(t);
        Vector3 tangent = EvaluateTangent(t);
        Vector3 up = (upReference ?? Vector3.Up).Normalized();

        if (Mathf.Abs(tangent.Dot(up)) > 0.985f)
        {
            up = Vector3.Right;
        }

        Vector3 binormal = tangent.Cross(up).Normalized();
        Vector3 normal = binormal.Cross(tangent).Normalized();
        float dist = precomputedDist ?? (Mathf.Clamp(t, 0.0f, 1.0f) * _totalLength);

        return new SplineSample(pos, tangent, normal, binormal, dist);
    }

    public Vector3[] BakePolyline(int stepCount)
    {
        int count = Math.Max(2, stepCount);
        var result = new Vector3[count];
        for (int i = 0; i < count; i++)
        {
            float dist = ((float)i / (count - 1)) * _totalLength;
            result[i] = EvaluateByDistance(dist).Position;
        }
        return result;
    }

    private void RebuildArcLengthLut()
    {
        _arcLengths.Clear();
        _normalizedParams.Clear();
        _totalLength = 0.0f;

        int segCount = GetSegmentCount();
        if (segCount <= 0) return;

        int totalSteps = segCount * _lutSamplesPerSegment;
        Vector3 prev = EvaluatePosition(0.0f);
        _arcLengths.Add(0.0f);
        _normalizedParams.Add(0.0f);

        for (int i = 1; i <= totalSteps; i++)
        {
            float t = (float)i / totalSteps;
            Vector3 curr = EvaluatePosition(t);
            _totalLength += prev.DistanceTo(curr);
            _arcLengths.Add(_totalLength);
            _normalizedParams.Add(t);
            prev = curr;
        }
    }

    private float DistanceToParam(float targetDistance)
    {
        if (_arcLengths.Count < 2 || _totalLength <= 1e-6f) return 0.0f;

        int low = 0;
        int high = _arcLengths.Count - 1;
        while (low < high - 1)
        {
            int mid = (low + high) >> 1;
            if (_arcLengths[mid] < targetDistance) low = mid;
            else high = mid;
        }

        float d0 = _arcLengths[low];
        float d1 = _arcLengths[high];
        float span = d1 - d0;
        float alpha = span > 1e-6f ? (targetDistance - d0) / span : 0.0f;
        return Mathf.Lerp(_normalizedParams[low], _normalizedParams[high], alpha);
    }

    private int GetSegmentCount()
    {
        if (_controlPoints.Count < 2) return 0;
        return _closedLoop ? _controlPoints.Count : _controlPoints.Count - 1;
    }

    private void GetSegmentAndLocalT(float globalT, out int segIndex, out float localT)
    {
        int segCount = GetSegmentCount();
        float clamped = _closedLoop ? Mathf.PosMod(globalT, 1.0f) : Mathf.Clamp(globalT, 0.0f, 1.0f);
        float scaled = clamped * segCount;
        segIndex = Math.Min((int)MathF.Floor(scaled), segCount - 1);
        localT = scaled - segIndex;
    }

    private void GetFourControlPoints(int seg, out Vector3 p0, out Vector3 p1, out Vector3 p2, out Vector3 p3)
    {
        int n = _controlPoints.Count;
        if (_closedLoop)
        {
            p0 = _controlPoints[(seg - 1 + n) % n];
            p1 = _controlPoints[seg % n];
            p2 = _controlPoints[(seg + 1) % n];
            p3 = _controlPoints[(seg + 2) % n];
        }
        else
        {
            p1 = _controlPoints[seg];
            p2 = _controlPoints[Math.Min(seg + 1, n - 1)];
            p0 = seg > 0 ? _controlPoints[seg - 1] : p1 + (p1 - p2);
            p3 = seg + 2 < n ? _controlPoints[seg + 2] : p2 + (p2 - p1);
        }
    }

    private static Vector3 EvaluateCatmullRom(Vector3 p0, Vector3 p1, Vector3 p2, Vector3 p3, float t, float tension)
    {
        float t2 = t * t;
        float t3 = t2 * t;
        Vector3 m1 = (p2 - p0) * tension;
        Vector3 m2 = (p3 - p1) * tension;

        float h00 = 2.0f * t3 - 3.0f * t2 + 1.0f;
        float h10 = t3 - 2.0f * t2 + t;
        float h01 = -2.0f * t3 + 3.0f * t2;
        float h11 = t3 - t2;

        return p1 * h00 + m1 * h10 + p2 * h01 + m2 * h11;
    }

    private static Vector3 EvaluateCatmullRomDerivative(Vector3 p0, Vector3 p1, Vector3 p2, Vector3 p3, float t, float tension)
    {
        float t2 = t * t;
        Vector3 m1 = (p2 - p0) * tension;
        Vector3 m2 = (p3 - p1) * tension;

        float dh00 = 6.0f * t2 - 6.0f * t;
        float dh10 = 3.0f * t2 - 4.0f * t + 1.0f;
        float dh01 = -6.0f * t2 + 6.0f * t;
        float dh11 = 3.0f * t2 - 2.0f * t;

        return p1 * dh00 + m1 * dh10 + p2 * dh01 + m2 * dh11;
    }
}
