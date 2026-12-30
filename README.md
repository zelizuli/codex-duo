# Codex Duo

[简体中文](README.zh-Hans.md) · [Verification checklist](VERIFY.md) · [MIT license](LICENSE)

Open a second Codex desktop profile on the same Mac. Both windows use your existing OpenAI installation. **Codex 2** is a small Swift launcher that opens or focuses the second window and then exits.

This is an independent community project. Desktop profile flags can change between OpenAI releases. The launcher uses AppKit, Foundation, Security and Darwin, with no third-party dependencies. The official desktop client runs separately.

## Install from source

You need macOS 14 or later, a Swift 6 toolchain with the macOS SDK, and the official ChatGPT desktop app that includes Codex. The client may have a higher OS requirement. Keep one installed copy with bundle ID `com.openai.codex`. The older ChatGPT Classic app is incompatible.

```sh
git clone https://github.com/zelizuli/codex-duo.git
cd codex-duo
make test
make check install
open "$HOME/Applications/Codex 2.app"
```

The build is locally ad-hoc signed. No Developer ID, administrator password or binary download is needed for the launcher. To replace a previous install, move the existing launcher aside first. Leave the profile directory in place.

1. Open the official app as usual and finish signing in to your primary account.
2. Open **Codex 2**. Check which account the login browser offers. Sign in with the other account and confirm its workspace in the new window. If you unexpectedly see the first account, stop and check the profile paths before signing out of anything.
3. Drag `~/Applications/Codex 2.app` to the Dock for quick access. Both running clients can display the same icon. Open the launcher again to focus the second one. Hold **Option** while opening for process IDs, Chrome registration and window switching.

For a read-only status report, run the bundled Swift executable. A PID of zero means the profile could not be identified.

```sh
"$HOME/Applications/Codex 2.app/Contents/MacOS/CodexDuo" --status
```

## What changes on disk

| Data | Primary defaults | Second profile |
| --- | --- | --- |
| Codex configuration, local sessions, file-based sign-in and SQLite | `~/.codex` | `~/.codex-b/home` |
| Desktop profile, cookies, cache and single-instance lock | `~/Library/Application Support/Codex` | `~/.codex-b/data` |
| Launcher marker, optional import policy and backups | None | `~/.codex-b` |

The launcher checks the OpenAI signature, refuses ambiguous installations, creates private directories with mode `0700` and checks for unsafe links and conflicting locations. It refuses to adopt an unrecognized `~/.codex-b`. It does not read the contents of `auth.json`, change the primary configuration, patch the official client or run a background service.

[NSWorkspace](https://developer.apple.com/documentation/appkit/nsworkspace/openconfiguration) requests a new instance with `CODEX_HOME` and `CODEX_SQLITE_HOME` set to the second home, plus `CODEX_ELECTRON_USER_DATA_PATH` and `--user-data-dir` set to the second desktop profile. It checks that a new client process actually owns that profile's `SingletonLock`. The same lock and client identity are used on later clicks. A database override in the second config is rejected because [the config can take precedence](https://learn.chatgpt.com/docs/config-file/environment-variables).

### Updates

The launcher asks the second instance to skip Sparkle checks with `CODEX_SPARKLE_ENABLED=false`. This is a version-dependent hint. Finish tasks, quit the second client normally, update through the primary app, then reopen Codex 2. Recheck login, database paths and browser routing after upgrades.

### Sharing tools

- [User and project skills](https://learn.chatgpt.com/docs/build-skills) can live in `~/.agents/skills` and `.agents/skills`. Trusted projects can share `AGENTS.md` and [project MCP configuration](https://learn.chatgpt.com/docs/extend/mcp). Review project code before granting trust.
- [Optional MCP import](SHARING.md) is disabled by default. It previews additions for individually approved HTTPS services before a cold start. Existing services are never replaced. Commands, arguments, secrets and OAuth data are excluded.
- The two clients run as the same macOS user. Files, Git, SSH, Keychain entries, system permissions and control of the desktop can overlap. Use distinct worktrees for concurrent edits. Keep browser and computer control on one side. Check the effective identity of each connected service separately.
- The official clients can rewrite Chrome’s shared native host registration. Status shows a snapshot of the standard Chrome manifest. It cannot prove the destination of an actual request. Codex Duo never repairs or rewrites browser registrations.

## Remove or roll back

Quit the second client after its work finishes. Remove only `~/Applications/Codex 2.app` and its Dock shortcut. All profile data stays in place. To disable future imports, move `~/.codex-b/mcp-allowlist.json` aside. See [backup recovery](SHARING.md) to undo a specific import.

## Contributing

Run `make test` and `make check`, then follow [VERIFY.md](VERIFY.md). Report the macOS version, desktop version and the failed step. Keep account names, logs, configuration, database contents and tokens out of issues.

Thanks to the participants in [OpenAI issue #31778](https://github.com/openai/codex/issues/31778) and the maintainers of [ChatGPT Multi-Accounts](https://github.com/AI-Native-Lab/chatgpt-multi-accounts/blob/main/docs/how-it-works.md) for documenting community experience with desktop profiles and browser routing.
