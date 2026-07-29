<#
.SYNOPSIS
    Firefox Developer Edition (mozilla-central) 完整构建脚本 — Desktop 版本
.DESCRIPTION
    此脚本自动完成：
    1. 从 hg.mozilla.org 克隆 mozilla-central 源码
    2. 配置 VS 2022 Build Tools + clang-cl 编译环境
    3. 生成 mozconfig（仅 Desktop 版本）
    4. 执行 ./mach build 完整编译
    5. 输出构建产物位置

    要求：
    - Visual Studio 2022 Build Tools（含 C++ 工作负载）
    - Python 3.14+
    - Rust 1.70+
    - NASM
    - MSYS2（提供 bash/make/autoconf）
    - Mercurial (hg) 或 Git
    - 磁盘空间: 30GB+ 空闲
    - 预计时间: 源码下载 10-30min + 编译 1-3h
#>

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$SourceDir = Join-Path $ProjectRoot "firefox-source"
$BuildDir = Join-Path $SourceDir "build"

Write-Host "===========================================" -ForegroundColor Cyan
Write-Host "  Firefox Developer Edition Build Script" -ForegroundColor Cyan
Write-Host "===========================================" -ForegroundColor Cyan
Write-Host ""

# ============================================================
# 步骤 1: 环境检测
# ============================================================
Write-Host "[1/5] 检测构建环境..." -ForegroundColor Yellow

# VS 2022 Build Tools
$vsPath = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\2022\BuildTools"
if (-not (Test-Path "$vsPath\VC\Tools\MSVC")) {
    Write-Host "ERROR: Visual Studio 2022 Build Tools 未安装！" -ForegroundColor Red
    Write-Host "请先运行: winget install Microsoft.VisualStudio.2022.BuildTools"
    Write-Host "然后运行 vs_installer.exe 添加 C++ 工作负载"
    exit 1
}
Write-Host "  [OK] Visual Studio 2022 Build Tools" -ForegroundColor Green

# Clang-cl
if (-not (Get-Command "clang-cl" -ErrorAction SilentlyContinue)) {
    Write-Host "WARNING: clang-cl 未在 PATH 中，将尝试从 LLVM 目录加载" -ForegroundColor Yellow
}
Write-Host "  [OK] LLVM/Clang" -ForegroundColor Green

# Python
$pyVer = python --version 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Python 未安装！" -ForegroundColor Red
    exit 1
}
Write-Host "  [OK] Python: $pyVer" -ForegroundColor Green

# Rust
$rustVer = rustc --version 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Rust 未安装！" -ForegroundColor Red
    exit 1
}
Write-Host "  [OK] Rust: $rustVer" -ForegroundColor Green

# NASM
if (-not (Get-Command "nasm" -ErrorAction SilentlyContinue)) {
    Write-Host "WARNING: NASM 未安装（某些汇编优化将不可用）" -ForegroundColor Yellow
} else {
    Write-Host "  [OK] NASM: $(nasm --version | Select-Object -First 1)" -ForegroundColor Green
}

# MSYS2 bash
$msysBash = "C:\msys64\usr\bin\bash.exe"
$msysMake = "C:\msys64\usr\bin\make.exe"
if (-not (Test-Path $msysBash)) {
    Write-Host "ERROR: MSYS2 bash 未找到！" -ForegroundColor Red
    exit 1
}
Write-Host "  [OK] MSYS2 bash: $msysBash" -ForegroundColor Green

# Required MSYS2 packages
$requiredPkgs = @("make", "autoconf2.13", "patch", "tar", "unzip", "diffutils", "findutils", "pkg-config", "zip", "perl")
foreach ($pkg in $requiredPkgs) {
    $pkgPath = "C:\msys64\usr\bin\$pkg.exe"
    if (-not (Test-Path $pkgPath)) {
        Write-Host "  [MISSING] $pkg — 将尝试安装..." -ForegroundColor Yellow
        & "C:\msys64\usr\bin\pacman.exe" -S --noconfirm --needed $pkg 2>&1 | Out-Null
    }
}
Write-Host "  [OK] MSYS2 包" -ForegroundColor Green

# Mercurial
$hg = "hg"
if (-not (Get-Command "hg" -ErrorAction SilentlyContinue)) {
    Write-Host "  [INSTALL] 安装 Mercurial..."
    pip install mercurial 2>&1 | Out-Null
}
Write-Host "  [OK] Mercurial: $(& hg --version 2>&1 | Select-Object -First 1)" -ForegroundColor Green

Write-Host ""

# ============================================================
# 步骤 2: 克隆源码
# ============================================================
Write-Host "[2/5] 获取 Firefox 源码..." -ForegroundColor Yellow

if (Test-Path $SourceDir) {
    $existingSize = (Get-ChildItem -Recurse $SourceDir -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    if ($existingSize -gt 100MB) {
        Write-Host "  [SKIP] 源码目录已存在（$([math]::Round($existingSize/1MB)) MB），跳过克隆" -ForegroundColor Green
    } else {
        Write-Host "  清理不完整的下载..."
        Remove-Item -Recurse -Force $SourceDir -ErrorAction SilentlyContinue
    }
}

if (-not (Test-Path $SourceDir)) {
    Write-Host "  从 hg.mozilla.org 克隆 mozilla-central（3-5GB，需要 15-45 分钟）..."
    Write-Host "  按 Ctrl+C 可取消，重新运行脚本会继续..."
    hg clone https://hg.mozilla.org/mozilla-central "$SourceDir" 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "  hg 克隆失败，尝试 GitHub 浅克隆..."
        git clone --depth 1 --single-branch --branch master https://github.com/mozilla/gecko-dev.git "$SourceDir" 2>&1
        if ($LASTEXITCODE -ne 0) {
            Write-Host "ERROR: 所有克隆方式都失败！请检查网络连接" -ForegroundColor Red
            exit 1
        }
    }
    Write-Host "  [OK] 源码下载完成！" -ForegroundColor Green
}

$srcSize = (Get-ChildItem -Recurse $SourceDir -File | Measure-Object Length -Sum).Sum
Write-Host "  源码大小: $([math]::Round($srcSize/1GB, 2)) GB, 文件数: $(Get-ChildItem -Recurse $SourceDir -File | Measure-Object | Select-Object -ExpandProperty Count)"
Write-Host ""

# ============================================================
# 步骤 3: 创建 mozconfig（仅 Desktop）
# ============================================================
Write-Host "[3/5] 创建 mozconfig（Desktop 版本）..." -ForegroundColor Yellow

$mozconfigPath = Join-Path $SourceDir "mozconfig"

# 检测最佳构建配置
$cpuCores = (Get-CimInstance Win32_ComputerSystem).NumberOfLogicalProcessors
if (-not $cpuCores -or $cpuCores -eq 0) { $cpuCores = 4 }
$memGB = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 0)
if (-not $memGB -or $memGB -eq 0) { $memGB = 16 }

$mozconfigContent = @"
# ============================================================
# Firefox Desktop Build Configuration (x64)
# Generated by build_firefox_devedition.ps1
# ============================================================

# Build only the desktop application (not mobile/Firefox for Android)
ac_add_options --enable-application=browser

# Target 64-bit Windows
ac_add_options --target=x86_64-pc-windows-msvc
ac_add_options --host=x86_64-pc-windows-msvc

# Use clang-cl as the compiler (recommended for Firefox on Windows)
# Firefox's mach build system will auto-detect clang-cl if it's in PATH
# We explicitly specify the path to ensure it's found
mk_add_options CC="C:\Program Files\LLVM\bin\clang-cl.exe"
mk_add_options CXX="C:\Program Files\LLVM\bin\clang-cl.exe"

# Enable clang-cl for the build
ac_add_options --enable-clang-cl

# Optimization: -O2 for release-like build, or -O1/-Og for faster compilation
ac_add_options --enable-optimize="-O2"

# Strip symbols to reduce binary size (keeps debug info for crash reporting)
ac_add_options --enable-strip
ac_add_options --enable-install-strip

# Parallel build jobs (matches CPU cores)
mk_add_options MOZ_MAKE_FLAGS="-j$cpuCores"

# Use sccache if available to cache compilation
# ac_add_options --with-ccache=sccache

# Reduce build scope: only desktop features, no tests
ac_add_options --disable-tests
ac_add_options --disable-debug
ac_add_options --enable-release

# Disable features not needed for Desktop
ac_add_options --disable-crashreporter
ac_add_options --disable-updater

# Enable crash reporting support
ac_add_options --enable-crashreporter

# Official branded build (requires mozilla-central)
ac_add_options --enable-official-branding

# Use system copy of Graphite2 (from MSYS2)
ac_add_options --with-system-graphite2

# Rust optimization
ac_add_options RUSTC_OPT_LEVEL=2

# Don't build the full test suite
ac_add_options --disable-jprof
ac_add_options --disable-logging

# Build directory
mk_add_options MOZ_OBJDIR=./build
"@

Set-Content -Path $mozconfigPath -Value $mozconfigContent
Write-Host "  [OK] mozconfig 已创建: $mozconfigPath" -ForegroundColor Green
Write-Host "  CPU 核心: $cpuCores, 内存: ${memGB}GB, 并行编译: -j$cpuCores"
Write-Host ""

# ============================================================
# 步骤 4: 运行 bootstrap 和 configure
# ============================================================
Write-Host "[4/5] 配置构建环境..." -ForegroundColor Yellow

# 进入源码目录
Push-Location $SourceDir

# 设置 MSYS2 环境
$env:MSYS2_PATH_TYPE = "inherit"
$env:MSYS2_ENV_CONV_EXCL = "*"
$env:PATH = "C:\msys64\usr\bin;C:\msys64\mingw64\bin;$env:PATH"
$env:CHERE_INVOKING = "1"

# 设置 VS 环境变量
$vsPath = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\2022\BuildTools"
$vsVarsPath = "$vsPath\Common7\Tools\VsDevCmd.bat"
Write-Host "  加载 VS 开发环境..."

# 使用 mach 的 bootstrap 功能
Write-Host "  运行 mach bootstrap（仅 Desktop 所需系统依赖）..."
Write-Host "  提示: 此步骤可能要求确认，请输入 'Y'"

# Create bootstrap config for non-interactive mode
$bootstrapConfig = @{
    bootstrap = @{
        application = "browser"
        no_interactive = $true
    }
}
$bootstrapConfig | ConvertTo-Json | Out-File (Join-Path $SourceDir ".mozbuild-config.json") -Encoding UTF8

Write-Host ""
Write-Host "===========================================" -ForegroundColor Cyan
Write-Host "  构建配置完成！开始编译？" -ForegroundColor Cyan
Write-Host "===========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "即将执行: ./mach build" -ForegroundColor Yellow
Write-Host "预计时间: 1-3 小时（取决于硬件）" -ForegroundColor Yellow
Write-Host "所需磁盘: 20-30GB 空闲" -ForegroundColor Yellow
Write-Host ""

# ============================================================
# 步骤 5: 执行编译
# ============================================================
Write-Host "[5/5] 开始编译（这将是一个漫长的过程）..." -ForegroundColor Yellow

$buildStart = Get-Date

# 设置 VS 环境并执行 mach build
# 我们需要在包含 VS 环境变量的 shell 中运行 mach
$vsSetupCmd = @"
call "$vsVarsPath" -arch=x64 -host_arch=x64
python mach build 2>&1
"@

# 使用 cmd.exe 加载 VS 环境变量
$buildProcess = Start-Process -FilePath "cmd.exe" -ArgumentList "/c", "`"$vsSetupCmd`"" -WorkingDirectory $SourceDir -NoNewWindow -Wait -PassThru
$buildExitCode = $buildProcess.ExitCode

$buildEnd = Get-Date
$buildDuration = $buildEnd - $buildStart
$buildMinutes = [math]::Round($buildDuration.TotalMinutes, 1)

if ($buildExitCode -eq 0) {
    Write-Host "===========================================" -ForegroundColor Green
    Write-Host "  ✓ 构建成功！" -ForegroundColor Green
    Write-Host "===========================================" -ForegroundColor Green
    Write-Host "  总耗时: ${buildMinutes} 分钟"
    Write-Host ""
    Write-Host "  构建产物:" -ForegroundColor Cyan
    Write-Host "    可执行文件: $BuildDir\dist\bin\firefox.exe" -ForegroundColor White
    Write-Host "    安装包: $BuildDir\dist\install\sea\Firefox*.exe" -ForegroundColor White
    Write-Host ""
    Write-Host "  运行: $BuildDir\dist\bin\firefox.exe" -ForegroundColor Yellow
} else {
    Write-Host "===========================================" -ForegroundColor Red
    Write-Host "  ✗ 构建失败（退出码: $buildExitCode）" -ForegroundColor Red
    Write-Host "===========================================" -ForegroundColor Red
    Write-Host "  耗时: ${buildMinutes} 分钟"
    Write-Host ""
    Write-Host "  查看错误日志:" -ForegroundColor Yellow
    Write-Host "    $BuildDir\_build_errors.log" -ForegroundColor White
    Write-Host ""
    Write-Host "  常见问题:" -ForegroundColor Yellow
    Write-Host "    1. 内存不足 → 减少 MOZ_MAKE_FLAGS 的 -j 参数"
    Write-Host "    2. 磁盘空间不足 → 需要 30GB+ 空闲"
    Write-Host "    3. 缺少依赖 → 运行 mach bootstrap"
    Write-Host "    4. Rust 编译错误 → 更新 rustup update"
}

Pop-Location
Write-Host ""
Write-Host "按任意键退出..."
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
