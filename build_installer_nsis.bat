@echo off
setlocal enabledelayedexpansion

echo ============================================================
echo Firefox NSIS Installer Build Script
echo ============================================================

rem --- Set up VS Build Tools environment ---
echo [1/6] Setting up Visual Studio Build Tools environment...
call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvarsall.bat" x64
if %ERRORLEVEL% neq 0 (
    echo ERROR: Failed to set up VS environment
    exit /b 1
)
echo VS environment ready.

rem --- Set up PATH ---
set "PATH=C:\Program Files (x86)\NSIS\Bin;C:\Program Files\LLVM\bin;C:\msys64\usr\bin;%USERPROFILE%\.cargo\bin;C:\Program Files\Eclipse Adoptium\jdk-21.0.11.10-hotspot\bin;C:\Users\[USER]\AppData\Local\Programs\Python\Python312;C:\Windows\system32;C:\Windows;C:\Windows\System32\Wbem;%PATH%"

rem --- Set up paths ---
set "OBJDIR=C:\Users\[USER]\CodeBuddy\20260724142515\firefox-source\obj-firefox"
set "INSTDIR=%OBJDIR%\browser\installer\windows"
set "SRCDIR=C:\Users\[USER]\CodeBuddy\20260724142515\firefox-source"
set "WORKSPACE=C:\Users\[USER]\CodeBuddy\20260724142515"
set "MOZILLABUILD=C:\mozilla-build"

if not exist "%INSTDIR%" (
    echo ERROR: Installer directory not found at %INSTDIR%
    exit /b 1
)

cd /d "%INSTDIR%"
echo Working directory: %cd%

rem --- Step 1: Build helper.exe (uninstaller) ---
echo.
echo [2/6] Building helper.exe (uninstaller)...
"%MOZILLABUILD%\bin\mozmake.exe" -j2 uninstaller 2>&1
if %ERRORLEVEL% neq 0 (
    echo ERROR: Failed to build helper.exe (%ERRORLEVEL%)
    if exist "%INSTDIR%\instgen" (
        echo instgen/ exists
        dir "%INSTDIR%\instgen"
    )
    exit /b 1
)
echo helper.exe built successfully!

rem --- Step 2: Build setup.exe (full installer) ---
echo.
echo [3/6] Building setup.exe (full installer)...
"%MOZILLABUILD%\bin\mozmake.exe" -j2 instgen\setup.exe 2>&1
if %ERRORLEVEL% neq 0 (
    echo WARNING: make instgen\setup.exe returned %ERRORLEVEL%
)
if exist "%INSTDIR%\instgen\setup.exe" (
    echo setup.exe built successfully!
) else (
    echo ERROR: setup.exe was not created!
    if exist "%INSTDIR%\instgen" (
        dir "%INSTDIR%\instgen\*.exe" 2>nul
    )
    exit /b 1
)

echo.
echo ============================================================
echo Installer components built successfully!
echo ============================================================
echo Files in instgen:
dir "%INSTDIR%\instgen\*.exe"
echo.

rem --- Step 3: Repackage into final installer ---
echo [4/6] Repackaging into final installer...
set "ZIP_FILE=%WORKSPACE%\build-docs\Firefox-154.0b3-win64.zip"
set "TAG_FILE=%SRCDIR%\browser\installer\windows\app.tag"
set "SFX_STUB=%SRCDIR%\other-licenses\7zstub\firefox\7zSD.Win32.sfx"
set "OUTPUT=%WORKSPACE%\build-docs\Firefox-154.0b3-win64-Setup.exe"

if not exist "%ZIP_FILE%" (
    echo ERROR: ZIP file not found at %ZIP_FILE%
    exit /b 1
)
if not exist "%SFX_STUB%" (
    echo ERROR: SFX stub not found at %SFX_STUB%
    exit /b 1
)

echo Using:
echo   ZIP: %ZIP_FILE%
echo   SETUP: %INSTDIR%\instgen\setup.exe
echo   TAG: %TAG_FILE%
echo   SFX: %SFX_STUB%
echo   OUTPUT: %OUTPUT%
echo.

cd /d "%SRCDIR%"
python mach repackage installer ^
    -o "%OUTPUT%" ^
    --package "%ZIP_FILE%" ^
    --tag "%TAG_FILE%" ^
    --setupexe "%INSTDIR%\instgen\setup.exe" ^
    --sfx-stub "%SFX_STUB%" ^
    2>&1

if %ERRORLEVEL% neq 0 (
    echo ERROR: Repackage failed (%ERRORLEVEL%)
    exit /b 1
)

echo.
echo ============================================================
echo SUCCESS! Installer created at:
echo   %OUTPUT%
echo ============================================================
dir "%OUTPUT%"

endlocal
