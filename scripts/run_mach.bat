@echo off
setlocal

:: Set MozillaBuild path
set MOZILLABUILD=C:\mozilla-build
set PATH=C:\mozilla-build\msys2\usr\bin;C:\mozilla-build\bin;C:\mozilla-build\python3;%PATH%

:: Set LLVM/clang-cl path
set PATH=C:\Program Files\LLVM\bin;%PATH%

:: Set VS path
set PATH=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC\14.44.35207\bin\Hostx64\x64;%PATH%

:: Add Rust/cbindgen (NASM is in MozillaBuild)
set PATH=C:\Users\[USER]\.cargo\bin;%PATH%

:: Set VS environment variables
set VCINSTALLDIR=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC
set VSINSTALLDIR=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools

:: Set Windows App SDK stub (avoids configure error)
set MOZ_WINDOWS_APP_SDK_DIR=c:\Users\[USER]\CodeBuddy\20260724142515\firefox-source\winappsdk_stub

:: Set Windows Rust crate dir (downloaded via cargo download)
set MOZ_WINDOWS_RS_DIR=c:\Users\[USER]\CodeBuddy\20260724142515\windows-rs\windows-0.62.2

:: Change to Firefox source
cd /d "c:\Users\[USER]\CodeBuddy\20260724142515\firefox-source"

:: Check what we have
echo Checking environment:
where python
python --version
echo.
where clang-cl
clang-cl --version
echo.

:: Run mach configure
python mach configure
if %ERRORLEVEL% NEQ 0 (
    echo mach configure failed with code %ERRORLEVEL%
    exit /b %ERRORLEVEL%
)

:: Run mach build
python mach build
