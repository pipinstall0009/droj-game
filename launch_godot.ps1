#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Запуск проекта «Дрожь» (DROJ) в Godot 4.7 mono.
.DESCRIPTION
    Ищет бинарник Godot автоматически: сначала по маске в D:\Godot,
    затем в PATH. Путь можно задать явно через -GodotPath.
.EXAMPLE
    .\launch_godot.ps1
    .\launch_godot.ps1 -GodotPath "D:\Godot\godot.exe" -ExtraArgs "--headless --quit"
#>
param(
    [string]$GodotPath = "",
    [string]$ExtraArgs = ""
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::UTF8

$PROJECT_DIR = $PSScriptRoot

if (-not $GodotPath) {
    $found = Get-ChildItem "D:\Godot\Godot_v4.7.*_mono_win64\*.exe" -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($found) {
        $GodotPath = $found.FullName
    } else {
        $GodotPath = (Get-Command godot -ErrorAction SilentlyContinue).Source
    }
}

if (-not $GodotPath -or -not (Test-Path $GodotPath)) {
    Write-Error "Не найден Godot. Укажите путь: .\launch_godot.ps1 -GodotPath `"C:\path	o\godot.exe`""
    exit 1
}

Write-Host "Запуск Дрожь (DROJ) на Godot 4.7: $GodotPath" -ForegroundColor Cyan

$godot_args = @("--path", $PROJECT_DIR)
if ($ExtraArgs) {
    $godot_args += ($ExtraArgs -split "\s+" | Where-Object { $_ -ne "" })
}
& $GodotPath @godot_args
exit $LASTEXITCODE