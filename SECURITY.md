# Security and privacy

Please use [GitHub private vulnerability reporting](https://github.com/zelizuli/codex-duo/security/advisories/new) for issues involving credential exposure, unintended account access, untrusted executable selection or profile corruption. Report behavior on the latest release or main branch when possible.

Include the affected versions, a minimal reproduction with invented profile names and the expected outcome. Do not send tokens, real browser URLs, identity details, configuration files, full logs, screenshots of real accounts or database extracts. If you discover exposed credentials, use the provider's own account settings to address them.

The two profiles run as one macOS user. They share operating-system permissions, browser sessions and potentially some Keychain entries. A launcher cannot enforce account isolation for third-party services. The Chrome helper count and registration path are hints. Neither authenticates a browser session.

## 私密报告

涉及凭据、越权访问、客户端选择或数据损坏时，请通过 [GitHub 私密渠道](https://github.com/zelizuli/codex-duo/security/advisories/new) 反馈。请使用模拟账号和最少复现步骤，省略真实链接、配置文件、截图、日志和数据库。
