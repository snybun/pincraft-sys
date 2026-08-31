<#
.SYNOPSIS
    Build script for PinCraft to compile, assemble fat JAR, and produce standalone PinCraft.exe package.
#>

$ErrorActionPreference = "Stop"

Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host "                    PinCraft Executable Builder                       " -ForegroundColor Cyan
Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host ""

# 1. Locate JDK bin directory
$jdkBin = $null
$jpackageCmd = Get-Command jpackage -ErrorAction SilentlyContinue
if ($jpackageCmd) {
    $jdkBin = Split-Path -Parent $jpackageCmd.Source
} elseif ($env:JAVA_HOME -and (Test-Path "$env:JAVA_HOME\bin\jpackage.exe")) {
    $jdkBin = "$env:JAVA_HOME\bin"
} else {
    $candidates = @(
        Get-ChildItem "C:\Program Files\Java\jdk*" -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName
        Get-ChildItem "C:\Program Files (x86)\Java\jdk*" -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName
    )
    foreach ($cand in $candidates) {
        if (Test-Path "$cand\bin\jpackage.exe") {
            $jdkBin = "$cand\bin"
            break
        }
    }
}

if (-not $jdkBin -or -not (Test-Path "$jdkBin\jpackage.exe")) {
    Write-Error "Could not find JDK with jpackage.exe. Please install JDK 17+ or set JAVA_HOME."
    exit 1
}

Write-Host "[INFO] Using JDK at: $jdkBin" -ForegroundColor Green

# 2. Prepare directories
Write-Host "[INFO] Preparing directories..." -ForegroundColor Yellow
New-Item -ItemType Directory -Force -Path "out\build" | Out-Null
New-Item -ItemType Directory -Force -Path "out\package-input" | Out-Null
New-Item -ItemType Directory -Force -Path "dist" | Out-Null

# 3. Compile sources
Write-Host "[INFO] Compiling Java sources..." -ForegroundColor Yellow
& "$jdkBin\javac.exe" -cp "lib/*" -d out\build "@.sources.list"

# Copy resources into build directory for JAR embedding
if (Test-Path "resources\icon.png") {
    Copy-Item "resources\icon.png" "out\build\icon.png" -Force
}

# 4. Assemble Fat JAR
Write-Host "[INFO] Assembling standalone runnable JAR..." -ForegroundColor Yellow
if (Test-Path "out\jar-staging") {
    Remove-Item -Recurse -Force "out\jar-staging"
}
New-Item -ItemType Directory -Force -Path "out\jar-staging" | Out-Null
Copy-Item -Recurse -Force "out\build\*" "out\jar-staging\"

$currDir = Get-Location
try {
    Set-Location "out\jar-staging"
    if (Test-Path "..\..\lib\sqlite-jdbc-3.51.0.0.jar") {
        & "$jdkBin\jar.exe" -xf "..\..\lib\sqlite-jdbc-3.51.0.0.jar"
    }
} finally {
    Set-Location $currDir
}

& "$jdkBin\jar.exe" --create --file out\package-input\pincraft.jar --main-class com.pinbuttonmaker.Main -C out\jar-staging .
Copy-Item out\package-input\pincraft.jar dist\pincraft.jar -Force
try {
    Copy-Item out\package-input\pincraft.jar pincraft.jar -Force
} catch {
    Write-Host "[NOTE] pincraft.jar in root is currently locked by a running process, updated in out/package-input and dist/." -ForegroundColor Gray
}

Write-Host "[SUCCESS] Standalone runnable JAR created." -ForegroundColor Green

# 5. Build native Windows Executable (.exe) with jpackage
Write-Host "[INFO] Building native Windows executable with embedded JRE (jpackage)..." -ForegroundColor Yellow
if (Test-Path "dist\PinCraft") {
    Remove-Item -Recurse -Force "dist\PinCraft"
}

$jpackageArgs = @(
    "--type", "app-image",
    "--dest", "dist",
    "--name", "PinCraft",
    "--input", "out\package-input",
    "--main-jar", "pincraft.jar",
    "--main-class", "com.pinbuttonmaker.Main"
)

if (Test-Path "resources\icon.ico") {
    $jpackageArgs += @("--icon", "resources\icon.ico")
}

& "$jdkBin\jpackage.exe" @jpackageArgs

Write-Host ""
Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host "                     BUILD COMPLETED SUCCESSFULLY!                    " -ForegroundColor Green
Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Standalone Windows Executable:" -ForegroundColor White
Write-Host "  dist\PinCraft\PinCraft.exe  (Self-contained with embedded JRE)" -ForegroundColor Yellow
Write-Host ""
Write-Host "Standalone Runnable JAR:" -ForegroundColor White
Write-Host "  pincraft.jar / dist\pincraft.jar  (run: java -jar pincraft.jar)" -ForegroundColor Yellow
Write-Host ""
