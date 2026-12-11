@echo off
chcp 65001 >nul
set GODOT_PATH=D:\Godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe
set PROJECT_DIR=%~dp0

if not exist "%GODOT_PATH%" (
    echo Godot not found at %GODOT_PATH%
    pause
    exit /b 1
)

echo Запуск Дрожь (DROJ) на Godot 4.7...
"%GODOT_PATH%" --path "%PROJECT_DIR%" %*