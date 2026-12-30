# Codex 双开 · Codex Duo

[English](README.md) · [验收指南](VERIFY.md) · [MIT 许可证](LICENSE)

同一台 Mac 上保留一份官方客户端，用两个独立的本地配置同时工作。照常使用原图标打开主账号，再打开 **Codex 2** 进入第二个账号。重复点击会切回第二实例，启动器随后退出。

这是社区项目。启动器使用 Swift、AppKit、Foundation、Security 和 Darwin，没有第三方依赖。官方 ChatGPT 桌面应用独立运行。桌面端的多实例参数可能随版本变化。

## 从源码安装

需要 macOS 14 或更新版本、含 macOS SDK 的 Swift 6 工具链，以及集成了 Codex 的官方桌面应用。以官方客户端实际最低系统要求为准。请只保留一份标识为 `com.openai.codex` 的官方客户端，ChatGPT Classic 不兼容。

```sh
git clone https://github.com/zelizuli/codex-duo.git
cd codex-duo
make test
make check install
open "$HOME/Applications/Codex 2.app"
```

构建使用本机临时签名，无需管理员权限。要更新启动器，请先移走旧版 `Codex 2.app`，保留原数据目录。

## 日常使用

1. 用官方图标打开主实例，完成账号 A 登录。
2. 在用户的「应用程序」文件夹打开 **Codex 2**。留意登录浏览器当前选中的账号，在新窗口核对账号 B 和工作区。如果意外出现 A 的身份，先停止操作并核对目录，保留两边的登录状态。
3. 把 `~/Applications/Codex 2.app` 拖到程序坞，以后直接点击即可。两个运行中的官方客户端可能显示相同的图标。
4. 按住 **Option** 打开启动器，可查看两个实例的进程号、Chrome 注册归属或切换窗口。也可执行下面的只读检查。进程号为 `0` 表示未识别到对应实例。

```sh
"$HOME/Applications/Codex 2.app/Contents/MacOS/CodexDuo" --status
```

## 数据位置

| 内容 | 主实例默认位置 | 第二实例 |
| --- | --- | --- |
| Codex 配置、文件凭据、会话和数据库 | `~/.codex` | `~/.codex-b/home` |
| 桌面缓存、Cookie 和实例锁 | `~/Library/Application Support/Codex` | `~/.codex-b/data` |
| 启动器标识、可选白名单和备份 | 无 | `~/.codex-b` |

启动器检查客户端签名、路径冲突、目录所有者、权限和关键文件链接。新目录采用 `0700`。已有的 `~/.codex-b` 没有本工具标识时，启动器会停下并保留原目录。启动器不会读取 `auth.json` 内容、修改主配置、打包或修改官方客户端。

[原生启动接口](https://developer.apple.com/documentation/appkit/nsworkspace/openconfiguration)请求新进程。`CODEX_HOME` 和 `CODEX_SQLITE_HOME` 指向第二实例的 home，`CODEX_ELECTRON_USER_DATA_PATH` 和 `--user-data-dir` 指向 data。启动后校验新进程是否持有该目录的 `SingletonLock`。若 B 的配置中存在会覆盖[数据库环境变量](https://learn.chatgpt.com/docs/config-file/environment-variables)的 `sqlite_home`，启动器会提示检查。

## 可共享的内容和使用边界

- 公共 [Skills](https://learn.chatgpt.com/docs/build-skills) 可放在 `~/.agents/skills` 或项目内的 `.agents/skills`。双方都信任项目时，检查并使用项目内的 `AGENTS.md` 和 [MCP 配置](https://learn.chatgpt.com/docs/extend/mcp)。
- [跨项目 MCP 导入](SHARING.md) 默认关闭。启用后仅预览符合白名单的 HTTPS 新服务。支持保留私有设置、备份和手动回退。不会覆盖同名服务，不复制命令、参数、令牌或授权。
- 同一 macOS 用户仍共享文件访问权限、Git、SSH 和部分钥匙串信息。分别核对第三方服务的登录身份。并行改代码建议使用不同的工作目录或 Git worktree。
- **Chrome 扩展的注册可能被后启动的客户端改写。** 状态检查只读取当前注册路径，无法证明下一条请求的实际去向。启动器不改写全局注册。建议只在一个实例中使用浏览器和电脑控制。
- 更新前等两边任务完成，正常退出 B，从 A 更新官方客户端，再打开 B。启动器只给 B 传入 `CODEX_SPARKLE_ENABLED=false`，此开关随版本而定。更新后重新检查进程、账号、数据库和扩展注册。

## 回退和反馈

正常退出 B 后，移走 `~/Applications/Codex 2.app` 和它的程序坞快捷方式即可停用。保留 `~/.codex-b` 和 `~/.codex`。移走 `~/.codex-b/mcp-allowlist.json` 即可停止新增导入。已导入的配置可按[备份说明](SHARING.md)恢复。

欢迎通过 GitHub Issues 反馈系统版本、官方客户端版本和可复现的步骤。请勿上传账号、完整日志、配置、数据库或令牌。

感谢 [OpenAI 仓库讨论 #31778](https://github.com/openai/codex/issues/31778) 和 [ChatGPT Multi-Accounts 技术记录](https://github.com/AI-Native-Lab/chatgpt-multi-accounts/blob/main/docs/how-it-works.md) 分享多实例与浏览器注册经验。
