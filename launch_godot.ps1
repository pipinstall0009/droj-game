#!/usr/bin/env pwsh
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::UTF8

$GODOT_PATH = "D:\Godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe"
$PROJECT_DIR = Split-Path -Parent $MyInvocation.MyCommand.Definition

if (-not (Test-Path $GODOT_PATH)) {
    Write-Error "Godot not found at $GODOT_PATH"
    exit 1
}

Write-Host "Запуск Дрожь (DROJ) на Godot 4.7..." -ForegroundColor Cyan
& $GODOT_PATH --path $PROJECT_DIR $args