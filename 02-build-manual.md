# Firefox 编译用户手册

本文档面向已完成 Firefox 编译的开发者和用户，介绍编译产物的使用方法和后续开发流程。

---

## 1. 目录结构

```
firefox-source/
├── mozconfig                        # 编译配置
├── mach                             # 构建系统入口
├── obj-firefox/                     # 编译产物目录
│   ├── dist/
│   │   ├── bin/                     # 可执行文件和库
│   │   │   ├── firefox.exe          # 主程序
│   │   │   ├── xul.dll              # 核心引擎
│   │   │   ├── mozglue.dll          # 基础运行时
│   │   │   └── ...
│   │   ├── include/                 # 导出的头文件
│   │   ├── lib/                     # 静态库和导入库
│   │   └── ...
│   ├── config.status                # 配置状态
│   ├── config.log                   # 配置日志
│   └── .mozbuild/                   # 构建元数据
├── browser/                         # 浏览器前端代码
├── toolkit/                         # 工具集
├── dom/                             # DOM 实现
├── js/                              # JavaScript 引擎
├── netwerk/                         # 网络层
└── ...
```

## 2. 运行编译好的 Firefox

### 2.1 直接运行

```powershell
cd firefox-source
python mach run
```

这会自动使用 `obj-firefox/dist/bin/firefox.exe` 启动 Firefox，并使用 `obj-firefox/dist/bin/` 目录下的资源。

### 2.2 使用自定义配置文件

```powershell
python mach run -P profilename
# 或使用临时配置文件（不保存更改）
python mach run --temp-profile
```

### 2.3 直接运行 exe

```powershell
cd firefox-source\obj-firefox\dist\bin\
.\firefox.exe
```

> **注意**：直接运行时，Firefox 会在默认 profile 位置创建配置文件。建议使用 `--no-remote` 参数避免与已安装的 Firefox 冲突。

## 3. 使用 Firefox 开发者工具

### 3.1 开发者工具栏

| 快捷键 | 功能 |
|--------|------|
| F12 | 打开/关闭开发者工具 |
| Ctrl+Shift+C | 检查元素 |
| Ctrl+Shift+J | 浏览器控制台 |
| Ctrl+Shift+E | 网络监控 |

### 3.2 浏览器内部页面

在地址栏输入以下地址访问内部页面：

| URL | 说明 |
|-----|------|
| `about:config` | 高级配置编辑器 |
| `about:debugging` | 调试工具 |
| `about:performance` | 性能监控 |
| `about:processes` | 进程管理器 |
| `about:profiles` | 配置文件管理 |
| `about:support` | 故障排除信息 |

## 4. 常见开发任务

### 4.1 修改代码后重新编译

```powershell
# 增量编译（自动检测修改）
python mach build

# 仅编译特定模块
python mach build browser/app
python mach build dom/base
```

### 4.2 运行自动化测试

```powershell
# 运行所有测试
python mach test

# 运行特定测试文件
python mach test dom/base/test/test_foo.html

# 运行 xpcshell 测试
python mach xpcshell-test path/to/test
```

### 4.3 代码检查

```powershell
# 静态分析
python mach static-analysis check path/to/file.cpp

# C++ 代码格式化
python mach clang-format -p path/to/file.cpp
```

### 4.4 生成编译数据库（供 IDE 使用）

```powershell
# 生成 compile_commands.json（供 clangd、VS Code 等使用）
python mach build-backend clangd
```

生成的 `compile_commands.json` 位于 `obj-firefox/` 目录中。

## 5. 调试

### 5.1 启用调试输出

```powershell
# 在 about:config 中设置
NSPR_LOG_MODULES=all:5
NSPR_LOG_FILE=C:\temp\nspr.log
```

### 5.2 使用调试符号

如果需要调试，需在 `mozconfig` 中添加：
```
ac_add_options --enable-debug
ac_add_options --disable-optimize
```

然后重新编译。**注意**：调试版本编译时间更长，产物更大。

### 5.3 崩溃处理

Firefox 崩溃时会在以下位置生成崩溃报告：
```
%USERPROFILE%\AppData\Roaming\Mozilla\Firefox\Crash Reports\
```

如需查看崩溃堆栈，可用 `LLVM-Symbolizer` 或 `WinDbg`。

## 6. 编译速度优化

| 优化手段 | 效果 |
|----------|------|
| 使用 SSD | 编译时间减少 30-50% |
| 增加内存 | 更多并行任务（每 GB 约 1 个任务） |
| 使用 ccache | 首次编译后，增量编译加速 |
| 禁用不必要的功能 | 见 mozconfig 中的 `--disable-*` 选项 |
| 增量编译而非完整重建 | 时间从数小时缩短到数分钟 |

### 启用 ccache

```powershell
# 安装 ccache
winget install ccache

# 在 mozconfig 中启用
mk_add_options CCACHE=ccache
```

## 7. 常见命令速查

| 命令 | 功能 |
|------|------|
| `python mach build` | 编译 |
| `python mach configure` | 配置（在首次编译或修改 mozconfig 后需要） |
| `python mach run` | 运行编译好的 Firefox |
| `python mach clobber` | 清理编译产物 |
| `python mach test` | 运行测试 |
| `python mach build-backend clangd` | 生成 clangd 编译数据库 |
| `python mach resource-usage` | 查看构建资源使用情况 |
| `python mach mochitest` | 运行 Mochitest 测试 |
| `python mach xpcshell-test` | 运行 XPCShell 测试 |

## 8. 升级源码

### 8.1 Mercurial

```bash
cd firefox-source
hg pull -u
```

### 8.2 Git

```bash
cd firefox-source
git pull origin master
```

更新后建议清理并重新编译：
```powershell
python mach clobber
python mach build
```
