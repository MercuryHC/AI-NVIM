# AI-NVIM

AI-NVIM 是一套独立的 Neovim 0.11+ 配置。它提供代码主题、启动面板、全局状态栏和内嵌 AI 终端，配置启动无需下载 Neovim 插件。

## 启动

```sh
./run
./run path/to/file
```

`run` 使用 `NVIM_APPNAME=ai-nvim` 隔离 Neovim 的数据、状态和缓存，保留调用时的工作目录。也可以从其他项目中直接运行本仓库的 `run` 绝对路径。

无文件启动时会显示当前工作目录、文件入口、AI CLI 状态及该目录下的最近文件。最近文件放在首位，其后是按 Git 根目录去重的最近项目。快捷键 `4`–`6` 切换到对应项目，作用域为当前标签页。宽屏启动页左侧是火箭和四层发射架，右侧按楼层排列最近文件、最近项目、工作区和 AI 助手，主面板按窗口可用宽高的 61.8% 布局，并调整楼层间距和模块内行距。点击发射台底部的 Launch、按 L，或选中按钮按 Enter，先垂直升空，再沿随机弧线从左、上或右边缘飞出；离屏 3 秒后从不同边缘返回并转正着陆；飞行期间按钮暂不可用；窗口较小时显示紧凑单栏。可以直接按面板中的快捷键，也可以用 Tab / Shift-Tab 选择，再按 Enter 打开。使用 `:AIHome` 可重新打开面板。路线由会话随机种子生成，设置 `AINVIM_FLIGHT_SEED=42` 可复现同一序列。

要验证配置加载，可以执行：

```sh
./run --headless '+lua assert(vim.g.colors_name == "ai-night" and vim.fn.exists(":AI") == 2)' +qa
```

## AI 工具

安装需要的 CLI，让它出现在 Neovim 继承的 `PATH` 中，并按照工具提示登录。用 `:AIStatus` 查看 Neovim 找到的可执行文件。

| 工具 | 可执行文件 | 启动命令 | 官方安装文档 |
| --- | --- | --- | --- |
| Codex | `codex` | `:AICodex` | [Codex CLI](https://github.com/openai/codex#quickstart) |
| Claude Code | `claude` | `:AIClaude` | [Claude Code](https://code.claude.com/docs/en/overview) |
| Gemini CLI | `gemini` | `:AIGemini` | [Gemini CLI](https://geminicli.com/docs/get-started/installation/) |

AI 工作目录优先取当前文件所属的 Git 根目录，否则取文件所在目录。无文件时以当前工作目录为起点。每个项目、每个工具各有一个交互进程。默认在右侧分屏开启，在普通模式按 Space a p，在终端输入模式按 Space Ctrl-L 循环切换右侧、底部和浮窗，切换时保留会话。当前标签页会记住布局。按 `Ctrl-]` 隐藏终端，再次打开可继续会话。用 `Ctrl-\` 接 `Ctrl-N` 进入终端普通模式，可浏览输出或按 `q` 隐藏。CLI 退出后，先隐藏终端，再次打开会启动新进程。认证、模型设置和操作权限由各 CLI 管理。

Space s 打开设置，Space ? 打开快捷键速览，Space t 打开主题选择器。内置 AI Night，以及使用 Tokyo Night、Catppuccin Mocha 和 Gruvbox Dark 配色的主题。上下移动实时预览，Enter 应用并保存，Esc 恢复打开选择器前的主题。

设置页会显示当前主题和 AI 布局，子菜单用 ✓ 标出正在使用的选项。相对行号、光标行高亮、行内诊断和 Nerd Font 图标使用带颜色的开关，标签显示下一步动作（Enable / Disable）。在设置页按 Enter 切换并保存，也可按 Space u 查看快捷开关。终端配置了 Nerd Font 后，可以开启 Nerd Font icons 使用圆角开关图标。代码窗口的光标光晕可用 Space u p 单独开关。

### 代码与 AI 联动

- **Ctrl-H** 返回代码窗口，**Ctrl-L** 从普通模式进入 AI 终端。终端已隐藏时会尝试重开当前项目的上一个会话。也可以用 **Space a j** 在普通模式双向切换。
- 保存文件后，在可视模式选中代码并按 **Space a x**，把文件与行号引用（如 `src/main.cpp:12-18`）粘贴到当前项目的 AI CLI。首次打开某个 CLI 时，待提示符就绪后在终端输入模式按 **Space Ctrl-V** 粘贴草稿，终端普通模式可用 **Space a v**。
- 草稿只包含文件路径和行号，按 Enter 后才提交。单行选区使用 `路径:行号`。

## 插件与语言支持

运行 `:AIPlugins` 或从 `Space s` 进入插件管理页。按 `i` / `I` 安装选中项 / 全部缺失项，`u` / `U` 审阅单个 / 全部更新，`c` 离线查看版本，`r` 刷新，Enter 展开详情，`q` 关闭。更新审阅页用 `:write` 应用、`:quit` 取消。

安装和更新使用 Neovim 0.12+ 内置的 `vim.pack`，版本写入 `nvim-pack-lock.json`。`:AIPluginsSync` 可审阅已安装插件与锁文件版本的差异并离线恢复。`:AIPlugins!` 安装全部缺失插件，`:AIPlugins which-key.nvim` 单独安装。旧目录中的插件仍可加载，更新入口面向由 `vim.pack` 管理的插件。Markdown 渲染插件在打开 Markdown 时加载。

| 插件 | 功能 |
| --- | --- |
| [Snacks](https://github.com/folke/snacks.nvim/blob/main/docs/explorer.md) | 左侧项目树、模糊查找文件、实时文本搜索和最近文件 |
| [Blink](https://cmp.saghen.dev/installation) | 补全和文档预览，使用 Lua 匹配 |
| [Conform](https://github.com/stevearc/conform.nvim) | 手动格式化，首选外部格式化器，然后回退到 LSP |
| [nvim-tree](https://github.com/nvim-tree/nvim-tree.lua) | 未安装 Snacks 时可用的文件树 |
| [which-key](https://github.com/folke/which-key.nvim) | 按 Space 后提示可用的键位 |
| [gitsigns](https://github.com/lewis6991/gitsigns.nvim) | Git 行变更标记，`Space h p` 预览当前变更 |
| [render-markdown](https://github.com/MeanderingProgrammer/render-markdown.nvim) | Markdown 标题、代码块和表格等行内渲染，`Space m m` 切换 |

配置优先使用已安装的 Tree-sitter 解析器，并保留 Neovim 自带语法高亮。未安装插件时，`Space e` 仍可开关左侧 netrw 树形目录，Markdown 使用内置高亮和标记隐藏。

C++ 和 Python 文件开箱即有语法高亮。没有对应的 Tree-sitter 解析器时，Neovim 会使用内置语法规则，无需额外下载。Python 会额外标记内置函数、异常和数字。

安装 Snacks 后，左侧目录树会跟随当前文件并显示 Git 状态和 LSP 诊断。用 `Space E` 定位当前文件，`H` 切换隐藏文件，`P` 切换预览。树内可用 `a` 新建，`r` 重命名，`d` 删除，`Tab` 多选后用 `c` 复制或 `m` 移动。

目录树默认使用 Unicode 图标，无需额外字体。终端使用 Nerd Font 时，可在设置中开启 Nerd Font icons，并通过 `:AIPlugins nvim-web-devicons` 添加更多文件类型图标。

LSP 服务可执行文件出现在 `PATH` 后会按文件类型启用。支持 Lua、Python、C/C++、JavaScript/TypeScript、Go、Rust 和 Markdown，分别使用 `lua-language-server`、`pyright-langserver`、`clangd`、`typescript-language-server`、`gopls`、`rust-analyzer`、`marksman`。C/C++ 项目可以提供 `compile_commands.json`。

clangd 依次使用 `AINVIM_CLANGD` 指定的路径、`PATH` 中的命令，或 Zed 已下载的 clangd。执行 `:checkhealth vim.lsp` 可查看当前连接状态。

## 快捷键

Leader 键是空格。启动页也可以直接按屏幕上标出的单键。

按 Space 后稍停会显示当前可用的快捷键。继续输入分组键，例如 `a` 或 `f`，可查看该组并直接执行命令。Esc 关闭，Backspace 返回上一层。安装 which-key 后由插件显示提示。

| 按键 | 操作 |
| --- | --- |
| `<leader>s` | 设置 |
| `<leader>?` / `<leader>t` | 快捷键速览 / 主题选择 |
| `<leader>ap` / `<leader>aj` | 切换 AI 布局 / 在代码和 AI 之间跳转 |
| `<leader>aa` | 选择 AI 工具 |
| `<leader>ac` / `<leader>al` / `<leader>ag` | 打开 Codex / Claude Code / Gemini CLI |
| `<leader>as` | 查看 CLI 路径 |
| `<leader>ar` / `<leader>ab` / `<leader>af` | 将 AI 终端切到右侧 / 底部 / 浮窗 |
| `<leader>e` | 浏览文件 |
| `<leader>ff` | 模糊查找文件 |
| `<leader>fg` / `<leader>fr` | 搜索项目文本 / 查找最近文件 |
| `<leader>fq` | 浏览 Quickfix 搜索结果 |
| `<leader>w` | 保存文件 |
| `<leader>ld` | 查看诊断详情 |
| `gd` / `gD` | LSP 跳到定义 / 声明 |
| `grr` / `gri` / `grt` | LSP 查引用 / 跳到实现 / 跳到类型定义 |
| `<leader>lf` | 格式化当前文件 |
| 插入模式 `Ctrl-Space` | 手动触发 LSP 补全 |

Snacks 未安装时，文件搜索使用 `rg` 或 Git 枚举文件，再用 Neovim 原生模糊匹配；文本搜索使用 `:grep`。Conform 使用环境中可用的格式化器，例如 `stylua`、`ruff`、`clang-format`、`prettier`。

主题位于 [colors/ai-night.lua](colors/ai-night.lua)，编辑器和 LSP 设置位于 [lua/ainvim/editor.lua](lua/ainvim/editor.lua)，AI 工具定义位于 [lua/ainvim/ai.lua](lua/ainvim/ai.lua)。
