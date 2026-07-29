# 编译脚本参考文档

本文档说明项目中所有构建脚本的用途、参数、工作流程和依赖关系。

---

## 脚本总览

| 脚本 | 类型 | 用途 | 依赖 |
|------|------|------|------|
| `build_firefox_devedition.ps1` | PowerShell | 完整构建：下载 + 配置 + 编译 Firefox Developer Edition | MozillaBuild, VS 2022, LLVM, Rust |
| `build_firefox.ps1` | PowerShell | 简化版构建脚本（仅编译） | 同上的工具链 |
| `_build_inner.bat` | Batch | 内部构建执行器：设置环境变量 + 调用 mach build | 工具链已安装 |
| `run_mach_build.bat` | Batch | 主构建启动脚本：调用 `_build_inner.bat` | `_build_inner.bat` |
| `run_mach.bat` | Batch | 通用 mach 命令包装器 | MozillaBuild |
| `start_build_bg.ps1` | PowerShell | 后台静默构建启动器 | `_build_inner.bat` |

---

## 1. `build_firefox_devedition.ps1` — 完整构建脚本

### 用途

从源码获取到编译完成的完整自动化脚本。

### 工作流程

```
1. 检查工具链
   ├─ MozillaBuild 路径
   ├─ VS Build Tools / cl.exe
   ├─ LLVM / clang-cl.exe
   ├─ Rust / rustc
   └─ NASM / nasm
   │
2. 设置环境变量
   ├─ MOZILLABUILD, VSINSTALLDIR, VCINSTALLDIR
   ├─ PATH 扩展（LLVM, Rust, MSVC, MozillaBuild）
   └─ MOZ_WINDOWS_APP_SDK_DIR, MOZ_WINDOWS_RS_DIR
   │
3. 获取源码
   ├─ 安装 Mercurial（pip install mercurial）
   ├─ hg clone https://hg.mozilla.org/mozilla-unified
   └─ 创建 mozconfig
   │
4. configure + build
   ├─ python mach configure
   └─ python mach build
   │
5. 输出结果
   └─ 打印成功/失败信息
```

### 关键环境变量

```powershell
$env:MOZILLABUILD = "C:\mozilla-build"                    # 无尾随空格！
$env:VSINSTALLDIR = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools"
$env:VCINSTALLDIR = "$env:VSINSTALLDIR\VC"
# Windows App SDK → stub 目录，而非 windows-rs
$env:MOZ_WINDOWS_APP_SDK_DIR = "$PSScriptRoot\firefox-source\winappsdk_stub"
$env:MOZ_WINDOWS_RS_DIR = "$PSScriptRoot\windows-rs\windows-0.62.2"
```

---

## 2. `build_firefox.ps1` — 简化构建脚本

### 用途

假设源码已存在，仅执行 configure + build 的简化版本。

### 工作流程

与 `build_firefox_devedition.ps1` 类似，但跳过源码下载步骤。直接进入：

```
1. 检查工具链
2. 设置环境变量
3. cd firefox-source
4. python mach configure
5. python mach build
```

---

## 3. `_build_inner.bat` — 内部构建执行器

### 用途

被其他脚本调用，执行**实际的编译命令**。负责设置所有环境变量并调用 `python mach build`。

### 完整内容

```batch
@echo off
setlocal

:: 设置 MozillaBuild（注意：等号后不可有空格！）
set MOZILLABUILD=C:\mozilla-build

:: VS Build Tools
set VSINSTALLDIR=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools
set VCINSTALLDIR=%VSINSTALLDIR%\VC

:: 扩展 PATH
set PATH=%MOZILLABUILD%\msys2\usr\bin;%MOZILLABUILD%\bin;%PATH%
set PATH=%VSINSTALLDIR%\VC\Tools\MSVC\14.44.35207\bin\Hostx64\x64;%PATH%
set PATH=C:\Program Files\LLVM\bin;%PATH%
set PATH=%USERPROFILE%\.cargo\bin;%PATH%

:: Windows App SDK（必须指向正确的 stub 目录）
set MOZ_WINDOWS_APP_SDK_DIR=C:\Users\[USER]\CodeBuddy\20260724142515\firefox-source\winappsdk_stub

:: Windows RS
set MOZ_WINDOWS_RS_DIR=C:\Users\[USER]\CodeBuddy\20260724142515\windows-rs\windows-0.62.2

:: 切换到源码目录
cd /d C:\Users\[USER]\CodeBuddy\20260724142515\firefox-source 2>nul
if %ERRORLEVEL% NEQ 0 (
    echo ERROR: Cannot find firefox-source directory!
    exit /b 1
)

:: 执行构建
echo Building Firefox...
python mach build -j8
exit /b %ERRORLEVEL%
```

### 输出重定向方式

被后台脚本调用时，通过 cmd 级别的重定向捕获输出：

```batch
_build_inner.bat > build_output.txt 2>&1
```

---

## 4. `run_mach_build.bat` — 主构建启动脚本

### 用途

用户手动运行 Firefox 编译的主要入口。设置所有必要环境变量后调用 `mach build`。

### 工作流程

```
1. 设置 MOZILLABUILD、VSINSTALLDIR 等环境变量
2. 设置 MOZ_WINDOWS_APP_SDK_DIR 和 MOZ_WINDOWS_RS_DIR
3. 扩展 PATH（MozillaBuild, MSVC, LLVM, Rust, NASM）
4. 切换到 firefox-source 目录
5. 运行 python mach build
```

---

## 5. `run_mach.bat` — mach 命令包装器

### 用途

通用的 `mach` 命令入口。与 `run_mach_build.bat` 类似但更通用，可以执行任何 `mach` 子命令（如 `mach run`、`mach test`）。

### 使用方法

```bash
# 编译
run_mach build

# 运行
run_mach run

# 配置
run_mach configure

# 测试
run_mach test path/to/test
```

---

## 6. `start_build_bg.ps1` — 后台构建启动器

### 用途

在静默后台执行 Firefox 编译，输出写入 `build_output.txt`，便于远程或非交互式使用。

### 实现原理

使用 .NET 的 `System.Diagnostics.Process` API（而非 PowerShell 的 `Start-Process` cmdlet）启动子进程，更可靠地处理输出重定向：

```powershell
$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = "cmd.exe"
$psi.Arguments = "/c `"$buildScriptPath > `"$logPath`" 2>&1`""
$psi.UseShellExecute = $false
$psi.CreateNoWindow = $true
$proc = [System.Diagnostics.Process]::Start($psi)
```

### 监控方式

```powershell
# 检查进程是否在运行
Get-Process -Name cmd -ErrorAction SilentlyContinue

# 查看构建输出（尾部）
Get-Content build_output.txt -Tail 50 -Wait

# 查看 CPU 使用率
Get-Process -Name python,clang-cl,rustc,lld-link | 
    Select-Object Name, CPU, WorkingSet64
```

---

## 脚本调用关系图

```
用户手动运行
  ├─ run_mach_build.bat → 直接调用 mach build
  └─ run_mach.bat [command] → 调用 mach [command]

后台静默运行
  └─ start_build_bg.ps1
       └─ [.NET Process API]
            └─ cmd.exe /c _build_inner.bat > build_output.txt 2>&1

完整自动化
  └─ build_firefox_devedition.ps1
       └─ 内置逻辑（不依赖外部脚本）
```

## 依赖工具链检查清单

```
✓ MozillaBuild @ C:\mozilla-build
✓ VS Build Tools @ C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools
  └─ MSVC   @ VC\Tools\MSVC\14.44.35207\bin\Hostx64\x64\cl.exe
✓ LLVM     @ C:\Program Files\LLVM\bin\clang-cl.exe
✓ Rust     @ %USERPROFILE%\.cargo\bin\rustc.exe
✓ NASM     @ C:\mozilla-build\bin\nasm.exe
✓ Python   @ C:\mozilla-build\python3\python.exe
✓ Mercurial @ %USERPROFILE%\AppData\Local\Programs\Python\Python3x\Scripts\hg.exe
```
