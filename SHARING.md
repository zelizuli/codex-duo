# Optional MCP sharing

Prefer a trusted project's `.codex/config.toml` when both accounts work in the same repository. For different projects, the launcher supports **add-only imports**. By default it does not open the primary configuration.

## Opt in

1. Launch Codex 2 once to create its private directories. Finish any work and quit B normally.
2. Review the public MCP endpoint. Put the exact service name and HTTPS address in `~/.codex-b/mcp-allowlist.json`. Keep this file private.
3. Start Codex 2. Review the additions. The default button skips the import. A later cold start checks again.

The following example uses a placeholder host. Replace it with a reviewed service in both files. Never put credentials in either example field.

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

## Boundaries

- Only standalone URL-only tables matching an approved pair are eligible. The name must use ASCII letters, numbers, underscore or hyphen. Up to 20 names are accepted. The HTTPS endpoint must use a DNS name, no custom port, no credentials, query or fragment, and only the root or `/mcp` path.
- Only a restricted set of single-line TOML tables, strings, booleans, integers and arrays is supported. Ambiguous syntax, escaped strings, inline tables, multiline values and duplicate keys can cancel the import. The primary file stays unchanged.
- Existing B entries are preserved, even when A is edited or an allowlist entry is removed. Nested tables, extra settings, command servers, environment variables, headers, approvals and credentials are ineligible. No sign-in or service request is performed by the importer. A running B is only focused.
- With an approved import, a mode `0600` snapshot of **B’s previous configuration** is saved at `~/.codex-b/config-before-<UUID>.toml`. It can contain private settings. The launcher verifies staged bytes and checks the previous contents again before committing. Do not edit either config during import.

## Rollback

Quit B. Move the allowlist aside. Keep a private copy of the current B config, then restore the chosen `config-before-*.toml` to `~/.codex-b/home/config.toml` with mode `0600`. An empty snapshot represents a previously empty or absent config. Reopen Codex 2. Retain the original backup until verified.

For third-party identity checks, use a read-only operation supported by that service. Some [MCP credential backends](https://github.com/openai/codex/blob/main/codex-rs/rmcp-client/src/oauth.rs) can reuse credentials across profiles. See also [the reported refresh conflict](https://github.com/openai/codex/issues/59717).
