# Firefox NSIS 安装器打包指南

> **版本**: Firefox 154.0b3 (DevEdition) | **平台**: Windows x64  
> **最后更新**: 2026-07-30

---

## 目录

1. [概述](#1-概述)
2. [前置条件](#2-前置条件)
3. [mach configure 配置](#3-mach-configure-配置)
4. [构建 uninstaller (helper.exe)](#4-构建-uninstaller-helperexe)
5. [构建 setup.exe](#5-构建-setupexe)
6. [构建中文语言包 (zh-CN Langpack)](#6-构建中文语言包-zh-cn-langpack)
7. [制作最终安装器 (mach repackage)](#7-制作最终安装器-mach-repackage)
8. [一步构建脚本](#8-一步构建脚本)
9. [完整命令速查表](#9-完整命令速查表)

---

## 1. 概述

Firefox 官方 Windows 安装器使用 **NSIS (Nullsoft Scriptable Install System)** 技术，制作流程分为三个阶段：

```
mach configure（检测 NSIS/7z）→ mozmake 构建（uninstaller + setup.exe）→ mach repackage（组合为最终 exe）
```

最终生成的 `Setup.exe` 实际上是一个 **7z SFX 自解压包**，内部包含：
- **7zSD.Win32.sfx** — Firefox 定制的 SFX 存根
- **firefox.zip** — Firefox 主程序（ZIP 格式）
- **setup.exe** — NSIS 编译的安装向导程序（约 956 KB）

---

## 2. 前置条件

### 2.1 必需的软件

| 软件 | 版本 | 安装方式 | 检测方式 |
|------|------|----------|----------|
| **NSIS** | ≥ 3.08 | `winget install NSIS.NSIS` | `makensis.exe` 在 PATH 中 |
| **7-Zip** | ≥ 24.0 | `winget install 7zip.7zip` | `7zz.exe` 在 PATH 中 |
| **Visual Studio Build Tools** | 2022+ | 见下方 | `vcvarsall.bat` |
| **Python** | 3.12+ | 见 Foxfire 构建环境 | `python --version` |
| **mozmake** | 来自 MozillaBuild | `C:\mozilla-build\mozmake\mozmake.exe` | |

### 2.2 NSIS 安装

```batch
winget install NSIS.NSIS
```

安装位置：`C:\Program Files (x86)\NSIS\`  
将以下路径加入 PATH：

```batch
set "PATH=%PATH%;C:\Program Files (x86)\NSIS\Bin"
```

> **验证**: `makensis /VERSION` 应输出 `3.12` 或更高版本。

### 2.3 7-Zip 安装与配置

```batch
winget install 7zip.7zip
```

安装位置：`C:\Program Files\7-Zip\`

Firefox 的 `configure` 脚本只检测 `7zz`（而不是 `7z`）。7-Zip 安装后包含的是 `7z.exe`，需要创建副本：

```batch
copy "C:\Program Files\7-Zip\7z.exe" "C:\Program Files\7-Zip\7zz.exe"
```

然后将以下路径加入 PATH：

```batch
set "PATH=%PATH%;C:\Program Files\7-Zip"
```

> **验证**: `7zz --help` 应输出 7-Zip 的版本信息。

### 2.4 VS Build Tools 环境

需要 Visual Studio 2022 Build Tools（或完整 VS），安装时需包含：

- **MSVC v143 - VS 2022 C++ x64/x86 build tools**
- **Windows 10/11 SDK** (建议 10.0.26100.0+)

启动 VS 环境的命令：

```batch
call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvarsall.bat" x64
```

> 此命令设置 PATH、INCLUDE、LIB 等环境变量，使 `cl.exe`、`link.exe` 等可用。

### 2.5 必需的 mozconfig 环境变量

无论使用哪种 mozconfig，以下环境变量**必须存在**（否则 configure 会报错）：

```bash
export MOZ_WINDOWS_APP_SDK_DIR="C:\path\to\winappsdk_stub"
export MOZ_WINDOWS_RS_DIR="C:\path\to\windows-rs\windows-0.62.2"
```

> `MOZ_WINDOWS_APP_SDK_DIR` 可以指向一个空目录（stub），因为 Firefox 安装器不需要真实的 Windows App SDK。  
> `MOZ_WINDOWS_RS_DIR` 指向 windows-rs crate 的路径（需要先 `hg clone` 或从源码中提取）。

---

## 3. mach configure 配置

### 3.1 mozconfig 文件

创建 `build-docs/mozconfig`：

```bash
# Firefox NSIS Installer Build Config
ac_add_options --enable-application=browser
ac_add_options --enable-optimize
ac_add_options --enable-release
ac_add_options --disable-debug
ac_add_options --disable-crashreporter
ac_add_options --disable-updater
ac_add_options --disable-webrtc
ac_add_options --disable-tests
ac_add_options --disable-profiling

# Keep symbols in release builds for better stacktraces
ac_add_options --enable-rust-simd

# 64-bit build
ac_add_options --target=x86_64-pc-windows-msvc

# Required environment variables (set before running configure)
# export MOZ_WINDOWS_APP_SDK_DIR="C:\path\to\winappsdk_stub"
# export MOZ_WINDOWS_RS_DIR="C:\path\to\windows-rs\windows-0.62.2"
# PATH must include NSIS Bin and 7-Zip directories
```

### 3.2 运行 configure

```batch
REM 设置必要的环境变量
set "MOZ_WINDOWS_APP_SDK_DIR=C:\Users\[USER]\CodeBuddy\20260724142515\firefox-source\winappsdk_stub"
set "MOZ_WINDOWS_RS_DIR=C:\Users\[USER]\CodeBuddy\20260724142515\windows-rs\windows-0.62.2"

REM PATH 包含 NSIS 和 7z
set "PATH=%PATH%;C:\Program Files (x86)\NSIS\Bin;C:\Program Files\7-Zip"

REM 运行 configure
cd /d C:\path\to\firefox-source
python mach configure
```

### 3.3 验证 configure 结果

configure 成功后，在输出中检查：

```
checking for makensis... C:/Program Files (x86)/NSIS/Bin/makensis.exe
  Version: 3.12 (32-bit)
checking for 7z... C:/Program Files/7-Zip/7zz.exe
```

> 如果 `makensis` 或 `7zz` 显示 `not found`，后续步骤将失败。  
> **关键**: `configure` 检测到的项目存储在 `obj-dir/config.status` 和 `config.log` 中。

### 3.4 生成构建后端

```batch
python mach build-backend
```

这一步生成实际编译所需的 Makefile，包括 `browser/installer/windows/` 下的 NSIS 相关 Makefile。

---

## 4. 构建 uninstaller (helper.exe)

### 4.1 说明

`helper.exe` 是 Firefox 的**卸载程序**，约 80 KB，是一个 NSIS 编译的小型可执行文件。它在最终的安装器中作为资源被 setup.exe 嵌入。

### 4.2 构建方法

**不要**用 `mach build browser/installer/windows/nsis`（mach 会忽略子目录参数），必须用 `mozmake` 直接在 obj-dir 中构建：

```batch
REM 在 VS 开发者命令提示符中执行：
call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvarsall.bat" x64

set "MOZILLABUILD=C:\mozilla-build"
set "PATH=%MOZILLABUILD%\bin;%PATH%"

cd /d C:\path\to\firefox-source\obj-firefox
mozmake -C browser/installer/windows uninstaller
```

### 4.3 验证

构建成功后，会在以下位置生成 `helper.exe`：

```
obj-firefox\browser\installer\windows\uninstall\helper.exe
obj-firefox\dist\bin\uninstall\helper.exe
```

---

## 5. 构建 setup.exe

### 5.1 说明

`setup.exe` 是安装器的**交互式向导界面**，约 956 KB，是一个完整的 NSIS 脚本编译产物，包含：

- 安装界面（选择目录、开始菜单快捷方式等）
- 卸载逻辑
- 内置的 helper.exe 资源

### 5.2 构建方法

同样使用 `mozmake`：

```batch
REM 在 VS 环境中（延续上一节的环境）
cd /d C:\path\to\firefox-source\obj-firefox
mozmake -C browser/installer/windows
```

> 此命令会同时构建 `setup.exe` 和 `helper.exe`（如果尚未构建）。

### 5.3 验证

构建产物：

```
obj-firefox\browser\installer\windows\instgen\setup.exe
```

检查文件大小：

```batch
dir obj-firefox\browser\installer\windows\instgen\setup.exe
REM 应约 956,000 字节
```

---

## 6. 构建中文语言包 (zh-CN Langpack)

### 6.1 说明

默认 Firefox 编译只包含 en-US。要支持中文界面，需额外构建语言包（.xpi 文件），然后在最终安装包中分发。

### 6.2 构建方法

```batch
cd /d C:\path\to\firefox-source
python mach build langpack-zh-CN
```

构建成功后输出文件：

```
obj-firefox\dist\win64\xpi\firefox-154.0.zh-CN.langpack.xpi
```

### 6.3 添加多语言支持

该 langpack 的扩展 ID 为 `langpack-zh-CN@firefox.mozilla.org`，需要在安装包中放入 `distribution/extensions/` 目录：

```
firefox/
├── distribution/
│   └── extensions/
│       └── langpack-zh-CN@firefox.mozilla.org.xpi  ← langpack 文件
├── defaults/
│   └── pref/
│       └── locale-prefs.js                          ← 设置默认语言
└── (其余 Firefox 文件...)
```

其中 `locale-prefs.js` 内容：

```js
pref("intl.locale.requested", "zh-CN");
```

### 6.4 添加方法（修改 ZIP）

```batch
REM 1. 解压现有 ZIP
"C:\Program Files\7-Zip\7z.exe" x Firefox-xxx-win64.zip -oextract_dir -y

REM 2. 创建目录并复制 langpack
mkdir extract_dir\firefox\distribution\extensions
copy langpack.xpi extract_dir\firefox\distribution\extensions\langpack-zh-CN@firefox.mozilla.org.xpi

REM 3. 设置默认语言
echo pref("intl.locale.requested", "zh-CN"); > extract_dir\firefox\defaults\pref\locale-prefs.js

REM 4. 重新压缩
cd extract_dir
"C:\Program Files\7-Zip\7z.exe" a -tzip ..\Firefox-xxx-zh-CN.zip firefox
```

### 6.5 其他语言

同样方法可以构建其他语言包：

```batch
python mach build langpack-ja       # 日语
python mach build langpack-fr       # 法语
python mach build langpack-de       # 德语
python mach build langpack-zh-TW    # 繁体中文
```

---

## 7. 制作最终安装器 (mach repackage)

### 7.1 说明

`mach repackage installer` 命令将三部分组合为最终的 `Setup.exe`：

```
7zSD.Win32.sfx + firefox.zip + app.tag配置 + setup.exe → Firefox-xxx-Setup.exe
```

### 7.2 命令格式

```batch
REM 在 VS 环境中执行
cd /d C:\path\to\firefox-source

python mach repackage installer ^
    -o C:\output\Firefox-xxx-Setup.exe ^
    --package C:\path\to\firefox.zip ^
    --package-name firefox ^
    --tag browser\installer\windows\app.tag ^
    --setupexe obj-firefox\browser\installer\windows\instgen\setup.exe ^
    --sfx-stub other-licenses\7zstub\firefox\7zSD.Win32.sfx
```

### 7.3 参数说明

| 参数 | 说明 | 示例值 |
|------|------|--------|
| `-o` | 输出文件路径 | `Firefox-154.0b3-zh-CN-Setup.exe` |
| `--package` | Firefox 主程序 ZIP | `Firefox-154.0b3-win64.zip` |
| `--package-name` | ZIP 内顶层目录名 | `firefox` |
| `--tag` | SFX 标签配置文件 | `browser/installer/windows/app.tag` |
| `--setupexe` | NSIS 安装向导 | `obj-.../instgen/setup.exe` |
| `--sfx-stub` | 7z SFX 存根 | `other-licenses/7zstub/firefox/7zSD.Win32.sfx` |

### 7.4 app.tag 文件

`app.tag` 是 SFX 存根使用的配置文件，定义了安装器在 7z 存档中的偏移量等属性。其内容通常为：

```
;!@Install@!UTF-8!
Title="Firefox"
...
;!@InstallEnd@!
```

不需要手动修改此文件。

### 7.5 SFX 存根

`7zSD.Win32.sfx` 是 Mozilla 定制的 7z SFX（自解压）模块，位于：

```
firefox-source\other-licenses\7zstub\firefox\7zSD.Win32.sfx
```

这是最终 exe 的**入口点**：运行时先显示 NSIS 向导界面（setup.exe），然后执行安装。

---

## 8. 一步构建脚本

完整的构建脚本 `build-docs/build_installer_nsis.bat` 使用 MozillaBuild 环境：

```batch
@echo off
setlocal enabledelayedexpansion

set "MOZILLABUILD=C:\mozilla-build"
set "PYTHONHOME=%MOZILLABUILD%\python3"

set "BUILD_PATH=C:\Program Files (x86)\NSIS\Bin;%PYTHONHOME%;%MOZILLABUILD%\msys2\usr\bin;%MOZILLABUILD%\bin;%PATH%"

set "MOZ_WINDOWS_APP_SDK_DIR=C:\path\to\winappsdk_stub"
set "MOZ_WINDOWS_RS_DIR=C:\path\to\windows-rs\windows-0.62.2"
set "PATH=%BUILD_PATH%"

set "SRC=C:\path\to\firefox-source"
set "OBJ=C:\path\to\obj-firefox"

REM Step 1: Configure
%PYTHONHOME%\python.exe %SRC%\mach configure

REM Step 2: Build backend
%PYTHONHOME%\python.exe %SRC%\mach build-backend

REM Step 3: Build uninstaller (in VS env)
mozmake -C %OBJ%\browser\installer\windows uninstaller

REM Step 4: Build setup.exe
mozmake -C %OBJ%\browser\installer\windows

REM Step 5: Build langpack (optional)
%PYTHONHOME%\python.exe %SRC%\mach build langpack-zh-CN

REM Step 6: Repackage (with langpack modifications to ZIP)
%PYTHONHOME%\python.exe %SRC%\mach repackage installer ...
```

---

## 9. 完整命令速查表

| 步骤 | 命令 | 耗时 | 产物 |
|------|------|------|------|
| 1. 配置 | `python mach configure` | ~1 min | `obj-xx/config.status` |
| 2. 构建后端 | `python mach build-backend` | ~1 min | Makefile 生成 |
| 3. 构建 uninstaller | `mozmake -C obj/browser/installer/windows uninstaller` | ~30 sec | `helper.exe` (80 KB) |
| 4. 构建 setup.exe | `mozmake -C obj/browser/installer/windows` | ~1 min | `setup.exe` (956 KB) |
| 5. 构建 langpack | `python mach build langpack-zh-CN` | ~1 min | `.langpack.xpi` (268 KB) |
| 6. 解压 ZIP 加 langpack | `7z x && copy && 7z a` | ~1 min | 含 langpack 的新 ZIP |
| 7. 最终打包 | `python mach repackage installer` | ~30 sec | `Setup.exe` (75 MB) |

---

## 附录 A: 产物清单

构建完成后，build-docs 目录包含：

```
build-docs/
├── Firefox-154.0b3-win64-Setup.exe        # 英文版安装器 (75 MB)
├── Firefox-154.0b3-zh-CN-Setup.exe        # 中文版安装器 (75 MB)
├── Firefox-154.0b3-win64.zip              # 英文版 ZIP 包 (107 MB)
├── Firefox-154.0b3-zh-CN.zip              # 中文版 ZIP 包 (104 MB)
├── build_installer_nsis.bat               # 构建批处理
├── make_official_installer.bat            # 备选构建脚本
├── mozconfig                              # 构建配置
├─┬ logs/                                  # 所有构建日志
│ ├── nsis_configure_final_log.txt
│ ├── build_installer_final_log.txt
│ ├── build_uninstaller_log.txt
│ ├── package_zip_log.txt
│ ├── repackage_out.txt
│ └── ...
└─┬ scripts/
  └── ...
```

## 附录 B: 文件路径参考

| 文件 | 路径 |
|------|------|
| Firefox 源码 | `C:\path\to\firefox-source` |
| 构建输出目录 (objdir) | `C:\path\to\obj-firefox` |
| mozconfig | `C:\path\to\build-docs\mozconfig` |
| NSIS makensis.exe | `C:\Program Files (x86)\NSIS\Bin\makensis.exe` |
| 7-Zip | `C:\Program Files\7-Zip\7z.exe` |
| SFX 存根 | `firefox-source/other-licenses/7zstub/firefox/7zSD.Win32.sfx` |
| app.tag | `firefox-source/browser/installer/windows/app.tag` |
| setup.exe 输出 | `obj-firefox/browser/installer/windows/instgen/setup.exe` |
| helper.exe 输出 | `obj-firefox/browser/installer/windows/uninstall/helper.exe` |
| langpack 输出 | `obj-firefox/dist/win64/xpi/firefox-xxx.zh-CN.langpack.xpi` |
| mozmake | `C:\mozilla-build\mozmake\mozmake.exe` |
| VS vcvarsall | `C:\Program Files (x86)\Microsoft VS\2022\BuildTools\VC\Auxiliary\Build\vcvarsall.bat` |
