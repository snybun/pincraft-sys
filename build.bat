@echo off
setlocal enabledelayedexpansion

echo ======================================================================
echo                     PinCraft Executable Builder
echo ======================================================================
echo.

:: 1. Locate JDK bin directory
set "JDK_BIN="

where jpackage >nul 2>&1
if %ERRORLEVEL% EQU 0 (
    for /f "delims=" %%I in ('where jpackage') do (
        set "JDK_BIN=%%~dpI"
        goto :found_jdk
    )
)

if defined JAVA_HOME (
    if exist "%JAVA_HOME%\bin\jpackage.exe" (
        set "JDK_BIN=%JAVA_HOME%\bin\"
        goto :found_jdk
    )
)

for /d %%D in ("%ProgramFiles%\Java\jdk*") do (
    if exist "%%D\bin\jpackage.exe" (
        set "JDK_BIN=%%D\bin\"
        goto :found_jdk
    )
)

for /d %%D in ("%ProgramFiles(x86)%\Java\jdk*") do (
    if exist "%%D\bin\jpackage.exe" (
        set "JDK_BIN=%%D\bin\"
        goto :found_jdk
    )
)

if exist "C:\Program Files\Java\jdk-26.0.1\bin\jpackage.exe" (
    set "JDK_BIN=C:\Program Files\Java\jdk-26.0.1\bin\"
    goto :found_jdk
)

echo [ERROR] Could not find JDK with jpackage.exe. Please install JDK 17+ and set JAVA_HOME.
exit /b 1

:found_jdk
echo [INFO] Using JDK at: %JDK_BIN%

:: 2. Clean and create directories
echo [INFO] Preparing directories...
if not exist "out\build" mkdir "out\build"
if not exist "out\jar-staging" mkdir "out\jar-staging"
if not exist "out\package-input" mkdir "out\package-input"
if not exist "dist" mkdir "dist"
if not exist "resources" mkdir "resources"

:: 3. Compile sources
echo [INFO] Compiling Java sources...
"%JDK_BIN%javac.exe" -cp "lib/*" -d out\build @.sources.list
if %ERRORLEVEL% NEQ 0 (
    echo [ERROR] Compilation failed.
    exit /b %ERRORLEVEL%
)

:: Copy resources into build
if exist "resources\icon.png" (
    copy /y "resources\icon.png" "out\build\icon.png" >nul
)

:: 4. Assemble Fat JAR
echo [INFO] Building standalone runnable JAR...
if exist "out\jar-staging" rmdir /s /q "out\jar-staging"
mkdir "out\jar-staging"
xcopy /e /y /q "out\build\*" "out\jar-staging\" >nul

cd out\jar-staging
if exist "..\..\lib\sqlite-jdbc-3.51.0.0.jar" (
    "%JDK_BIN%jar.exe" -xf ..\..\lib\sqlite-jdbc-3.51.0.0.jar
)
cd ..\..

"%JDK_BIN%jar.exe" --create --file pincraft.jar --main-class com.pinbuttonmaker.Main -C out\jar-staging .
copy /y pincraft.jar dist\pincraft.jar >nul
copy /y pincraft.jar out\package-input\pincraft.jar >nul

echo [SUCCESS] pincraft.jar generated successfully.

:: 5. Build native Windows Executable (.exe) package with jpackage
echo [INFO] Building native Windows executable with embedded JRE (jpackage)...
if exist "dist\PinCraft" rmdir /s /q "dist\PinCraft"

set "ICON_ARG="
if exist "resources\icon.ico" (
    set ICON_ARG=--icon "resources\icon.ico"
)

"%JDK_BIN%jpackage.exe" --type app-image --dest dist --name PinCraft --input out\package-input --main-jar pincraft.jar --main-class com.pinbuttonmaker.Main %ICON_ARG%
if %ERRORLEVEL% NEQ 0 (
    echo [ERROR] jpackage failed to generate Windows executable.
    exit /b %ERRORLEVEL%
)

echo.
echo ======================================================================
echo                      BUILD COMPLETED SUCCESSFULLY!
echo ======================================================================
echo.
echo Standalone Windows Executable:
echo   dist\PinCraft\PinCraft.exe  (includes embedded JRE, no Java install needed)
echo.
echo Standalone Runnable JAR:
echo   pincraft.jar / dist\pincraft.jar  (run with: java -jar pincraft.jar)
echo.
exit /b 0
