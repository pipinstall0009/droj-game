using System;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Godot;

namespace Droj.Game.Systems;

public sealed class SaveEnvelopeDto
{
    public int SchemaVersion { get; set; } = 3;
    public ulong WorldSeed { get; set; }
    public float PlayerHp { get; set; }
    public float BodyTemp { get; set; }
    public int Coins { get; set; }
    public string ChecksumSha256 { get; set; } = string.Empty;
}

/// <summary>
/// Атомарная система сохранений на System.Text.Json с проверкой целостности SHA-256.
/// </summary>
public static class SaveSystemCSharp
{
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = true,
    };

    public static Error SaveAtomic(string godotUserPath, SaveEnvelopeDto dto)
    {
        try
        {
            string osPath = ProjectSettings.GlobalizePath(godotUserPath);
            string? dir = Path.GetDirectoryName(osPath);
            if (!string.IsNullOrEmpty(dir))
            {
                Directory.CreateDirectory(dir);
            }

            dto.ChecksumSha256 = ComputeChecksum(dto);
            string json = JsonSerializer.Serialize(dto, JsonOptions);
            string tmpPath = osPath + ".tmp";
            File.WriteAllText(tmpPath, json, Encoding.UTF8);
            File.Move(tmpPath, osPath, overwrite: true);
            return Error.Ok;
        }
        catch (Exception ex)
        {
            GD.PushError($"[SaveSystemCSharp] Save failed: {ex.Message}");
            return Error.FileCantWrite;
        }
    }

    public static SaveEnvelopeDto? LoadVerified(string godotUserPath, out Error error)
    {
        try
        {
            string osPath = ProjectSettings.GlobalizePath(godotUserPath);
            if (!File.Exists(osPath))
            {
                error = Error.FileNotFound;
                return null;
            }

            string json = File.ReadAllText(osPath, Encoding.UTF8);
            var dto = JsonSerializer.Deserialize<SaveEnvelopeDto>(json, JsonOptions);
            if (dto == null || dto.ChecksumSha256 != ComputeChecksum(dto))
            {
                error = Error.InvalidData;
                return null;
            }

            error = Error.Ok;
            return dto;
        }
        catch (Exception ex)
        {
            GD.PushError($"[SaveSystemCSharp] Load failed: {ex.Message}");
            error = Error.FileCantRead;
            return null;
        }
    }

    private static string ComputeChecksum(SaveEnvelopeDto dto)
    {
        string canonical = $"{dto.SchemaVersion}|{dto.WorldSeed}|{dto.PlayerHp:F2}|{dto.BodyTemp:F2}|{dto.Coins}";
        byte[] hash = SHA256.HashData(Encoding.UTF8.GetBytes(canonical));
        return Convert.ToHexString(hash);
    }
}
