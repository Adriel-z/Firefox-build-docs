# Firefox NSIS 安装器打包问题详解

> **涵盖所有已知问题的症状、原因、排查方法和解决方案**  
> **版本**: Firefox 154.0b3 (DevEdition) | **平台**: Windows x64 | **更新**: 2026-07-30

---

## 目录

1. [Configure 阶段问题](#1-configure-阶段问题)
2. [构建阶段问题 (mozmake/NSIS)](#2-构建阶段问题-mozmakensis)
3. [Repackage 阶段问题](#3-repackage-阶段问题)
4. [语言包问题](#4-语言包问题)
5. [安装器运行时问题](#5-安装器运行时问题)
6. [环境与工具链问题](#6-环境与工具链问题)
7. [快速诊断流程图](#7-快速诊断流程图)

---

## 1. Configure 阶段问题

### 1.1 makensis 未找到 (checking for makensis... not found)

**症状**:
```
checking for makensis... not found
```
并且 `configure` 生成后运行 `mozmake` 时会找不到 NSIS 规则。

**原因**:
- NSIS 未安装
- 或 NSIS 已安装但不在 PATH 中
- 或 PATH 设置正确但 configure 运行时环境变量未生效

**排查**:
```batch
REM 检查 NSIS 是否安装
dir "C:\Program Files (x86)\NSIS\Bin\makensis.exe"

REM 检查 PATH 中是否有 NSIS
echo %PATH% | findstr NSIS

REM 直接执行验证
"C:\Program Files (x86)\NSIS\Bin\makensis.exe" /VERSION
```

**解决方案**:

```batch
REM 安装 NSIS
winget install NSIS.NSIS

REM 将 NSIS 加入 PATH
set "PATH=%PATH%;C:\Program Files (x86)\NSIS\Bin"

REM 确认
makensis /VERSION
REM 应输出: 3.12 或更高版本
```

> **注意**: 修改 PATH 后必须**重新运行** `mach configure`（`configure` 只在运行时检测一次，将检测结果缓存到 `config.status`）。

---

### 1.2 7z 未找到 (checking for 7z... not found)

**症状**:
```
checking for 7z... not found
```
后续运行 `mach repackage installer` 时出现：
```
KeyError: '7Z'
```

**原因**:  
Firefox 的 configure 脚本只搜索名为 **`7zz`** 的可执行文件（而不是 `7z`）。7-Zip 默认安装的是 `7z.exe`，没有 `7zz.exe`。

**排查**:
```batch
REM 检查 7-Zip 是否安装
dir "C:\Program Files\7-Zip\7z.exe"

REM 检查 7zz 是否存在（Firefox 需要的名称）
dir "C:\Program Files\7-Zip\7zz.exe"

REM 检查 PATH
echo %PATH% | findstr "7-Zip"
```

**解决方案**:

```batch
REM 方法1（推荐）：复制 7z.exe 为 7zz.exe
copy "C:\Program Files\7-Zip\7z.exe" "C:\Program Files\7-Zip\7zz.exe"

REM 确保 7-Zip 目录在 PATH 中
set "PATH=%PATH%;C:\Program Files\7-Zip"

REM 验证
7zz --help
```

> **注意**: 修改后必须重新 `mach configure`。

---

### 1.3 MOZ_WINDOWS_APP_SDK_DIR 未设置

**症状**:
```
checking for Windows App SDK dir... not found
ERROR: Windows App SDK dir not present! Set MOZ_WINDOWS_APP_SDK_DIR.
```

**原因**:  
Firefox 154+ 需要 Windows App SDK 来构建某些组件，即使安装器不需要这些组件，configure 也会检测。

**解决方案**:

```batch
REM 创建一个空目录作为 stub
mkdir firefox-source\winappsdk_stub
set "MOZ_WINDOWS_APP_SDK_DIR=C:\path\to\firefox-source\winappsdk_stub"
```

> 该目录可以为空，configure 只需要检测到它存在即可。

---

### 1.4 MOZ_WINDOWS_RS_DIR 未设置

**症状**:
```
ERROR: Windows RS directory not present!
Set MOZ_WINDOWS_RS_DIR to point to windows-rs checkout.
```

**原因**:  
Firefox 构建过程中需要 windows-rs crate 的源码。

**解决方案**:

```batch
REM 从 Firefox 源码中获取（或单独 clone）
REM 路径中需要包含 windows-rs 0.62.x 版本的代码

set "MOZ_WINDOWS_RS_DIR=C:\path\to\windows-rs\windows-0.62.2"
```

> 如果缺 windows-rs 源码，可以从 Mozilla 的 hg 仓库中获取，或者使用之前编译时已存在的路径。

---

### 1.5 Configure 后缺少 browser/installer/windows Makefile

**症状**:
```
mozmake -C obj-firefox/browser/installer/windows uninstaller
```
报错 `No such file or directory` 或 `No rule to make target`。

**原因**:  
`mach configure` 只是检测配置，不会生成所有 Makefile。需要先运行 `mach build-backend`。

**排查**:
```batch
REM 检查 Makefile 是否存在
dir obj-firefox\browser\installer\windows\Makefile
dir obj-firefox\browser\installer\windows\*.mk
```

**解决方案**:

```batch
REM 生成构建后端（包括所有子目录的 Makefile）
python mach build-backend

REM 验证
if exist obj-firefox\browser\installer\windows\Makefile (
    echo Makefile exists
)
```

---

## 2. 构建阶段问题 (mozmake/NSIS)

### 2.1 mach build 不能构建子目录

**症状**:
```
W: Build argument 'browser/installer/windows/nsis' is a subdirectory and was ignored.
Your build was successful!
```

虽然提示 `successful`，但实际上**什么都没构建**，关键文件如 `helper.exe` 未生成。

**原因**:  
`mach build` 的语法是 `mach build [directory]`，但它只能识别顶级构建目标，不能直接传入深层子目录路径。

**解决方案**:  
改用 `mozmake -C` 直接构建：

```batch
REM ❌ 错误方式（mach 会忽略子目录）
python mach build browser/installer/windows

REM ✅ 正确方式（直接用 mozmake）
mozmake -C obj-firefox/browser/installer/windows uninstaller
mozmake -C obj-firefox/browser/installer/windows
```

> 注意 `mozmake` 必须在 VS 开发者命令提示符中运行（见下方）。

---

### 2.2 mozmake 找不到或无法运行

**症状**:
```
'mozmake' is not recognized as an internal or external command
```

**原因**:  
`mozmake` 是 MozillaBuild 工具集的一部分，不在默认 PATH 中。

**解决方案**:

```batch
set "MOZILLABUILD=C:\mozilla-build"
set "PATH=%MOZILLABUILD%\bin;%PATH%"

REM 验证
mozmake --version
```

---

### 2.3 卸载程序构建失败 (helper.exe)

**症状**:
```
mozmake -C obj/browser/installer/windows uninstaller
```
报各种编译错误。

**原因**:
1. 没有在 VS 环境中运行（缺少 `cl.exe`、`link.exe` 等）
2. Makefile 尚未生成（未运行 `build-backend`）
3. Makefile 不包含 NSIS 目标（configure 时未检测到 makensis）

**排查**:
```batch
REM 确认 VS 环境
cl --version     # 应显示 MSVC 版本
link --version   # 应显示 linker 版本

REM 检查 Makefile 是否存在 NSIS 相关目标
type obj\browser\installer\windows\Makefile | findstr "uninstaller"
```

**解决方案**:

```batch
REM 1. 先启动 VS 环境
call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvarsall.bat" x64

REM 2. 设置 mozmake 路径
set "MOZILLABUILD=C:\mozilla-build"
set "PATH=%MOZILLABUILD%\bin;%PATH%"

REM 3. 确认 configure 已检测到 makensis
cd firefox-source
python mach configure 2>&1 | findstr "makensis"
REM 应显示: checking for makensis... C:/.../makensis.exe

REM 4. 生成后端（如果需要）
python mach build-backend

REM 5. 构建
mozmake -C obj-firefox/browser/installer/windows uninstaller
```

---

### 2.4 setup.exe 构建失败

**症状**:
在 `browser/installer/windows` 目录下 `mozmake` 失败。

**原因**:  
通常是因为 `helper.exe`（卸载程序）**未先构建**。`setup.exe` 的构建规则依赖于 `uninstaller` 目标。

**解决方案**:

```batch
REM 必须先构建 uninstaller
mozmake -C obj-firefox/browser/installer/windows uninstaller

REM 然后再构建 setup.exe
mozmake -C obj-firefox/browser/installer/windows

REM 或者一步：只运行一次 mozmake 会同时构建两者
mozmake -C obj-firefox/browser/installer/windows
```

---

### 2.5 mozmake package 失败

**症状**:
```
mozmake package
```
报错：
```
Missing file(s): bin/uninstall/helper.exe
```

**原因**:  
`mozmake package` 是一个高级目标，试图同时构建 ZIP 包和 NSIS 安装器。但它在未构建 `helper.exe` 时就会失败。

**解决方案**:  
**不要**使用 `mozmake package` 来创建 NSIS 安装器。正确做法是先分别构建 `helper.exe` 和 `setup.exe`，然后用 `mach repackage installer` 组合最终安装器。关键在于：

```
mach configure → build-backend → mozmake uninstaller → mozmake setup.exe → mach repackage installer
```

而不是：

```
❌ mozmake package  （一步到位，但最容易失败）
```

---

## 3. Repackage 阶段问题

### 3.1 KeyError: '7Z'

**症状**:
```
Error running mach
KeyError: '7Z'
    File "toolkit/mozapps/installer/windows/exe_7z_archive.py", line 44, in ...
```

**原因**:  
`mach repackage installer` 需要 7-Zip 来创建存档。但 configure 时没有检测到 `7zz`，所以 `config.status` 中没有 `7Z` 这个 key。

**解决方案**:  
见 [1.2 7z 未找到](#12-7z-未找到-checking-for-7z-not-found)。

---

### 3.2 找不到 setup.exe（--setupexe 路径错误）

**症状**:
```
Error: setup.exe not found at specified path
```

**原因**:  
`--setupexe` 参数指定的路径不正确，或 setup.exe 还没有构建。

**解决方案**:

```batch
REM 确认 setup.exe 位置
dir obj-firefox\browser\installer\windows\instgen\setup.exe

REM 如果不存在，先构建
mozmake -C obj-firefox/browser/installer/windows
```

---

### 3.3 --package-name 参数缺失

**症状**:
```
Error running mach
... (在 repackage 过程中出错)
```

**原因**:  
`mach repackage` 需要知道 ZIP 包内的顶层目录名。如果不指定 `--package-name`，它会尝试从 ZIP 文件名推导，但可能失败。

**排查**:  
检查 ZIP 包的内容：

```batch
"C:\Program Files\7-Zip\7z.exe" l Firefox-xxx.zip | findstr "----"
REM 看顶层目录名是什么
```

**解决方案**:

```batch
REM 正确指定 package-name
python mach repackage installer ^
    --package Firefox-xxx.zip ^
    --package-name firefox ^
    ...
```

> `--package-name` 的值必须与 ZIP 内顶层目录名完全一致，通常为 `firefox`。

---

### 3.4 ZIP 包格式不正确

**症状**: 运行 `repackage` 时没有明确错误，但生成的 exe 运行异常。

**原因**:  
ZIP 包中的文件结构不正确。标准结构应为：

```
firefox.zip
├── firefox/              ← 顶层目录（--package-name）
│   ├── firefox.exe
│   ├── browser/
│   ├── distribution/     ← 含 langpacks
│   ├── defaults/
│   └── ...
```

**解决方案**:

```batch
REM 检查 ZIP 结构
"C:\Program Files\7-Zip\7z.exe" l Firefox-xxx.zip

REM 第一级应为单个目录（如 firefox/）
REM 如果第一级就是所有文件（没有顶级目录），则需要：
REM 1. 解压
REM 2. 将所有文件放入 firefox/ 子目录
REM 3. 重新压缩
```

---

## 4. 语言包问题

### 4.1 mach build langpack-zh-CN 失败

**症状**:
构建 langpack 时网络错误或找不到 locale 数据。

**原因**:  
Firefox 的 langpack 编译需要从 Mozilla 的 l10n 仓库下载翻译数据。如果网络不通或 Mercurial 无法访问，会失败。

**解决方案**:

```batch
REM 检查网络
python -c "import urllib.request; urllib.request.urlopen('https://hg.mozilla.org')"

REM 如果网络有问题，尝试设置代理
set "HTTP_PROXY=http://proxy:port"
set "HTTPS_PROXY=http://proxy:port"
```

**备选方案**: 直接下载预编译的 langpack。

---

### 4.2 langpack 未在安装器中使用

**症状**: 安装后 Firefox 仍然是英文。

**原因**:
1. langpack 放入了错误的目录（应在 `distribution/extensions/`）
2. langpack 文件名不正确（应使用扩展 ID 作为文件名）
3. 缺少 `locale-prefs.js`（可选，但推荐）

**排查**:
```batch
REM 检查 ZIP 中 langpack 的位置
"C:\Program Files\7-Zip\7z.exe" l Firefox-xxx-zh-CN.zip | findstr "langpack"
REM 应该显示: firefox/distribution/extensions/langpack-zh-CN@firefox.mozilla.org.xpi
```

**解决方案**:

```batch
REM 正确的 langpack 文件名（使用 manifest.json 中的 ID）
"C:\Program Files\7-Zip\7z.exe" e firefox-xxx.zh-CN.langpack.xpi -otemp manifest.json
type temp\manifest.json | findstr "id"
REM 输出: "id": "langpack-zh-CN@firefox.mozilla.org"
REM 所以文件名应为: langpack-zh-CN@firefox.mozilla.org.xpi

REM 正确的放置位置: distribution/extensions/ 下
mkdir firefox\distribution\extensions
copy langpack.xpi firefox\distribution\extensions\langpack-zh-CN@firefox.mozilla.org.xpi

REM （可选）设置默认语言为中文
echo pref("intl.locale.requested", "zh-CN"); > firefox\defaults\pref\locale-prefs.js
```

---

### 4.3 其他语言包

所有语言的构建流程相同：

```batch
REM 列出所有支持的 locale（源码中）
type firefox-source\browser\locales\all-locales

REM 构建其他语言
python mach build langpack-ja       # 日语
python mach build langpack-fr       # 法语  
python mach build langpack-de       # 德语
python mach build langpack-zh-TW    # 繁体中文
```

---

## 5. 安装器运行时问题

### 5.1 安装器提示"文件损坏"或无法启动

**原因**:  
SFX 存根、ZIP 包、或 setup.exe 三者之一损坏。

**排查**:
```batch
REM 检查 ZIP 是否完整
"C:\Program Files\7-Zip\7z.exe" t Firefox-xxx.zip

REM 检查 setup.exe 是否可执行
setup.exe /? 2>&1 | findstr "Usage"

REM 检查 SFX 存根
dir other-licenses\7zstub\firefox\7zSD.Win32.sfx
```

**解决方案**: 重新构建每一步，确保所有文件完整。

---

## 6. 环境与工具链问题

### 6.1 dxcompiler.dll 缺失

**症状**:
```
WARNING: dxcompiler.dll not found, WebGPU will be disabled
```

**影响**: WebGPU 功能不可用，但不影响安装器打包。

**解决方案**:  
如果不需要 WebGPU，可以忽略此警告。如需修复，可从 Windows SDK 或 DirectX 编译器中获取 `dxcompiler.dll`。

---

### 6.2 VS 开发环境未激活

**症状**:
```
'cl' is not recognized...
'link' is not recognized...
```

**原因**: 没有运行 `vcvarsall.bat`。

**解决方案**:

```batch
call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvarsall.bat" x64
```

---

### 6.3 PATH 设置顺序问题

**症状**:  
虽然安装了 NSIS 和 7-Zip，但 configure 检测不到。

**原因**:  
Firefox 的 `mozconfig` 中可能设置了 `export PATH`，覆盖了已有的 PATH。

**解决方案**:  
在 `mozconfig` 中**追加**而不是覆盖 PATH：

```bash
export PATH="${PATH}:/c/Program Files (x86)/NSIS/Bin:/c/Program Files/7-Zip"
```

同时确保系统环境变量中也有这些路径。

---

## 7. 快速诊断流程图

```
问题: Firefox 安装器(SETUP.EXE)构建失败
│
├─ 检查点 1: configure 通过了?
│  ├─ 否 → 检查 mozconfig + 环境变量
│  │    ├─ MOT_WINDOWS_APP_SDK_DIR 设置了?
│  │    ├─ MOZ_WINDOWS_RS_DIR 设置了?
│  │    ├─ PATH 中有 NSIS\Bin?
│  │    └─ PATH 中有 7-Zip? (需 7zz.exe)
│  │
│  └─ 是 → 检查 configure 输出中:
│       ├─ makensis... found? → 否 → 安装/配置 NSIS
│       ├─ 7z... found?       → 否 → 复制 7z→7zz + 重配
│       └─ 都找到了 → 下一步
│
├─ 检查点 2: build-backend 运行了?
│  ├─ 否 → python mach build-backend
│  └─ 是 → 检查 obj/browser/installer/windows/Makefile
│       ├─ 不存在 → 重跑 build-backend
│       └─ 存在 → 下一步
│
├─ 检查点 3: helper.exe (uninstaller) 构建成功?
│  ├─ 否 → 在 VS 环境中: mozmake -C obj/b/i/w uninstaller
│  └─ 是 → 下一步
│
├─ 检查点 4: setup.exe 构建成功?
│  ├─ 否 → 在 VS 环境中: mozmake -C obj/b/i/w
│  └─ 是 → 确认 obj/b/i/w/instgen/setup.exe 存在
│
├─ 检查点 5: ZIP 包准备好了?
│  ├─ 需要中文? → 先 build langpack-zh-CN
│  │              → 解压 ZIP, 添加 langpack, 重新压缩
│  └─ 准备好了 → 下一步
│
└─ 检查点 6: repackage 成功?
   ├─ 错误: KeyError '7Z' → 重新 configure (确保 7zz 在 PATH)
   ├─ 错误: 找不到 setup.exe → 检查 --setupexe 路径
   └─ 成功 → 生成 Firefox-xxx-Setup.exe 🎉
```

---

## 附录: 常见错误码速查

| 错误 | 原因 | 章节 |
|------|------|------|
| `checking for makensis... not found` | NSIS 未安装/不在 PATH | [1.1](#11-makensis-未找到-checking-for-makensis-not-found) |
| `checking for 7z... not found` | 需要 7zz.exe | [1.2](#12-7z-未找到-checking-for-7z-not-found) |
| `KeyError: '7Z'` | configure 未检测到 7z | [3.1](#31-keyerror-7z) |
| `W: Build argument ... ignored` | mach build 不支持深层子目录 | [2.1](#21-mach-build-不能构建子目录) |
| `Missing file(s): bin/uninstall/helper.exe` | uninstaller 未构建 | [2.5](#25-mozmake-package-失败) |
| `No such file or directory` | Makefile 未生成或路径错误 | [1.5](#15-configure-后缺少-browserinstallerwindows-makefile) |
| `Windows App SDK dir not present` | 缺少 MOZ_WINDOWS_APP_SDK_DIR | [1.3](#13-moz_windows_app_sdk_dir-未设置) |
| `Windows RS directory not present` | 缺少 MOZ_WINDOWS_RS_DIR | [1.4](#14-moz_windows_rs_dir-未设置) |
| `cl.exe not found` | VS 环境未激活 | [6.2](#62-vs-开发环境未激活) |
| 安装后仍为英文 | langpack 未正确添加 | [4.2](#42-langpack-未在安装器中使用) |
