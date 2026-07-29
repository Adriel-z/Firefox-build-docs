@echo off
setlocal enabledelayedexpansion

set "MOZILLABUILD=C:\mozilla-build"
set "PYTHONHOME=!MOZILLABUILD!\python3"

set "BUILD_PATH=C:\Program Files (x86)\NSIS\Bin;!PYTHONHOME!;!MOZILLABUILD!\msys2\usr\bin;!MOZILLABUILD!\bin;C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC\14.44.35207\bin\Hostx64\x64;C:\Program Files\LLVM\bin;%USERPROFILE%\.cargo\bin;%PATH%"

set "MOZ_WINDOWS_APP_SDK_DIR=c:\Users\[USER]\CodeBuddy\20260724142515\firefox-source\winappsdk_stub"
set "MOZ_WINDOWS_RS_DIR=c:\Users\[USER]\CodeBuddy\20260724142515\windows-rs\windows-0.62.2"

cd /d c:\Users\[USER]\CodeBuddy\20260724142515\firefox-source
set "PATH=!BUILD_PATH!"
set "OBJ=c:\Users\[USER]\CodeBuddy\20260724142515\obj-firefox"
set "SRC=c:\Users\[USER]\CodeBuddy\20260724142515\firefox-source"

REM Run configure
echo Running configure...
!PYTHONHOME!\python.exe mach configure > "c:\Users\[USER]\CodeBuddy\20260724142515\build-docs\logs\nsis_configure_final2_log.txt" 2>&1
if !ERRORLEVEL! NEQ 0 ( type "c:\Users\[USER]\CodeBuddy\20260724142515\build-docs\logs\nsis_configure_final2_log.txt" & goto :end )
echo Configure OK.

REM Manually create the installer directories  
echo Creating browser/installer directories...
if not exist "!OBJ!\browser\installer\windows" mkdir "!OBJ!\browser\installer\windows"
echo Directories created.

REM Run build-backend to generate Makefiles
echo Running build-backend...
!PYTHONHOME!\python.exe mach build-backend > "c:\Users\[USER]\CodeBuddy\20260724142515\build-docs\logs\final_backend2_log.txt" 2>&1
if !ERRORLEVEL! NEQ 0 ( type "c:\Users\[USER]\CodeBuddy\20260724142515\build-docs\logs\final_backend2_log.txt" & goto :end )
echo Build-backend OK.

echo.
echo === Checking for Makefiles ===
if exist "!OBJ!\browser\installer\windows\Makefile" (
    echo Windows Makefile EXISTS!
) else if exist "!OBJ!\browser\installer" (
    echo installer dir exists but no windows Makefile
    dir /a /b "!OBJ!\browser\installer\" 2>nul
    dir /a /b "!OBJ!\browser\installer\windows\" 2>nul
) else (
    echo installer dir still does not exist
)

:end
endlocal
