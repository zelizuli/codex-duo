# Codex Duo

**Two Codex accounts. One Mac.**

Keep a code review running in your work account while you open a personal project in a second window. Both accounts stay signed in. When both windows say *ChatGPT*, the menu bar tells you which one is in front.

[Install from source](#install) · [Latest release](https://github.com/zelizuli/codex-duo/releases/latest) · [Report compatibility](https://github.com/zelizuli/codex-duo/issues/new?template=compatibility.yml)

Built by **[Lunar Society](https://www.lunarsocietylabs.com/en/about/)** in Swift for macOS. [MIT licensed](LICENSE). No third-party dependencies.

## Which window am I in?

| Menu bar | What's in front | What you can do |
| --- | --- | --- |
| **Codex ①** | Your original profile (A) | Choose ② to open or return to your second profile. |
| **Codex ②** | Your second profile (B) | Choose ① to return to the running primary window. |
| **Codex ①②** | Another app, or no profile identified | Open the menu to choose a profile. |

The numbers follow each profile even when you move the windows. **Quit switcher only** leaves both clients running.

## Why one installation works

Codex Duo launches the same signed desktop app twice. Each process has its own local sessions, database and desktop settings. The launcher leaves the official app and your primary configuration untouched.

We checked the files each process actually opened, then quit and reopened ②. It returned to its own database, both accounts stayed signed in, and ① kept running. [See the verification steps](VERIFY.md).

> **Before you start**
> This independent project shares your macOS user account across both profiles. Files, Keychain items and an external browser session can overlap. Use separate Git worktrees when editing the same repository.


## Install

**Source build only.** You need macOS 14 or later, Swift 6 and the macOS SDK. Install one copy of the official ChatGPT desktop app with Codex, bundle ID `com.openai.codex`. ChatGPT Classic is incompatible. The official app may require a newer version of macOS.

```sh
git clone https://github.com/zelizuli/codex-duo.git
cd codex-duo
make test
make check install
```

This builds and signs the launcher locally. We tested on Apple Silicon with macOS 27.2.1 and ChatGPT 26.1218.102019. Desktop launch options can change between releases. To upgrade, quit the menu bar switcher if it's running, move the old launcher aside and repeat the install step with the new source. Keep both profile directories.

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

**Have a different Mac or ChatGPT build?** Try opening Codex 2 twice. Tell us whether it returned to the same window. [Report your version](https://github.com/zelizuli/codex-duo/issues/new?template=compatibility.yml), improve the setup guide or [pick a first issue](https://github.com/zelizuli/codex-duo/labels/good%20first%20issue). Partial results and failures are welcome. Leave account details and raw logs out of issues.

[Contributing](CONTRIBUTING.md) · [Community expectations](CODE_OF_CONDUCT.md) · [Security](SECURITY.md) · [Build checks](https://github.com/zelizuli/codex-duo/actions/workflows/macos.yml)

Thanks to contributors to [OpenAI issue #31778](https://github.com/openai/codex/issues/31778) and [ChatGPT Multi-Accounts](https://github.com/AI-Native-Lab/chatgpt-multi-accounts/blob/main/docs/how-it-works.md) for documenting earlier experiments.
