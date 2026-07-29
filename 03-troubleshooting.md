# Firefox 编译问题排查与解决方法

本文档记录了在编译 Firefox 154.0b3（Windows x64, clang-cl）过程中遇到的 **7 个关键问题** 及其解决方法。

| # | 问题 | 阶段 | 严重程度 |
|---|------|------|----------|
| 1 | NSPR `PRInt32*` 与 `LPDWORD` 类型不兼容（13 处） | 编译 | ❌ 致命 |
| 2 | `MOZILLABUILD` 环境变量尾随空格 | 环境 | ❌ 致命 |
| 3 | `nmhproxy/module.ver` 文件缺失 | 编译 | ❌ 致命 |
| 4 | Git 仓库无提交历史导致 `create_rc.py` 失败 | 编译 | ❌ 致命 |
| 5 | `MOZ_WINDOWS_APP_SDK_DIR` 指向错误 | configure | ❌ 致命 |
| 6 | `dxcompiler.dll` 缺失导致 WebGPU 被禁用 | configure | ⚠️ 警告 |
| 7 | 后台进程输出捕获问题 | 构建流程 | ❌ 致命 |

---

## 问题 #1：NSPR `PRInt32*` 与 `LPDWORD` 类型不兼容

### 错误信息

```
error: incompatible pointer types passing 'PRInt32 *' (aka 'int *') 
       to parameter of type 'LPDWORD' (aka 'unsigned long *')
```

### 涉及文件（4 个源文件，13 处）

- `nsprpub/pr/src/md/windows/w95sock.c` — 3 处
- `nsprpub/pr/src/md/windows/ntmisc.c` — 1 处
- `nsprpub/pr/src/io/prsocket.c` — 2 处
- `nsprpub/pr/src/md/windows/ntio.c` — 7 处

### 原因

在 x64 Windows 上，`int` 和 `long` 大小相同但类型不同。`LPDWORD` = `unsigned long *`，`PRInt32` = `int`。clang-cl 强制类型检查，不允许 `int*`→`unsigned long*` 的隐式转换。在旧版 MSVC 中此问题不暴露，因为其类型检查较宽松。

### 解决方法

#### (a) 声明变量为正确类型（w95sock.c, ntio.c）

```c
// 修复前
PRInt32 result;
ioctlsocket(sock, FIONREAD, &result);  // 参数应 u_long*

// 修复后
u_long result;
ioctlsocket(sock, FIONREAD, &result);
```

#### (b) `WSAIoctl` 调用（w95sock.c）

```c
// 修复前
PRInt32 dwBytes;
WSAIoctl(s, ..., (LPDWORD)&dwBytes);

// 修复后
DWORD dwBytes;
WSAIoctl(s, ..., &dwBytes);  // 无需强制转换
```

#### (c) `GetExitCodeProcess` 调用（ntmisc.c）

```c
// 修复前
PRInt32 exitCode;
GetExitCodeProcess(proc, (LPDWORD)&exitCode);

// 修复后
DWORD dwExitCode;
GetExitCodeProcess(proc, &dwExitCode);
*exitCode = dwExitCode;
```

#### (d) `GetOverlappedResult` 调用（prsocket.c）

```c
// 修复前
PRInt32 rvSent;
GetOverlappedResult((HANDLE)fd, &ov, &rvSent, TRUE);

// 修复后
DWORD rvSent;
GetOverlappedResult((HANDLE)fd, &ov, &rvSent, TRUE);
```

#### (e) `WriteFile/ReadFile` 调用（ntio.c）

```c
// 修复前（WriteFile 变体1）
int bytes;
WriteFile(fd, buf, sizeof(buf), &bytes, &ov);

// 修复后
DWORD bytes;
WriteFile(fd, buf, sizeof(buf), &bytes, &ov);
```

```c
// 修复前（WriteFile 变体2 - 非继承路径）
int bytes;
WriteFile(fd, buf, sizeof(buf), &bytes, NULL);

// 修复后（使用新变量避免冲突）
DWORD bytesWritten;
WriteFile(fd, buf, sizeof(buf), &bytesWritten, NULL);
```

```c
// ReadFile / TransmitFile / AcceptEx 调用
// 修复前: int bytes
// 修复后: DWORD bytes
```

### 预防

在 `mozconfig` 中添加抑制警告（治标不治本）：
```
export CFLAGS="-Wno-incompatible-pointer-types"
export CXXFLAGS="-Wno-incompatible-pointer-types"
```

---

## 问题 #2：`MOZILLABUILD` 环境变量尾随空格

### 错误

```
'python' 不是内部或外部命令，也不是可运行的程序或批处理文件。
```

### 原因

`MOZILLABUILD` 被设为 `C:\mozilla-build `（末尾有空格），导致拼接出的 Python 路径无效：`C:\mozilla-build \python3\python.exe`。此问题非常隐蔽，因为 `echo %MOZILLABUILD%` 显示内容看似正常。

### 解决

在批处理脚本中显式设置（等号后无空格）：

```batch
set MOZILLABUILD=C:\mozilla-build
```

### 预防

- 环境变量值始终检查尾随空格
- 使用 `set "VAR=C:\path"` 语法（引号包裹）

---

## 问题 #3：`nmhproxy/module.ver` 缺失

### 错误

```
browser/app/nmhproxy/module.rc(20): fatal error RC1015: 
cannot open include file 'module.ver'.
```

### 原因

`browser/app/nmhproxy/module.rc` 通过 `#include "module.ver"` 引入版本信息，但该目录下缺少此文件。`module.ver` 只存在于 `browser/app/` 根目录。

### 解决

```powershell
copy firefox-source\browser\app\module.ver ^
     firefox-source\browser\app\nmhproxy\module.ver
```

### 根本原因

`nmhproxy`（Native Messaging Proxy）是较新添加的组件，在 Release 分支源码包中 `module.ver` 未被正确同步到子目录。

---

## 问题 #4：Git 仓库无提交历史

### 错误

```
fatal: your current branch 'main' does not have any commits yet
```

### 原因

`create_rc.py` 调用 `git log` 获取文件的最早提交时间。如果源码通过 `git clone --depth 1` 获取（浅克隆）或为新初始化的空仓库，则无提交历史。

### 解决

```powershell
cd firefox-source
git add config/milestone.txt
git commit -m "Initial commit for build system"
```

只需要一个提交记录即可。提交什么文件不重要。

### 替代方案

修改 `create_rc.py`，在 `git log` 失败时回退到默认时间戳，或使用 Mercurial 克隆（`hg clone` 不依赖 git 提交历史）。

---

## 问题 #5：`MOZ_WINDOWS_APP_SDK_DIR` 指向错误

### 错误

```
ERROR: Windows App SDK dir not present!
```

### 原因

构建脚本将 `MOZ_WINDOWS_APP_SDK_DIR` 指向了 `windows-rs` 目录。实际需要指向包含 `winappsdk_stub` 的子目录，即源码目录下的 `winappsdk_stub`。

### 解决

```batch
set MOZ_WINDOWS_APP_SDK_DIR=c:\Users\[USER]\CodeBuddy\...\firefox-source\winappsdk_stub
```

该目录结构：
```
winappsdk_stub/
├── Include/     # stub 头文件
└── ...
```

---

## 问题 #6：`dxcompiler.dll` 缺失

### 错误

```
WARNING: Couldn't find dxcompiler.dll. WebGPU disabled by default.
```

### 原因

系统中缺少 DirectX Shader Compiler 动态库（`dxcompiler.dll`），Firefox 构建系统检测不到它，自动禁用 WebGPU 支持。

### 影响

非阻塞性**警告**（不影响编译成功）。WebGPU API 在编译产物中不可用。

### 解决

1. 下载 [DirectX Shader Compiler 发布包](https://github.com/microsoft/DirectXShaderCompiler/releases)
2. 在 `mozconfig` 中指定路径：
   ```
   ac_add_options --with-dxcompiler-dll=C:\path\to\dxcompiler.dll
   ```
   或将 DLL 放入系统 PATH 目录。

### 是否必须

**非必须**。Firefox 可以在没有 WebGPU 的情况下正常运行。WebGPU 是较新的图形 API，仅影响 WebGPU 渲染或 Compute Shader 相关的 Web 功能。

---

## 问题 #7：后台进程输出捕获问题

### 现象

启动后台构建后，`build_output.txt` 始终为空，但任务管理器显示进程大量占用 CPU。

### 原因

PowerShell 的 `Start-Process` 与 `RedirectStandardOutput` 的组合存在问题：

```powershell
# 问题代码：输出空文件
$proc = Start-Process -FilePath "cmd.exe" -ArgumentList $args ^
    -RedirectStandardOutput "build_output.txt" -NoNewWindow -PassThru
```

在某些 PowerShell 版本中，`RedirectStandardOutput` 虽然创建了文件但没有任何内容写入，因为 `cmd.exe` 内部的子进程（如 `mach build`）的输出未正确重定向。

### 解决

改用两层方案：

1. **`_build_inner.bat`** — 纯 cmd 脚本，管理环境变量和调用 `mach build`，所有输出直接通过 cmd 管道写入日志：

```batch
@echo off
setlocal
set MOZILLABUILD=C:\mozilla-build
set VSINSTALLDIR=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools
set VCINSTALLDIR=%VSINSTALLDIR%\VC
set PATH=%MOZILLABUILD%\msys2\usr\bin;%MOZILLABUILD%\bin;%PATH%
set PATH=%VSINSTALLDIR%\VC\Tools\MSVC\14.44.35207\bin\Hostx64\x64;%PATH%
set PATH=C:\Program Files\LLVM\bin;%PATH%
set PATH=%USERPROFILE%\.cargo\bin;%PATH%

set MOZ_WINDOWS_APP_SDK_DIR=...\firefox-source\winappsdk_stub

cd /d ...\firefox-source 2>nul

python mach build -j8
exit /b %ERRORLEVEL%
```

2. **后台启动脚本** — 使用 `Start-Process -WindowStyle Hidden -PassThru` 启动 `_build_inner.bat`，输出直接通过 cmd 内部的 `>` 管道写入 `build_output.txt`：

```powershell
$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = "cmd.exe"
$psi.Arguments = "/c `"$buildScript > `"$outputFile`" 2>&1`""
$psi.UseShellExecute = $false
$psi.CreateNoWindow = $true
$proc = [System.Diagnostics.Process]::Start($psi)
```

### 关键原则

- **不要**依赖 PowerShell 的 `-RedirectStandardOutput` 来重定向 `cmd.exe` 内部子进程的输出
- **使用** `cmd.exe /c command > file 2>&1` 在 cmd 级别处理输出重定向
- 使用 `[System.Diagnostics.Process]::Start()` API（.NET 原生）替代 `Start-Process` cmdlet，更可靠

---

## 通用排查流程

```
编译失败
  ├─ configure 阶段失败?
  │    ├─ 检查 config.log 末尾的 ERROR 行
  │    ├─ 检查环境变量是否正确（MOZILLABUILD、VSINSTALLDIR、PATH）
  │    └─ 确认工具链版本符合要求
  │
  ├─ 编译阶段失败（C++ 错误）?
  │    ├─ 查看具体错误信息中的文件名和行号
  │    ├─ 第三方代码错误：尝试抑制（CFLAGS += -Wno-error=...）
  │    ├─ NSPR 指针问题：参考问题 #1
  │    └─ 资源文件（.rc）问题：参考问题 #3
  │
  ├─ 编译阶段失败（Python 脚本错误）?
  │    ├─ Git 历史问题：参考问题 #4
  │    ├─ 路径问题：检查脚本中的硬编码路径
  │    └─ 权限问题：以管理员身份运行
  │
  └─ 运行问题（编译成功但无法运行）?
       ├─ 缺少 DLL：检查系统 PATH 或安装对应运行时
       ├─ Profile 冲突：使用 --temp-profile 启动
       └─ 显卡驱动：更新到最新驱动
```
