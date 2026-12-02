# AI-NVIM

一套以 Neovim 原生能力为基础的配置，集成 AI CLI、项目导航和 Git 工具。

## 快速启动

需要 Neovim 0.11+。在工程目录执行 `./run [文件]` 即可启动。也可以将工程目录链接到 `~/.config/nvim`，然后直接运行 `nvim`。`./run` 使用独立的 `ai-nvim` 数据和状态目录。

安装所需的 Codex、Claude Code、Gemini CLI 和 LazyGit，并确保各命令在 `PATH` 中。LazyGit 0.63.1 需要 Git 2.32+。用 `:AIStatus` 检查 AI CLI 路径。额外的 Neovim 插件可以通过 `:AIPlugins` 安装，下载和更新使用 Neovim 0.12+ 自带的 `vim.pack`。

## 核心功能

- **启动页**显示最近文件、按 Git 根目录去重的最近项目、工作区和 AI 入口。按 `4`–`6` 切换到最近项目，`:AIHome` 重新打开页面。宽屏启动页支持点击 **LAUNCH** 发射火箭、随机离屏与回收。设置 `AINVIM_FLIGHT_SEED=42` 可复现路线；终端若把单独点按右 Shift 转发为 `F24`，也能发射。
- **AI 终端**默认在右侧，可切到底部或浮窗。同一项目与 CLI 的进程可以复用，选区传递只发送文件与行号引用。先保存文件，再在可视模式下按 `Space a x`。首次打开 CLI 时，等提示符就绪后按 `Space Ctrl-V` 粘贴待发送的引用。
- **代码编辑**提供 C++ / Python 语法高亮、LSP 跳转与诊断、Markdown 行内渲染和光标光晕。语言服务器从 `PATH` 加载，clangd 也可用 `AINVIM_CLANGD` 指定，或复用 Zed 的本地安装。C/C++ 项目可通过 `compile_commands.json` 提供实际编译参数。
- **Git 工具**包括 LazyGit、所有分支的提交图、状态列表及 Gitsigns 行变更提示。安装 `:AIPlugins gitsigns.nvim` 后，光标停留在 Git 跟踪的代码行时，行尾默认显示短 commit SHA、作者、日期和提交摘要。提交图用 `:AIPlugins gitgraph.nvim` 安装增强渲染，未安装时使用原生 Git 提交图。
- **插件与设置**提供 `vim.pack` 版本锁定、更新审阅、主题实时预览和按键提示。插件页按 `i` / `I` 安装选中项 / 全部，`u` / `U` 审阅更新，Enter 查看详情。用 `:write` 应用更新，`:quit` 取消。

## 常用快捷键

Leader 是空格。单按 `Space` 稍停会弹出当前可用键位。

| 按键 | 功能 |
| --- | --- |
| `Space s` / `Space ?` / `Space t` | 设置 / 快捷键速览 / 主题预览 |
| `Space e` / `Space E` | 开关左侧目录树 / 定位当前文件 |
| `Space f f` / `Space f g` / `Space f r` | 找文件 / 搜索项目文本 / 最近文件 |
| `Space g g` / `Space g l` / `Space g s` | LazyGit / Git 提交图 / Git 状态 |
| `Space g b` / `Space g B` | 开关行尾 Git blame / 查看当前行的详细提交信息，需要 Gitsigns。设置页也可通过开关图标切换 Git blame |
| `Space h p` | 预览当前 Git 变更块，需要 Gitsigns |
| `Space a a` / `Space a c` / `Space a l` / `Space a g` | 选择 AI / Codex / Claude Code / Gemini CLI |
| `Ctrl-H` / `Ctrl-L` | 返回代码窗口 / 进入 AI 终端 |
| `Space a p` | 循环切换 AI 布局，终端输入模式用 `Space Ctrl-L` |
| `Space a x` | 可视模式下把文件与行号引用放进 AI 输入框 |
| `Ctrl-]` | 隐藏 AI 终端或关闭 LazyGit |
| `gd` / `grr` / `K` | 跳到定义 / 查找引用 / 查看文档，需要对应 LSP |
| `Space l p` | 浮窗预览函数或符号定义，需要对应 LSP |
| `Space l f` / `Space m m` / `Space u p` | 格式化 / 切换 Markdown 渲染 / 切换代码光晕 |

插件未安装时，目录树、按键提示和基本搜索仍可使用 Neovim 内置实现。运行插件管理页的 `c` 可离线查看版本，`:AIPluginsSync` 可审阅并恢复已安装插件的锁定版本。
