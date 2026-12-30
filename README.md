# Codex Duo

**Keep two Codex accounts open on one Mac.** Use your work account for a long-running task, then open a personal project in the other window without signing out.

An open-source project by **[Lunar Society](https://www.lunarsocietylabs.com/en/about/)** · Native Swift · macOS 14+ · [MIT](LICENSE) · [简体中文](README.zh-Hans.md)

[Latest release](https://github.com/zelizuli/codex-duo/releases/latest) · [Install from source](#install) · [Chrome handoff](#chrome-handoff) · [Report your setup](https://github.com/zelizuli/codex-duo/issues/new?template=compatibility.yml) · [First contributions](https://github.com/zelizuli/codex-duo/labels/good%20first%20issue)

| Open or select | What happens |
| --- | --- |
| Official ChatGPT app | Open your existing profile, **① (A)**. |
| **Codex 2** | Open **② (B)** from the same installation or bring its window forward. |
| **Codex** in the menu bar | Switch to a running ①, open or focus ②, or bring up the Chrome handoff panel. |
| Hold **Option** while opening **Codex 2** | Go directly to the panel to choose a profile or prepare a tab handoff. |

**In 1.2.0, the switcher stays in the menu bar.** It shows **Codex ①** or **Codex ②** when that profile is in front and **Codex ①②** when another app is active. Choose **Quit switcher only** to remove the menu bar item while leaving both clients running and signed in.

Each profile has its own local sessions, SQLite databases, cookies and desktop settings. The launcher has no third-party dependencies.

**Tested on Apple Silicon with macOS 27.2.1 and ChatGPT 26.1218.102019.** We checked the open database files, reopened B while A stayed running and confirmed two distinct signed-in accounts. [See the checks and remaining limits](VERIFY.md). This is an independent community project. Desktop launch flags may change.

## Install

Use a Swift 6 toolchain with the macOS SDK. Install one copy of the official ChatGPT desktop app with Codex, bundle ID `com.openai.codex`. ChatGPT Classic is incompatible. The official app may require a newer version of macOS.

```sh
git clone https://github.com/zelizuli/codex-duo.git
cd codex-duo
make test
make check install
```

This builds and signs the launcher locally. To upgrade, quit the menu bar switcher if it's running, move the old launcher aside and repeat the install step with the new source. Keep both profile directories.

1. Sign in to your primary account using the official app.
2. In Finder, press **Shift–Command–G**, enter `~/Applications` and open **Codex 2.app**. Check which account the login browser offers and verify the second workspace in the new window. Stop if it shows your first account unexpectedly.
3. Drag **`~/Applications/Codex 2.app`** from Finder to the Dock. Both running clients can appear as **ChatGPT**. Avoid pinning either ChatGPT icon as your shortcut to the second profile.

## Chrome handoff

**We verified the first step with both plugins enabled.** A used the Chrome extension to change a test tab’s marker from `-ready` to `-a`. We still need to [verify that B can take over the same tab and A can read back B’s marker](https://github.com/zelizuli/codex-duo/issues/1).

Finish the first task and release the tab before asking the other window to use it. Both accounts can see the same signed-in browser session if they have permission.

1. Choose **Switch profiles & Chrome…** from the **Codex** menu or hold **Option** while opening **Codex 2**. Paste the exact address of a **public** HTTPS tab without query parameters or a private path. You can also choose **Open test tab**.
2. Choose **Copy & switch** for A or B. Codex Duo copies a suggested `@Chrome` prompt to the system clipboard and switches windows. Review the text and destination before sending it yourself.
3. For an ordinary page, the prompt requests the title only. On the [test page](VERIFY.md#chrome-handoff-check), it requests a change to a unique URL fragment so the next account can check the result.

The panel shows the path registered for a future Chrome connection and the number of detected helper processes. **Neither identifies the account operating a tab.** A [Chrome messaging port](https://developer.chrome.com/docs/extensions/develop/concepts/native-messaging#native-messaging-protocol) can remain open after registration changes. The launcher does not change that registration, control an existing port or submit prompts. If a tab is busy or unavailable, stop and let the first task finish.

## What stays separate

| Data | Primary defaults | Second profile |
| --- | --- | --- |
| Config, file-based sign-in, local sessions and SQLite | `~/.codex` | `~/.codex-b/home` |
| Desktop cache, cookies and instance lock | `~/Library/Application Support/Codex` | `~/.codex-b/data` |
| Launcher marker, optional policy and backups | None | `~/.codex-b` |

Codex Duo checks the OpenAI signature and rejects ambiguous installations, unknown profile roots, unsafe links and conflicting database settings. New private directories use mode `0700`. The launcher never reads the contents of `auth.json`, patches the client or edits the primary configuration.

[NSWorkspace](https://developer.apple.com/documentation/appkit/nsworkspace/openconfiguration) launches the second process with `CODEX_HOME` and `CODEX_SQLITE_HOME` pointing to its home. `CODEX_ELECTRON_USER_DATA_PATH` and `--user-data-dir` select its desktop data. The launcher verifies the new process holds the expected `SingletonLock`. A `sqlite_home` setting can [override the database location](https://learn.chatgpt.com/docs/config-file/environment-variables) and is rejected in B.

```sh
"$HOME/Applications/Codex 2.app/Contents/MacOS/CodexDuo" --status
```

A PID of zero means that profile could not be identified. Chrome diagnostics read the standard manifest and the process names of Chrome's immediate children. The launcher does not scan tab titles, browser history or the clipboard.

## Shared tools and limits

- Use [skills](https://learn.chatgpt.com/docs/build-skills) from `~/.agents/skills` or a project's `.agents/skills`. Review trusted project instructions and [MCP settings](https://learn.chatgpt.com/docs/extend/mcp) before sharing them.
- [Optional MCP import](SHARING.md) starts disabled. Only approved HTTPS services can be added after a preview. Existing services, command lines and credentials stay untouched.
- The profiles share one macOS user. Files, Git, SSH, Keychain entries and desktop permissions can overlap. Check third-party identities independently and use separate worktrees for parallel edits.

## Updates and removal

Finish tasks, quit B normally, update the official client from A, and reopen Codex 2. The launcher passes `CODEX_SPARKLE_ENABLED=false` to B as a version-dependent hint. Recheck sign-in and browser behavior after upgrades.

To remove Duo, quit the menu bar switcher and quit B separately when its work is done. Move `~/Applications/Codex 2.app` aside and remove its Dock shortcut. Keep both data directories. [Backup and recovery](SHARING.md) covers optional imports.

## Help us test the next release

A Mac we have not tested is a useful contribution. [Report your version](https://github.com/zelizuli/codex-duo/issues/new?template=compatibility.yml), improve a translation or [pick a first issue](https://github.com/zelizuli/codex-duo/labels/good%20first%20issue). Partial results and failures are welcome. Leave account details and raw logs out of issues.

[Contributing](CONTRIBUTING.md) · [Community expectations](CODE_OF_CONDUCT.md) · [Security](SECURITY.md) · [Build checks](https://github.com/zelizuli/codex-duo/actions/workflows/macos.yml)

Thanks to contributors to [OpenAI issue #31778](https://github.com/openai/codex/issues/31778) and [ChatGPT Multi-Accounts](https://github.com/AI-Native-Lab/chatgpt-multi-accounts/blob/main/docs/how-it-works.md) for documenting earlier experiments.
