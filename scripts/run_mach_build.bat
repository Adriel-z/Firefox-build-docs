@echo off
setlocal

:: Set MozillaBuild path (no trailing spaces!)
set MOZILLABUILD=C:\mozilla-build

:: Build PATH carefully to avoid trailing spaces
set "PATH=C:\mozilla-build\bin;C:\mozilla-build\python3;%PATH%"

:: Set LLVM/clang-cl path
set "PATH=C:\Program Files\LLVM\bin;%PATH%"

:: Set VS path
set "PATH=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC\14.44.35207\bin\Hostx64\x64;%PATH%"

:: Add Rust/cbindgen
set "PATH=C:\Users\[USER]\.cargo\bin;%PATH%"

:: Set VS environment variables
set VCINSTALLDIR=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC
set VSINSTALLDIR=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools

:: Set Windows App SDK stub
set MOZ_WINDOWS_APP_SDK_DIR=c:\Users\[USER]\CodeBuddy\20260724142515\firefox-source\winappsdk_stub

:: Set Windows Rust crate dir
set MOZ_WINDOWS_RS_DIR=c:\Users\[USER]\CodeBuddy\20260724142515\windows-rs\windows-0.62.2

:: Change to Firefox source
cd /d "c:\Users\[USER]\CodeBuddy\20260724142515\firefox-source"

:: Verify mozmake exists
if not exist "%MOZILLABUILD%\bin\mozmake.exe" (
    echo ERROR: mozmake.exe not found at %MOZILLABUILD%\bin\mozmake.exe
    exit /b 1
)

:: Force re-configure to pick up moz.build changes, then build
python mach configure
if ERRORLEVEL 1 exit /b 1
python mach build
