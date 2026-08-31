@echo off
if exist "dist\PinCraft\PinCraft.exe" (
    start "" "dist\PinCraft\PinCraft.exe"
    exit /b 0
)

if exist "pincraft.jar" (
    start "" javaw -jar pincraft.jar
    exit /b 0
)

echo [INFO] Executable not found. Running build first...
call build.bat
if exist "dist\PinCraft\PinCraft.exe" (
    start "" "dist\PinCraft\PinCraft.exe"
)
