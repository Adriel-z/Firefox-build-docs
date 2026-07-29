# Firefox Build Docs — Firefox 编译文档集

> 将 Firefox 从源码编译为可运行的 Windows x64 安装包的全流程文档、脚本和日志。
>
> **项目**: Firefox 154.0b3 (DevEdition) · Windows x64 · clang-cl 工具链  
> **构建者**: [@Adriel-z](https://github.com/Adriel-z)  
> **仓库**: [Firefox-build-docs](https://github.com/Adriel-z/Firefox-build-docs)

---

## 目录结构

```
build-docs/                     # ← 本仓库根目录
│
├── 01-build-guide.md           # 编译指南
├── 02-build-manual.md          # 用户手册
├── 03-troubleshooting.md       # 编译问题排查
├── 04-build-scripts.md         # 脚本参考文档
├── 05-installer-packaging-guide.md  # NSIS 安装器打包指南
├── 06-installer-troubleshooting.md  # 安装器打包问题详解
├── 07-ai-compile-guide.md      # AI 编译指南
│
├── build_installer_nsis.bat    # NSIS 安装器构建批处理
├── make_official_installer.bat # 官方安装器制作批处理
├── mozconfig                   # Firefox 编译配置
│
├── README.md                   # 本文档
│
├── Firefox-154.0b3-win64-Setup.exe      # 编译产物：英文安装器
├── Firefox-154.0b3-win64.zip            # 编译产物：英文 ZIP 版
├── Firefox-154.0b3-zh-CN-Setup.exe      # 编译产物：中文安装器
├── Firefox-154.0b3-zh-CN.zip            # 编译产物：中文 ZIP 版
│
├── scripts/                    # 构建辅助脚本
│   ├── build_firefox.ps1
│   ├── build_firefox_devedition.ps1
│   ├── _build_inner.bat
│   ├── run_mach.bat
│   ├── run_mach_build.bat
│   └── start_build_bg.ps1
│
├── logs/                       # 构建日志归档
│   ├── BUILD_RECORD.md         # 构建记录总表
│   ├── configure_out.txt       # configure 完整输出
│   ├── build_output.txt        # mach build 完整输出
│   ├── vs_env.txt              # VS Build Tools 环境验证
│   └── ...                     # 共 30+ 个日志文件
│
└── examples/                   # 示例压缩包（Release 发布）
    ├── firefox-source.zip      # Firefox 源码包 (1.4 GB)
    ├── obj-firefox.zip         # 完整构建输出 (13 GB)
    └── obj-firefox-dist.zip    # 可分发 build 产物 (361 MB)
```

---

## 一、文档文件详解

### 01-build-guide.md — 编译指南

> **由来**: 本项目的起点文档，从零记录编译 Firefox 的全过程。  
> **含义**: Firefox 编译的标准化操作流程（SOP）。  
> **用法**: 新手开发者从头阅读，了解环境准备、工具链安装、源码获取、编译配置和执行的每一步。

**内容要点**:
- 硬件要求（建议 8 核 CPU / 16 GB 内存 / SSD）
- 软件依赖安装步骤（VS Build Tools、MozillaBuild、Rust、LLVM 等）
- Firefix 源码获取方式（Mercurial / Git 镜像）
- `mozconfig` 配置编写方法
- 执行 `mach build` 及后续验证
- 增量编译技巧

### 02-build-manual.md — 用户手册

> **由来**: 编译成功后编写的产物使用说明。  
> **含义**: 面向"已编译 Firefox"的开发者的参考手册。  
> **用法**: 了解 `obj-firefox/dist/` 目录结构、产物文件用途、调试方式、打包方法。

**内容要点**:
- 编译产物目录结构详解（`bin/`、`include/`、`lib/`）
- `firefox.exe` 参数说明
- 调试日志启用方法
- 语言包集成方式

### 03-troubleshooting.md — 编译问题排查

> **由来**: 实际编译过程中遇到的 7 个关键问题及其解决方案的记录。  
> **含义**: 踩坑实录，避免后人重复踩坑。  
> **用法**: 编译出错时按图索骥查找对应问题的解决方法。

**覆盖的问题**:

| # | 问题 | 阶段 | 解决方法 |
|---|------|------|----------|
| 1 | NSPR `PRInt32*` 与 `LPDWORD` 类型不兼容 | 编译 | `CFLAGS += -Wno-incompatible-pointer-types` |
| 2 | `MOZILLABUILD` 尾随空格 | 环境 | 检查 env 值并清理多余空格 |
| 3 | `nmhproxy/module.ver` 缺失 | 编译 | 手动创建占位文件 |
| 4 | Git 无提交历史导致 `create_rc.py` 失败 | 编译 | `git commit --allow-empty` |
| 5 | `MOZ_WINDOWS_APP_SDK_DIR` 指向错误 | configure | 创建 stub 目录 |
| 6 | `dxcompiler.dll` 缺失 → WebGPU 禁用 | configure | 可忽略（不影响功能） |
| 7 | 后台进程输出捕获 | 构建流程 | 改用前台执行 |

### 04-build-scripts.md — 脚本参考文档

> **由来**: 整理 `scripts/` 目录中所有脚本的详细说明。  
> **含义**: 自动化脚本的官方参考手册，与 `scripts/` 目录一一对应。  
> **用法**: 需要修改或理解构建脚本时查阅。

详见下文"脚本文件详解"部分。

### 05-installer-packaging-guide.md — NSIS 安装器打包指南

> **由来**: Firefox 编译成功后，制作 Windows 安装器的完整指南。  
> **含义**: 从二进制产物到 `.exe` 安装包的技术流程。  
> **用法**: 按章节依次执行 `mach configure` → `mozmake uninstaller` → `mozmake setup.exe` → `mach repackage`。

**核心流程**:

```
mach configure → 检测 NSIS/7z → ok
    ↓
mozmake uninstaller → 生成 helper.exe
    ↓
mozmake setup.exe  → 生成 setup.exe (NSIS 编译的安装器核心)
    ↓
mach repackage     → 组合 ZIP + setup.exe + SFX stub → 最终 Setup.exe
```

### 06-installer-troubleshooting.md — 安装器打包问题详解

> **由来**: NSIS 安装器打包过程中遇到的所有已知问题的详细记录。  
> **含义**: NSIS 打包的故障排除百科全书。  
> **用法**: 打包失败时按阶段（Configure / Build / Repackage / Langpack）查找问题。

**覆盖 20+ 个已知问题**，含症状、原因、排查步骤、解决方案。附快速诊断流程图。

### 07-ai-compile-guide.md — AI 编译指南

> **由来**: 使用 AI 编程助手（以 CodeBuddy 为例）指挥 AI 编译 Firefox 的实践指南。  
> **含义**: 将人工编译经验转化为 AI Prompt 的模板和方法论。  
> **用法**: 使用 AI 编译 Firefox 前阅读本文，复制指令模板并按要求调整参数。

**特色内容**:
- 用户准备工作清单（15 项必装软件和依赖）
- 分级指令模板（最简 / 完整 / 分步）
- **15 个需规避的坑点**及其规避方式
- 完整依赖清单和环境变量检查命令
- 功能特性速查表和 AI 最佳实践

---

## 二、配置文件

### mozconfig — Firefox 编译配置

> **由来**: Firefox 构建系统（`mach`）的编译选项配置文件。  
> **含义**: 定义了编译目标、优化级别、启用/禁用的功能模块、工具链选择。  
> **用法**: 放置于 Firefox 源码根目录，`mach configure` 时自动读取。

**关键配置项**:

| 配置 | 值 | 作用 |
|------|----|------|
| `--enable-application` | `browser` | 编译 Firefox Desktop |
| `--with-toolchain-prefix` | `clang-cl` | 使用 LLVM/clang-cl 编译器 |
| `--enable-optimize` | — | 启用 Release 优化 |
| `--disable-debug` | — | 关闭调试符号（加速编译） |
| `--disable-crashreporter` | — | 关闭崩溃报告（加速） |
| `--disable-tests` | — | 不编译测试（加速） |
| `MOZ_WINDOWS_APP_SDK_DIR` | `winappsdk_stub` | Windows App SDK 存根目录 |
| `MOZ_WINDOWS_RS_DIR` | `windows-0.62.2` | Windows Rust crate 路径 |
| `CFLAGS` | `-Wno-incompatible-pointer-types` | 屏蔽 NSPR 类型不兼容错误 |

---

## 三、批处理文件

### build_installer_nsis.bat

> **由来**: 自动化 NSIS 安装器制作全流程的一键脚本。  
> **含义**: 覆盖 "VS 环境激活 → 构建 helper.exe → 构建 setup.exe → 最终 repackage" 的完整自动化。  
> **用法**: 在 Firefox 编译完成后，在 VS Build Tools 环境下直接运行。

**执行步骤**:
1. 调用 `vcvarsall.bat x64` 激活 VS 编译环境
2. 设置 PATH（含 NSIS、LLVM、MSYS2、Rust、Python 等）
3. 执行 `mozmake uninstaller` 构建 `helper.exe`
4. 执行 `mozmake instgen\setup.exe` 构建安装器核心
5. 执行 `python mach repackage` 组合最终安装器
6. 输出文件路径和文件大小验证

### make_official_installer.bat

> **由来**: 用 MozillaBuild 环境完成 NSIS 安装器制作的备用脚本。  
> **含义**: 与 `build_installer_nsis.bat` 功能相同，但基于 MozillaBuild 的环境进行 configure/build-backend 操作。  
> **用法**: 在 `build_installer_nsis.bat` 在非 MozillaBuild 环境中遇到问题时使用。

**特点**: 运行完整 `mach configure` + `mach build-backend`，确保 NSIS Makefile 生成正确。

---

## 四、日志文件 (`logs/`)

所有日志均来自实际的 Firefox 构建过程，**未经任何清理或编辑**，保留了完整的原始输出。这是理解构建行为、排查问题的第一手资料。

### 日志总览

| 文件 | 大小 | 内容 | 对应阶段 |
|------|------|------|----------|
| `BUILD_RECORD.md` | — | **构建记录总表**：所有命令序列、结果、产物路径 | 全部 |
| `configure_out.txt` | 大 | `mach configure` 完整输出 | Configure |
| `fresh_configure.txt` | 大 | 全新环境下的 configure 输出 | Configure |
| `configure_test.txt` | — | 快捷 configure 测试输出 | Configure |
| `build_output.txt` | 非常大 | `mach build` 完整编译输出（含 4h+ 编译过程） | Build |
| `build_backend_log.txt` | — | `mach build-backend` 输出 | Build-backend |
| `build_backend2_log.txt` | — | 第二次 build-backend 输出 | Build-backend |
| `vs_env.txt` | — | VS Build Tools 环境验证结果 | 环境检查 |
| `build_installer_log.txt` | — | 首次 NSIS 安装器构建输出 | Installer |
| `build_installer2_log.txt` | — | 第二次安装器构建输出 | Installer |
| `build_installer3_log.txt` | — | 第三次安装器构建输出（含重试） | Installer |
| `build_installer_final_log.txt` | — | 最终成功的安装器构建输出 | Installer |
| `build_uninstaller_log.txt` | — | `mozmake uninstaller` 构建输出 | Uninstaller |
| `nsis_configure_log.txt` | — | NSIS 模式 configure 输出（首次） | Configure+NSIS |
| `nsis_configure_clean_log.txt` | — | 清理后的 NSIS configure 输出 | Configure+NSIS |
| `nsis_configure_final_log.txt` | — | 最终成功的 NSIS configure 输出 | Configure+NSIS |
| `nsis_configure3_log.txt` | — | NSIS configure 第三次尝试 | Configure+NSIS |
| `nsis_backend_log.txt` | — | NSIS 模式 build-backend 输出 | Build-backend+NSIS |
| `nsis_package_log.txt` | — | NSIS 打包日志 | Packaging |
| `nsis_package2_log.txt` | — | 第二次 NSIS 打包日志 | Packaging |
| `nsis_package_final_log.txt` | — | 最终 NSIS 打包日志 | Packaging |
| `reconfigure_log.txt` | — | 重新 configure 输出 | Reconfigure |
| `reconfigure2_log.txt` | — | 第二次重新 configure 输出 | Reconfigure |
| `reconfigure3_log.txt` | — | 第三次重新 configure 输出 | Reconfigure |
| `reconfigure_no_nsis_log.txt` | — | 不带 NSIS 的重新 configure 输出 | Reconfigure |
| `repackage_out.txt` | — | `mach repackage` 打包输出 | Repackage |
| `package_zip_log.txt` | — | ZIP 打包日志 | Package |
| `final_backend_log.txt` | — | 最终 build-backend 输出 | Build-backend |
| `final_backend2_log.txt` | — | 最终第二次 build-backend 输出 | Build-backend |

### 日志命名规范

```
{阶段}_{尝试次数/状态}.txt
```

- `configure_` — 编译配置阶段
- `build_` — 实际编译或构建阶段
- `nsis_` — 与 NSIS 安装器相关的操作
- `reconfigure_` — 重新配置
- `repackage_` — 最终安装器打包
- `final_` — 最终成功的版本
- `clean` / `test` — 特殊模式的输出

### 如何阅读日志

1. **先看 `BUILD_RECORD.md`** — 了解整体流程和命令序列
2. **找到对应阶段的日志** — 根据你想排查的阶段选择日志文件
3. **关注 `ERROR:` 和 `WARNING:` 关键字** — 大部分问题会有明确的错误标记
4. **`build_output.txt` 最大** — 保存了 4 小时的完整编译输出，搜索特定的错误信息时可使用 `findstr`

---

## 五、构建脚本 (`scripts/`)

这些脚本实现了 Firefox 编译的自动化，按复杂度和使用场景分为三个层次。

### 脚本关系图

```
┌─ build_firefox_devedition.ps1 ─────────────────────────────┐
│  完整自动化：检查工具链 → 获取源码 → 配置 → 编译           │
│  用途：首次从零开始编译 Firefox                             │
└────────────────────────────────────────────────────────────┘

┌─ build_firefox.ps1 ────────────────────────────────────────┐
│  简化版：假设工具链已配好，直接从配置开始                    │
│  用途：已有经验后快速重建                                    │
└────────────────────────────────────────────────────────────┘

┌─ run_mach_build.bat ──→ _build_inner.bat ──→ mach build ──┐
│  批处理层：在 MozillaBuild 环境调用 mach 执行编译           │
│  用途：轻量级编译启动，适合调试                              │
├─ run_mach.bat ──→ mach [任意命令] ─────────────────────────┐
│  通用 mach 包装器，可执行任何 mach 子命令                   │
├─ start_build_bg.ps1 ──→ 后台启动构建 ──────────────────────┐
│  后台静默构建启动器，方便不中断终端使用                       │
└────────────────────────────────────────────────────────────┘
```

### 各脚本详解

#### build_firefox_devedition.ps1

> **由来**: 一键式 Firefox 编译全自动化脚本。  
> **含义**: "懒人包"——只要运行这一个脚本，就能自动完成从工具链检查到编译完成的全流程。  
> **用法**: 在 PowerShell 中直接运行。自动检测工具链缺失并给出提示。

**工作流程**:
1. 检查 MozillaBuild → Rust → VS Build Tools → LLVM → Python 等工具链
2. 如未获取源码则自动 `git clone`（需提前配置好 Git 镜像）
3. 自动创建 `mozconfig` 并放置到源码目录
4. 调用 `mach bootstrap` → `mach configure` → `mach build`
5. 编译完成后输出产物路径

**适用场景**: 首次编译 Firefox 的新手、需要快速搭建开发环境。

#### build_firefox.ps1

> **由来**: 完整版脚本的精简版本。  
> **含义**: 假设所有工具链和源码已就绪，仅执行编译部分。  
> **用法**: `.\build_firefox.ps1 -SourceDir "C:\path\to\firefox-source"`。

**与完整版的区别**:
- 不检查工具链
- 不获取源码
- 不创建 mozconfig（需要事先准备好）

**适用场景**: 已有开发环境、只需要重新编译。

#### _build_inner.bat

> **由来**: 编译核心执行器。  
> **含义**: 被其他脚本调用的内部模块，不设计为直接使用。  
> **用法**: 由 `run_mach_build.bat` 或 `start_build_bg.ps1` 自动调用。

**功能**:
- 设置 `MOZILLABUILD` 环境变量
- 切换到 Firefox 源码目录
- 调用 `mach build 2>&1` 并重定向输出

#### run_mach.bat

> **由来**: `mach` 命令的通用包装器。  
> **含义**: 在 MozillaBuild 环境中执行任意 `mach` 命令的便捷入口。  
> **用法**: `run_mach.bat build`、`run_mach.bat configure`、`run_mach.bat mochitest` 等。

**特点**: 自动加载 MozillaBuild 的 `moztools` 和 `msys` 环境，确保 `mach` 有正确的运行时环境。

#### run_mach_build.bat

> **由来**: 编译专用启动脚本。  
> **含义**: 对 `run_mach.bat` 的进一步封装，自动调用 `_build_inner.bat` 并等待完成。  
> **用法**: 双击运行或 `.\run_mach_build.bat`。

#### start_build_bg.ps1

> **由来**: 后台静默编译启动器。  
> **含义**: 以不阻塞终端的方式在后台启动构建。  
> **用法**: `.\start_build_bg.ps1`，构建日志自动保存到 `logs/` 目录。

**特点**:
- 使用 `Start-Job` 或 `Start-Process -NoNewWindow` 后台执行
- 适合需要同时做其他工作的场景
- 日志保存到文件而非终端

---

## 六、示例文件 (`examples/`)

这些是 Firefox 编译过程的完整打包文件，发布于 GitHub Releases。

| 文件 | 大小 | 内容 | 说明 |
|------|------|------|------|
| `obj-firefox-dist.zip` | 361 MB | **可独立运行的编译产物** | Firefox 的 `dist/` 目录，包含 `firefox.exe`、`xul.dll`、所有库和资源文件 |
| `firefox-source.zip` | 1.4 GB | **Firefox 154.0b3 完整源码** | 从 Mercurial 获取的完整源码快照，可直接用于编译 |
| `obj-firefox.zip` | 13 GB | **完整构建输出** | `obj-firefox/` 目录所有文件，包含中间文件和最终产物（因体积过大未上传 GitHub） |

---

## 七、编译产物

以下文件是 Firefox 编译完成后通过 NSIS 打包生成的最终安装包：

| 文件 | 大小 | 说明 |
|------|------|------|
| `Firefox-154.0b3-win64-Setup.exe` | 72 MB | 英文版 Firefox 安装器 |
| `Firefox-154.0b3-zh-CN-Setup.exe` | 72 MB | 简体中文版 Firefox 安装器 |
| `Firefox-154.0b3-win64.zip` | 106 MB | 英文版 Firefox ZIP（便携版） |
| `Firefox-154.0b3-zh-CN.zip` | 104 MB | 简体中文版 Firefox ZIP（便携版） |

这些文件发布于 GitHub Releases，可直接下载使用。

---

## 八、如何使用这套文档

### 如果你是新手

```
阅读顺序：
01-build-guide.md      → 了解完整编译流程
    ↓
07-ai-compile-guide.md → 如果你想用 AI 协助编译
    ↓
scripts/build_firefox_devedition.ps1 → 一键开始编译
```

### 如果你遇到编译错误

```
03-troubleshooting.md  → 搜索你的错误信息
    ↓
logs/BUILD_RECORD.md   → 查看我们当时遇到相同问题的解决过程
    ↓
logs/对应的日志文件    → 对比输出，找出差异
```

### 如果你要制作安装器

```
05-installer-packaging-guide.md → 按步骤操作
    ↓
06-installer-troubleshooting.md → 遇到问题时查阅
    ↓
build_installer_nsis.bat        → 一键完成打包
```

---

## 九、隐私说明

本仓库中所有文件已做隐私清洗：
- 用户名路径 (`C:\Users\...`) → 替换为 `[USER]`
- 不包含密码、Token、API 密钥等敏感信息
- 日志为原始构建输出，仅路径做打码处理

---

## 许可证

本项目文档和脚本采用 MIT License 开源。

Firefox 源码版权归 Mozilla 基金会所有，本仓库的 `firefox-source.zip` 仅用于归档和学习目的。
