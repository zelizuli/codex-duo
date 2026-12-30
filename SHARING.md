# Optional MCP sharing · 可选的 MCP 共享

Prefer a trusted project's `.codex/config.toml` when both accounts work in the same repository. For different projects, the launcher supports **add-only imports**. By default it does not open the primary configuration.

同一项目优先使用双方都信任的 `.codex/config.toml`。跨项目时可启用**只新增**的单向导入。白名单不存在时，启动器不打开主实例配置。

## Opt in · 启用

1. Launch Codex 2 once to create its private directories. Finish any work and quit B normally.
2. Review the public MCP endpoint. Put the exact service name and HTTPS address in `~/.codex-b/mcp-allowlist.json`. Keep this file private.
3. Start Codex 2. Review the additions. The default button skips the import. A later cold start checks again.

第一次打开后，等 B 完成任务并正常退出。在 `~/.codex-b/mcp-allowlist.json` 中逐项填写审核过的服务名和公开地址。下次冷启动 B 前会预览新增项，默认按钮跳过导入。

The following example uses a placeholder host. Replace it with a reviewed service in both files. Never put credentials in either example field.

下面是占位示例。两份配置中的名称和地址需要完全相同，请换成已审核的真实公开地址，勿填入任何凭据。

**`~/.codex-b/mcp-allowlist.json`**

```json
{
  "docs": "https://docs.example.org/mcp"
}
```

**`~/.codex/config.toml`**

```toml
[mcp_servers.docs]
url = "https://docs.example.org/mcp"
```

## Boundaries · 边界

- Only standalone URL-only tables matching an approved pair are eligible. The name must use ASCII letters, numbers, underscore or hyphen. Up to 20 names are accepted. The HTTPS endpoint must use a DNS name, no custom port, no credentials, query or fragment, and only the root or `/mcp` path.
- Only a restricted set of single-line TOML tables, strings, booleans, integers and arrays is supported. Ambiguous syntax, escaped strings, inline tables, multiline values and duplicate keys can cancel the import. The primary file stays unchanged.
- Existing B entries are preserved, even when A is edited or an allowlist entry is removed. Nested tables, extra settings, command servers, environment variables, headers, approvals and credentials are ineligible. No sign-in or service request is performed by the importer. A running B is only focused.
- With an approved import, a mode `0600` snapshot of **B’s previous configuration** is saved at `~/.codex-b/config-before-<UUID>.toml`. It can contain private settings. The launcher verifies staged bytes and checks the previous contents again before committing. Do not edit either config during import.

只有主配置中仅含 `url` 的独立服务表可以导入。范围限根路径或 `/mcp` 的 HTTPS 地址。遇到无法安全解析的 TOML 会跳过导入。已有 B 服务保留原状，A 端删除或修改服务不会自动回写到 B。不会导入命令、参数、环境变量、请求头或授权。B 已在运行时只切换窗口。

## Rollback · 回退

Quit B. Move the allowlist aside. Keep a private copy of the current B config, then restore the chosen `config-before-*.toml` to `~/.codex-b/home/config.toml` with mode `0600`. An empty snapshot represents a previously empty or absent config. Reopen Codex 2. Retain the original backup until verified.

正常退出 B，移走白名单，先另存当前 B 配置，再把对应的 `config-before-*.toml` 恢复到 `~/.codex-b/home/config.toml`，权限保持 `0600`。空备份表示原配置为空或尚未创建。重开 B 核对结果。备份可能含 B 的私有设置，请勿提交或上传。

For third-party identity checks, use a read-only operation supported by that service. Some [MCP credential backends](https://github.com/openai/codex/blob/main/codex-rs/rmcp-client/src/oauth.rs) can reuse credentials across profiles. See also [the reported refresh conflict](https://github.com/openai/codex/issues/59717).

第三方服务可能通过钥匙串复用同一身份。单独核对每个服务实际使用的账号，尤其是具备写入权限的工具。
