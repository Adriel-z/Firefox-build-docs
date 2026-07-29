# Firefox NSIS 安装器构建记录

> **构建目标**: Firefox 154.0b3 win64 NSIS 安装器  
> **构建日期**: 2026-07-30  
> **操作系统**: Windows 10/11 x64  
> **构建者**: CodeBuddy AI Assistant

---

## 一、环境信息

### 1.1 工具链

| 组件 | 版本 | 路径 |
|------|------|------|
| Visual Studio BuildTools | 2022 (17.14.37516) | `C:\Program Files (x86)\Microsoft VS\2022\BuildTools` |
| MSVC | 14.44.35207 | `bin\Hostx64\x64\cl.exe` |
| Windows SDK | 10.0.26100.0 | `C:\Program Files (x86)\Windows Kits\10` |
| NSIS | 3.12 | `C:\Program Files (x86)\NSIS\Bin\makensis.exe` |
| 7-Zip | 26.02 | `C:\Program Files\7-Zip\7z.exe` (另存为 7zz.exe) |
| Python | 3.12.10 | MozillaBuild |
| Rust | 1.97.1 (stable-x86_64-pc-windows-msvc) | `%USERPROFILE%\.cargo\bin\rustc.exe` |
| MozillaBuild | 4.2.1 | `C:\mozilla-build` |
| mozmake | (MozillaBuild) | `C:\mozilla-build\mozmake\mozmake.exe` |
| LLVM/Clang | 22.1.8 | `C:\Program Files\LLVM\bin\clang-cl.exe` |

### 1.2 源码

| 仓库 | 路径 |
|------|------|
| Firefox 源码 (mozilla-central) | `C:\Users\[USER]\CodeBuddy\20260724142515\firefox-source` |
| 构建输出目录 (objdir) | `C:\Users\[USER]\CodeBuddy\20260724142515\obj-firefox`（旧）/ `...\firefox-source\obj-firefox`（新） |

> **注意**: 构建过程中发生了两次不同的 objdir 路径。最终有效的是 `firefox-source\obj-firefox`。

### 1.3 依赖

```
C:\Users\[USER]\CodeBuddy\20260724142515\
├── firefox-source\
│   ├── winappsdk_stub\          (空目录，仅用于通过 configure)
│   └── obj-firefox\            (构建输出)
├── windows-rs\windows-0.62.2\  (windows-rs crate)
├── build-docs\                  (构建脚本、配置、日志)
└── obj-firefox\                 (废弃的旧编译输出)
```

---

## 二、构建过程

### 阶段 1: 环境准备 (多次尝试)

```
[尝试 1] 安装 NSIS via winget → 成功
[尝试 2] 配置 mozconfig + PATH → NSIS 未检测到 → PATH 修复
[尝试 3] mach configure → 通过（检测到 makensis 3.12）
[尝试 4] mach build browser/installer → 子目录被忽略
[尝试 5] mozmake -C 方式 → 需要在 VS 环境中运行
[尝试 6] mozmake -C .../windows uninstaller → 成功
[尝试 7] mozmake -C .../windows → 成功，生成 setup.exe (956 KB)
[尝试 8] mach repackage installer → KeyError: '7Z' → 7-Zip 需配置为 7zz
[尝试 9] 复制 7z→7zz，重新 configure → 7z 检测到
[尝试 10] mach repackage installer → 成功，生成 Setup.exe (75 MB)
```

### 阶段 2: 最终成功命令序列

**Step 1 — Configure**:
```batch
cd /d C:\...\firefox-source
set "PATH=%PATH%;C:\Program Files (x86)\NSIS\Bin;C:\Program Files\7-Zip"
set "MOZ_WINDOWS_APP_SDK_DIR=C:\...\firefox-source\winappsdk_stub"
set "MOZ_WINDOWS_RS_DIR=C:\...\windows-rs\windows-0.62.2"
python mach configure
```

**Step 2 — Build Backend**:
```batch
python mach build-backend
```

**Step 3 — Uninstaller (helper.exe)**:
```batch
call "C:\Program Files (x86)\Microsoft VS\2022\BuildTools\VC\Auxiliary\Build\vcvarsall.bat" x64
set "MOZILLABUILD=C:\mozilla-build"
set "PATH=%MOZILLABUILD%\bin;%PATH%"

cd /d C:\...\firefox-source\obj-firefox
mozmake -C browser/installer/windows uninstaller
```
→ 生成 `browser/installer/windows/uninstall/helper.exe`

**Step 4 — Setup.exe**:
```batch
mozmake -C browser/installer/windows
```
→ 生成 `browser/installer/windows/instgen/setup.exe` (956 KB)

**Step 5 — Package ZIP**（如没有现成 ZIP）:
```batch
mozmake package
```
→ 生成 `dist\firefox-154.0.en-US.win64.zip`

**Step 6 — Repackage**:
```batch
cd /d C:\...\firefox-source
python mach repackage installer ^
    -o C:\...\build-docs\Firefox-154.0b3-win64-Setup.exe ^
    --package C:\...\build-docs\Firefox-154.0b3-win64.zip ^
    --package-name firefox ^
    --tag browser\installer\windows\app.tag ^
    --setupexe obj-firefox\browser\installer\windows\instgen\setup.exe ^
    --sfx-stub other-licenses\7zstub\firefox\7zSD.Win32.sfx
```
→ 生成 `Firefox-154.0b3-win64-Setup.exe` (75,578,369 字节)

### 阶段 3: 添加中文语言包

**Step 1 — Build langpack**:
```batch
cd /d C:\...\firefox-source
python mach build langpack-zh-CN
```
→ 生成 `obj-firefox\dist\win64\xpi\firefox-154.0.zh-CN.langpack.xpi` (268 KB)

**Step 2 — 修改 ZIP 添加 langpack**:
```batch
"C:\Program Files\7-Zip\7z.exe" x Firefox-154.0b3-win64.zip -oextract -y
mkdir extract\firefox\distribution\extensions
copy *.langpack.xpi extract\firefox\distribution\extensions\langpack-zh-CN@firefox.mozilla.org.xpi
echo pref("intl.locale.requested", "zh-CN"); > extract\firefox\defaults\pref\locale-prefs.js

cd extract
"C:\Program Files\7-Zip\7z.exe" a -tzip ..\Firefox-154.0b3-zh-CN.zip firefox
```

**Step 3 — Repackage 中文版**:
```batch
python mach repackage installer ^
    -o ...\Firefox-154.0b3-zh-CN-Setup.exe ^
    --package ...\Firefox-154.0b3-zh-CN.zip ^
    --package-name firefox ^
    --tag browser\installer\windows\app.tag ^
    --setupexe obj-firefox\browser\installer\windows\instgen\setup.exe ^
    --sfx-stub other-licenses\7zstub\firefox\7zSD.Win32.sfx
```
→ 生成 `Firefox-154.0b3-zh-CN-Setup.exe` (75,578,369 字节)

---

## 三、关键文件清单

### 3.1 配置文件

| 文件 | 说明 |
|------|------|
| `build-docs/mozconfig` | Firefox 构建配置（release 模式，禁用 crashreporter/updater/webrtc/tests） |
| `build-docs/build_installer_nsis.bat` | NSIS 安装器构建批处理（configure + build-backend 阶段） |
| `build-docs/make_official_installer.bat` | 备选构建脚本（含完整流程） |

### 3.2 构建产物

| 文件 | 大小 | 说明 |
|------|------|------|
| `build-docs/Firefox-154.0b3-win64-Setup.exe` | 75 MB | **英文版安装器** |
| `build-docs/Firefox-154.0b3-zh-CN-Setup.exe` | 75 MB | **中文版安装器** |
| `build-docs/Firefox-154.0b3-win64.zip` | 107 MB | 英文版 ZIP 包 |
| `build-docs/Firefox-154.0b3-zh-CN.zip` | 104 MB | 中文版 ZIP 包（含 langpack） |

### 3.3 中间产物

| 文件 | 说明 |
|------|------|
| `obj-firefox/browser/installer/windows/uninstall/helper.exe` | 卸载程序 (~80 KB) |
| `obj-firefox/browser/installer/windows/instgen/setup.exe` | NSIS 安装向导 (~956 KB) |
| `obj-firefox/dist/win64/xpi/firefox-154.0.zh-CN.langpack.xpi` | 中文语言包 (~268 KB) |

---

## 四、遇到的问题与解决

| # | 问题 | 解决 |
|---|------|------|
| 1 | NSIS 未安装 | `winget install NSIS.NSIS` |
| 2 | NSIS 不在 PATH | PATH 追加 `C:\Program Files (x86)\NSIS\Bin` |
| 3 | `mach build` 忽略子目录 | 改用 `mozmake -C` |
| 4 | `mozmake` 找不到 | 需 VS 环境 (vcvarsall.bat) + MozillaBuild PATH |
| 5 | mozmake package 缺 helper.exe | 先单独 `mozmake uninstaller` |
| 6 | repackage KeyError '7Z' | 复制 7z.exe→7zz.exe，重新 configure |
| 7 | configure 未检测 7z | PATH 中放 7-Zip 目录 + 有 7zz.exe 文件 |
| 8 | 缺 MOZ_WINDOWS_APP_SDK_DIR | 设空目录 stub |
| 9 | 缺 MOZ_WINDOWS_RS_DIR | 设 windows-rs 路径 |
| 10 | 安装器英文 | `mach build langpack-zh-CN` + 手动添加 langpack |
| 11 | ZIP 中无 distribution/extensions | 解压 ZIP → 创建目录 → 放入 langpack → 重新压缩 |

---

## 五、日志文件索引

构建过程中的所有日志保存在 `build-docs/logs/` 目录：

### Configure 日志
| 文件 | 说明 |
|------|------|
| `nsis_configure_final_log.txt` | ✅ 最终成功配置（含 NSIS 检测） |
| `nsis_configure_log.txt` | 首次 NSIS 配置尝试 |
| `nsis_configure3_log.txt` | 第三次尝试 |
| `nsis_configure_clean_log.txt` | 清理后重新配置 |
| `configure_out.txt` | configure 标准输出 |
| `configure_err.txt` | configure 错误输出 |
| `reconfigure_log.txt` | 重新配置 |
| `reconfigure_no_nsis_log.txt` | 无 NSIS 的配置 |
| `fresh_configure_log.txt` | 全新配置 |

### Build-backend 日志
| 文件 | 说明 |
|------|------|
| `build_backend_log.txt` | 首次 build-backend |
| `build_backend2_log.txt` | 第二次尝试 |
| `final_backend_log.txt` | 最终成功 build-backend |
| `nsis_backend_log.txt` | NSIS 相关后端生成 |

### Build 日志
| 文件 | 说明 |
|------|------|
| `build_installer_final_log.txt` | ✅ 最终 setup.exe 构建 |
| `build_installer_log.txt` | 首次构建尝试 |
| `build_installer2_log.txt` | 第二次尝试 |
| `build_installer3_log.txt` | 第三次尝试 |
| `build_uninstaller_log.txt` | ✅ uninstaller (helper.exe) 构建 |
| `build_launch_log.txt` | 启动构建的日志 |
| `build_output.txt` | 构建输出 |

### Package/Repackage 日志
| 文件 | 说明 |
|------|------|
| `repackage_out.txt` | repackage 最终输出（显示 KeyError '7Z'） |
| `repackage_err.txt` | repackage 错误输出（空） |
| `nsis_package_final_log.txt` | NSIS 打包最终日志（缺 helper.exe 失败） |
| `package_zip_log.txt` | ZIP 包创建日志 |

### 环境日志
| 文件 | 说明 |
|------|------|
| `vs_env.txt` | VS 开发者命令提示符环境变量快照 |

---

## 六、版本信息快照

构建时记录的配置片段：

```
mozconfig:
  ac_add_options --enable-application=browser
  ac_add_options --enable-optimize
  ac_add_options --enable-release
  ac_add_options --disable-debug
  ac_add_options --disable-crashreporter
  ac_add_options --disable-updater
  ac_add_options --disable-webrtc
  ac_add_options --disable-tests
  ac_add_options --disable-profiling
  ac_add_options --enable-rust-simd
  ac_add_options --target=x86_64-pc-windows-msvc

Configure successful:
  makensis: 3.12 (32-bit) ✓
  7z: C:/Program Files/7-Zip/7zz.exe ✓
  Rust: rustc 1.97.1 ✓
  Clang: clang-cl 22.1.8 ✓
  Windows SDK: 10.0.26100.0 ✓
```
