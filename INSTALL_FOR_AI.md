# AI 自助安装契约（INSTALL_FOR_AI）

> 本文档专供 **接收方的 AI 助手** 阅读和执行。当用户要求你安装本仓库中的 `gemini-codex-collab` 双模型协作模式时，请严格按以下步骤执行，**不要跳过前置检查，不要擅自删除用户已有配置，不要把高权限开关写入脚本**。

## 1. 目标

在当前用户机器上完成两项安装，使新会话自动启用「Gemini 主控 + Codex 三阶沙箱执行」协作工作流：

1. 将 Antigravity 插件 `plugin/gemini-codex-collab` 安装到 `~/.gemini/config/plugins/gemini-codex-collab`。
2. 将 3 个受限封装命令 `codex-plan`、`codex-worker`、`codex-review` 安装到 `~/.local/bin`，并确保 `~/.local/bin` 位于用户的 `PATH` 中。

## 2. 执行前检查（先查后做）

请先运行命令核实以下 4 项环境状态：

1. **操作系统**：判断是 Windows 还是 macOS / Linux。
2. **Codex CLI 状态**：执行 `codex --version` 检查是否已安装；检查 `~/.codex` 登录状态是否就绪（**严禁读取或打印用户的任何 token/凭据内容**）。若未安装或未登录，记录为待办项，仍可先完成文件安装并在结尾提示用户登录。
3. **Git 可用性**：执行 `git --version`。
4. **冲突检查**：检查 `~/.gemini/config/plugins/gemini-codex-collab` 或 `~/.local/bin/codex-*` 是否已存在。若已存在，**先提醒用户是否覆盖或备份原有文件**，获得确认后再覆盖。

## 3. 执行安装

优先运行仓库自带的安装脚本（脚本内部只复制插件和封装命令，不触碰任何凭据或无关目录）：

- **Windows（PowerShell）**：
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
  ```
- **macOS / Linux**：
  ```bash
  bash ./install.sh
  ```

### 可选模板询问规则

- `presets/frontend-minimal.md` 包含可选的极简前端界面规范与边做边说汇报风格，**默认不安装**。
- 仅在用户明确要求附带该规范时，才加参数 `-WithFrontendPreset`（Windows）或 `--with-frontend-preset`（macOS/Linux）。

### PATH 配置检查

- 如果 `~/.local/bin` 尚未加入 `PATH`：
  - **Windows**：`install.ps1` 会自动将其追加到当前用户的 `User` 级 `PATH`（不会动系统级 `PATH`）。
  - **macOS / Linux**：若 `echo "$PATH"` 未包含 `$HOME/.local/bin`，提示用户（或在用户同意后）将其加入 `~/.zshrc` 或 `~/.bashrc`：`export PATH="$HOME/.local/bin:$PATH"`。

## 4. 安装后自检（必须实际执行）

安装完成后，按顺序执行以下 3 条只读命令验证封装脚本可正常运行（均应以退出码 `0` 返回中文帮助说明）：

```bash
codex-plan --help
codex-worker --help
codex-review --help
```

同时核实以下文件已落盘：
- `~/.gemini/config/plugins/gemini-codex-collab/plugin.json`
- `~/.gemini/config/plugins/gemini-codex-collab/rules/AGENTS.md`
- `~/.gemini/config/plugins/gemini-codex-collab/skills/codex-collab/SKILL.md`

## 5. 模型兼容性提示

本套脚本默认使用 `gpt-6.2-sol`（plan/review）和 `gpt-6.2-astra`（worker）。如果用户账号使用其他模型名，指导用户设置环境变量即可，无需修改脚本源码：
- `CODEX_PLAN_MODEL` / `CODEX_WORKER_MODEL` / `CODEX_REVIEW_MODEL`（设为 `default` 时直接沿用 `~/.codex/config.toml` 的默认模型）。

## 6. 给用户的完成回执模板

安装并自检完成后，用简洁中文向用户汇报 4 件事：
1. 安装了哪些路径（插件目录 + 3 个命令位置）。
2. 自检结果（3 个 `--help` 是否全部通过，`codex` CLI 是否已就绪）。
3. 提醒用户：**重新开启一个新会话**，全局协作规则即自动生效。
4. 附上 3 句立即可试的口令（盲评方案 / 派后端模块 / 合并前审查）。
