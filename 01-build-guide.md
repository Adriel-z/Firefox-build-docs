# Firefox 154.0b3 编译指南

本文档详细介绍从零开始编译 Firefox Desktop (Windows x64) 的完整步骤。

---

## 目录

- [1. 环境准备](#1-环境准备)
- [2. 安装 MozillaBuild](#2-安装-mozillabuild)
- [3. 安装编译工具链](#3-安装编译工具链)
- [4. 获取 Firefox 源码](#4-获取-firefox-源码)
- [5. 创建编译配置](#5-创建编译配置)
- [6. 执行编译](#6-执行编译)
- [7. 验证编译产物](#7-验证编译产物)
- [8. 增量编译](#8-增量编译)

---

## 1. 环境准备

### 1.1 硬件要求

| 项目 | 最低要求 | 推荐配置 |
|------|----------|----------|
| CPU | 4 核 x64 | **8 核**或更多 |
| 内存 | 8 GB | **16 GB**或更多 |
| 磁盘 | 30 GB 可用空间 | **50 GB**（SSD 优先） |

> **注意**：编译过程极为消耗资源。Firefox 源码约 5-10 GB，编译产物约 10-15 GB，总磁盘占用约 15-30 GB。使用 SSD 可显著缩短编译时间。

### 1.2 软件清单

| 软件 | 版本要求 | 用途 |
|------|----------|------|
| Windows 10/11 | 64-bit | 操作系统 |
| MozillaBuild | 4.x | 构建工具集（包含 make、bash、msys 等） |
| Visual Studio Build Tools | 2022 | MSVC CRT 和链接器（lld-link 替代也可） |
| LLVM/Clang | 22.x | clang-cl 编译器（Firefox 首选编译器） |
| Python | 3.12+ | 构建系统脚本 |
| Rust | 1.70+ | Rust 组件编译 |
| NASM | 2.16+ | 汇编器 |
| Node.js | 18+ | JavaScript 构建工具 |
| Mercurial (hg) 或 Git | 最新 | 源码管理 |

---

## 2. 安装 MozillaBuild

MozillaBuild 是 Mozilla 官方提供的 Windows 构建工具包，包含 `bash`、`make`、`perl`、`nsis`、`unzip` 等必需工具。

1. 前往 [MozillaBuild 发布页](https://ftp.mozilla.org/pub/mozilla/libraries/win32/MozillaBuildSetup/) 下载最新版安装包
2. 安装到默认路径：**`C:\mozilla-build`**
3. 安装完成后，确认以下路径存在：
   - `C:\mozilla-build\msys2\` — MSYS2 环境
   - `C:\mozilla-build\bin\` — 工具集（`mozmake.exe`、`nasm.exe` 等）
   - `C:\mozilla-build\python3\` — Python 解释器

---

## 3. 安装编译工具链

### 3.1 Visual Studio Build Tools（提供 MSVC CRT）

Firefox 在 Windows 上使用 clang-cl 编译器，但仍需要 MSVC 的 C 运行时库（`msvcrt.lib`）和 MASM 汇编器（`ml64.exe`）。

1. 下载 [Visual Studio 2022 Build Tools](https://visualstudio.microsoft.com/zh-hans/downloads/#build-tools-for-visual-studio-2022)
2. 安装时选择以下工作负载：
   - **使用 C++ 的桌面开发** (Desktop development with C++)
3. 确保包含 Windows 10/11 SDK
4. 安装后确认：
   ```
   cl.exe 位置：C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC\14.x\bin\Hostx64\x64\cl.exe
   ml64.exe 位置：同上目录
   ```

### 3.2 LLVM/Clang（提供 clang-cl）

1. 前往 [LLVM 发布页](https://github.com/llvm/llvm-project/releases) 下载 Windows 安装包
2. 安装到 `C:\Program Files\LLVM`
3. 确认 `clang-cl.exe` 在 `C:\Program Files\LLVM\bin\`

### 3.3 Rust

```powershell
# 安装 rustup
winget install Rustlang.Rustup
# 或手动下载：https://rustup.rs/

# 设置 MSVC 工具链为默认
rustup default stable-x86_64-pc-windows-msvc
```

### 3.4 NASM

```powershell
winget install NASM.NASM
# 或手动下载：https://www.nasm.us/
```

### 3.5 Node.js

```powershell
winget install OpenJS.NodeJS.LTS
```

### 3.6 Python（通过 MozillaBuild）

MozillaBuild 内置了 Python 3。也可单独安装最新版 Python。

---

## 4. 获取 Firefox 源码

有两种方式获取 Firefox 源码：

### 方式 A：Mercurial（推荐，完整历史）

```bash
# 安装 Mercurial
pip install mercurial

# 克隆 mozilla-central（完整仓库约 5GB）
hg clone https://hg.mozilla.org/mozilla-central
```

### 方式 B：Git（轻量级）

```bash
# 浅克隆（约 1-2GB，更快）
git clone --depth 1 https://github.com/mozilla/gecko-dev.git firefox-source

# 如果使用 Git，需要在源码目录初始化提交历史
# （create_rc.py 需要 Git 提交时间戳）
cd firefox-source
git add config/milestone.txt
git commit -m "init"
```

> **注意**：如果使用 Git 方式获取源码，`create_rc.py` 脚本需要 Git 提交历史来获取文件修改时间。必须在源码目录中至少有一个提交记录。

---

## 5. 创建编译配置

在 Firefox 源码根目录创建 `mozconfig` 文件：

```bash
# Firefox 154.0b3 build configuration for Desktop (Windows x64)
ac_add_options --enable-application=browser

# Build object directory
mk_add_options MOZ_OBJDIR=@TOPSRCDIR@/obj-firefox

# Release optimization
ac_add_options --enable-optimize
ac_add_options --enable-release
ac_add_options --disable-debug

# Use clang-cl (default for Windows, matches MSVC CRT)
ac_add_options --with-toolchain-prefix=clang-cl

# Disable unnecessary features for faster compile
ac_add_options --disable-crashreporter
ac_add_options --disable-updater
ac_add_options --disable-parental-controls
ac_add_options --disable-webrtc
ac_add_options --without-wasm-sandboxed-libraries
ac_add_options --disable-tests

# Export CFLAGS to suppress incompatible pointer type errors
# (NSPR uses PRInt32* where Windows APIs expect LPDWORD on x64)
export CFLAGS="-Wno-incompatible-pointer-types"
export CXXFLAGS="-Wno-incompatible-pointer-types"
```

### 关键配置说明

| 选项 | 说明 |
|------|------|
| `--enable-application=browser` | 编译桌面版 Firefox |
| `--enable-release` | 启用发布模式编译 |
| `--disable-debug` | 禁用调试符号（加快编译速度） |
| `--with-toolchain-prefix=clang-cl` | 使用 clang-cl 编译器 |
| `--disable-tests` | 不编译测试组件 |
| `-Wno-incompatible-pointer-types` | 抑制 NSPR 中已知的指针类型警告 |
| `MOZ_OBJDIR=@TOPSRCDIR@/obj-firefox` | 指定编译输出目录 |

---

## 6. 执行编译

### 6.1 环境变量设置

编译前需确保以下环境变量已正确设置：

```powershell
# MOZILLABUILD（注意无尾随空格！）
$env:MOZILLABUILD = "C:\mozilla-build"

# LLVM/Clang
$env:Path = "C:\Program Files\LLVM\bin;" + $env:Path

# Rust/Cargo
$env:Path = "$env:USERPROFILE\.cargo\bin;" + $env:Path

# VS Build Tools
$env:VSINSTALLDIR = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools"
$env:VCINSTALLDIR = "$env:VSINSTALLDIR\VC"

# Windows App SDK（指向 stub 目录）
$env:MOZ_WINDOWS_APP_SDK_DIR = "C:\Users\[USER]\CodeBuddy\20260724142515\firefox-source\winappsdk_stub"

# Windows RS（Rust Windows API 绑定）
$env:MOZ_WINDOWS_RS_DIR = "C:\Users\[USER]\CodeBuddy\20260724142515\windows-rs\windows-0.62.2"
```

### 6.2 配置（configure）

```powershell
cd firefox-source
python mach configure
```

configure 通过后会显示检测到的工具链信息。如果出现错误，按照提示修复后重新运行。

### 6.3 编译（build）

```powershell
# 使用全部可用核心编译
python mach build

# 或指定并行数
python mach build -j8
```

### 6.4 编译监控

编译过程中可观察以下指标：

- **Wall time**: 总耗时（首次编译约 30分钟-3小时，增量编译约 10-30分钟）
- **CPU**: CPU 利用率（通常 80-100%）
- **Read/Write bytes**: 磁盘 I/O 量

成功标志：
```
Your build was successful!
To take your build for a test drive, run: |mach run|
```

---

## 7. 验证编译产物

编译成功后，产物位于 `obj-firefox/dist/bin/`：

```powershell
dir firefox-source\obj-firefox\dist\bin\
```

关键产物：

| 文件 | 说明 |
|------|------|
| `firefox.exe` | Firefox 主程序 |
| `xul.dll` | 核心引擎库（约 50-80 MB） |
| `mozglue.dll` | Mozilla 基础运行时库 |
| `nss3.dll` | 网络安全服务库 |

运行 Firefox：

```powershell
cd firefox-source
python mach run
```

---

## 8. 增量编译

修改源码后，只需重新运行 `mach build`，构建系统会自动检测变更的文件进行增量编译：

```powershell
cd firefox-source
python mach build
```

如果要清除所有编译产物重新编译：

```powershell
python mach clobber
python mach build
```

> **提示**：增量编译通常只需 1-5 分钟，效率远高于完整重建。
