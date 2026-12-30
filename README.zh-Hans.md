# Codex 双开 · Codex Duo

**一台 Mac 同时登录两个 Codex 账号。** 工作账号继续跑任务，你可以在另一个窗口用个人账号打开自己的项目，不用反复退出登录。

由 **[Lunar Society 月球社](https://www.lunarsocietylabs.com/en/about/)** 开源 · 原生 Swift · macOS 14+ · [MIT 许可](LICENSE) · [English](README.md)

[最新版本](https://github.com/zelizuli/codex-duo/releases/latest) · [源码安装](#安装) · [Chrome 接力](#chrome-接力) · [反馈兼容性](https://github.com/zelizuli/codex-duo/issues/new?template=compatibility.yml) · [第一次贡献](https://github.com/zelizuli/codex-duo/labels/good%20first%20issue)

| 入口 | 用途 |
| --- | --- |
| 官方 ChatGPT | 打开原来的主实例 **①（A）** |
| **Codex 2** | 从同一份官方应用打开第二实例 **②（B）**，已运行时直接切回它的窗口 |
| 菜单栏的 **Codex** | 切换到已运行的 ①，打开或唤醒 ②，也可以打开 Chrome 接力面板 |
| **按住 Option 打开 Codex 2** | 直接进入面板，选择实例或准备标签页接力 |

**从 1.2.0 起，切换器会留在菜单栏。** 主实例或第二实例在前台时，菜单栏分别显示 **Codex ①** 或 **Codex ②**。其他应用在前台时显示 **Codex ①②**。选择「仅退出切换器」会移除菜单栏入口，两边的窗口和登录状态都会保留。

两边分别保存本地会话、SQLite 数据库、内置浏览器 Cookie 和桌面设置。启动器没有第三方依赖。

**实测环境为 Apple Silicon、macOS 27.2.1、ChatGPT 26.1218.102019。** 已核对实际打开的数据库，并在重开 B 后确认 A 保持运行、两个账号身份不同。[查看验收范围](VERIFY.md)。这是独立社区项目，桌面启动参数可能随官方版本改变。

## 安装

准备 Swift 6、macOS SDK 和一份包含 Codex 的官方 ChatGPT 客户端，应用标识为 `com.openai.codex`。ChatGPT Classic 不兼容。系统版本还需满足官方应用要求。

```sh
git clone https://github.com/zelizuli/codex-duo.git
cd codex-duo
make test
make check install
```

构建使用本机临时签名。升级时先退出正在运行的菜单栏切换器，移走旧版 `Codex 2.app`，再用新版源码重新安装。保留两边的数据目录。

1. 用官方图标打开 A 并登录。
2. 在访达按 **Shift–Command–G**，输入 `~/Applications`，打开 **Codex 2.app**。留意浏览器登录页当前选中的账号，确认新窗口是 B 的身份与工作区。若意外显示 A，先停下核对目录。
3. 从访达将 **`~/Applications/Codex 2.app`** 拖入程序坞。两个运行中的实例都可能显示为 **ChatGPT**，请勿把它们的图标当作双开入口。

## Chrome 接力

**两端 Chrome 插件都启用时，我们已实测第一步。** A 通过 Chrome 扩展把测试标签页的标记从 `-ready` 改成了 `-a`。[B 能否接手同一标签页、A 能否读回 B 的标记](https://github.com/zelizuli/codex-duo/issues/1)仍待验证。

等前一个任务结束并释放标签页，再让另一个实例接手。即使 Codex 账号不同，两个任务也可能使用同一个网站登录身份。

1. 在菜单栏的 **Codex** 中选择「切换实例与 Chrome 接力…」，或按住 **Option** 打开 **Codex 2**。填入目标标签页的**公开 HTTPS 网址**，不要输入带查询参数、私密路径或登录信息的链接。也可点「打开测试页」。
2. 在目标实例旁点「复制并切换」。启动器将建议的 `@Chrome` 指令复制到系统剪贴板并切换窗口，由你核对后自行粘贴发送。
3. 普通网址只生成读取标题的指令。[测试网址](VERIFY.md#chrome-handoff-check) 会带唯一标记，目的是核对 A、B 是否接手了同一个标签页。

面板显示 Chrome 新连接的注册路径和发现的辅助进程数量。**两者都不能证明哪个账号正在控制页面。** [Chrome 已建立的连接](https://developer.chrome.com/docs/extensions/develop/concepts/native-messaging#native-messaging-protocol) 可以在注册变化后继续存在。启动器不改写全局注册，不接管既有连接，也不会代替你发送指令。目标标签仍被占用时请等上一项任务完成。

## 本地数据

| 内容 | 主实例默认位置 | 第二实例 |
| --- | --- | --- |
| 配置、文件凭据、会话和数据库 | `~/.codex` | `~/.codex-b/home` |
| 桌面缓存、Cookie 和实例锁 | `~/Library/Application Support/Codex` | `~/.codex-b/data` |
| 启动器标识、可选白名单和备份 | 无 | `~/.codex-b` |

启动器核对官方签名、目录所有者、权限和关键文件链接。新目录权限为 `0700`。如果发现未知的 `~/.codex-b` 或数据库重定向，就停下并保持原样。启动器不会读取 `auth.json` 内容、修改主配置或改动官方客户端。

通过 [NSWorkspace](https://developer.apple.com/documentation/appkit/nsworkspace/openconfiguration) 请求新进程。`CODEX_HOME` 和 `CODEX_SQLITE_HOME` 指向 B 的 home，`CODEX_ELECTRON_USER_DATA_PATH` 和 `--user-data-dir` 指向 data。启动后核对该目录的 `SingletonLock`。配置项 `sqlite_home` 可能覆盖[数据库环境变量](https://learn.chatgpt.com/docs/config-file/environment-variables)，因此 B 端会拒绝这类重定向。

```sh
"$HOME/Applications/Codex 2.app/Contents/MacOS/CodexDuo" --status
```

进程号为 `0` 表示未识别对应实例。Chrome 检查只观察标准注册文件和 Chrome 直接子进程名称，不读取标签内容、浏览记录或剪贴板。

## 共享与回退

- 公共 [Skills](https://learn.chatgpt.com/docs/build-skills) 可放在 `~/.agents/skills` 或项目的 `.agents/skills`。两边都信任项目时，可复用项目内的 `AGENTS.md` 和 [MCP 配置](https://learn.chatgpt.com/docs/extend/mcp)。
- [跨项目 MCP 导入](SHARING.md) 默认关闭。只预览符合白名单的 HTTPS 新服务，不覆盖同名服务，不复制命令、参数或凭据。
- 同一系统用户仍可能共享 Git、SSH、钥匙串、文件和桌面权限。请分别核对服务身份，并行改代码时使用不同工作目录或 Git worktree。
- 更新前等两边任务完成，正常退出 B，从 A 更新官方应用，再打开 B。只向 B 传入 `CODEX_SPARKLE_ENABLED=false`，效果取决于客户端版本。
- 卸载时先退出菜单栏切换器，等 B 的任务完成后单独退出 B。移走 `~/Applications/Codex 2.app` 和程序坞快捷方式，保留 `~/.codex-b` 和 `~/.codex`。已导入的配置可按[备份说明](SHARING.md)恢复。

## 参与项目

带来一个我们还没测试过的版本组合，就能帮到社区。欢迎用中文[反馈兼容性](https://github.com/zelizuli/codex-duo/issues/new?template=compatibility.yml)、补充翻译或[认领新手任务](https://github.com/zelizuli/codex-duo/labels/good%20first%20issue)。失败结果同样有用。请勿上传账号、令牌、数据库或原始日志。

[贡献指南](CONTRIBUTING.md) · [社区规范](CODE_OF_CONDUCT.md) · [私密安全报告](SECURITY.md) · [构建检查](https://github.com/zelizuli/codex-duo/actions/workflows/macos.yml)

感谢 [OpenAI 仓库讨论 #31778](https://github.com/openai/codex/issues/31778) 和 [ChatGPT Multi-Accounts 技术记录](https://github.com/AI-Native-Lab/chatgpt-multi-accounts/blob/main/docs/how-it-works.md) 分享多实例与浏览器注册经验。
