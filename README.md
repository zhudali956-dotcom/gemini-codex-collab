# Gemini + Codex 双模型协同工作流

让 **Gemini（Antigravity）** 担任项目总指挥、前端视觉与真实路径验收，通过 3 个沙箱受限命令调度 **Codex（GPT）** 负责大方案盲评、独立后端/算法开发与合并前代码审查。

![Gemini + Codex 双模型协同工作流](./assets/workflow.svg)

> **最省事的安装方式（直接交给你的 AI）**：把这个仓库链接或本地文件夹发给你的 AI，对它说一句：
> `请阅读 INSTALL_FOR_AI.md，帮我把这套 Gemini + Codex 协作模式安装到本机并完成自检。`

---

## 核心分工

| 角色 | 负责范围 | 边界约束 |
| --- | --- | --- |
| **Gemini（Antigravity）** | 理解目标、拆解任务、前端/视觉/文案/交互、几十行内小改、装依赖、联调测试、读 `git diff` 合并、浏览器真实路径验收 | 禁止凭记忆猜代码；交付前必须按真实路径亲测 |
| **Codex · `codex-plan`** | 架构设计、数据结构变更、跨模块重构的独立双方案盲评 | 固定 `read-only` + `--ephemeral`，信息隔离不喂草稿 |
| **Codex · `codex-worker`** | 接口已定死、与 UI 解耦的独立后端、算法、数据处理、性能优化 | 固定 `workspace-write` + 独立 `git worktree`，禁止 `git push` |
| **Codex · `codex-review`** | 大改动或合并/开 PR 前的两级门禁审查（`BLOCK` / `SUGGESTION`） | 固定 `read-only`；敏感改动加 `--sensitive` 升档 `xhigh`；最多循环 2 轮 |

---

## 前置条件

1. 已安装 **Antigravity**（Gemini 主控环境，支持全局插件目录 `~/.gemini/config/plugins`）。
2. 已安装 **Codex CLI**（`codex` 命令在 PATH 中可用）并已完成登录（如 GPT Plus 登录态位于 `~/.codex`）。
3. 已安装 **Git**（用于 `git worktree` 隔离开发与 `codex-review` 差异检查）。

---

## 安装方式

### 方式一：让 AI 自动安装（推荐）

把本仓库发给你的 AI（或克隆到本地后让 AI 读取），直接发送：

```text
请严格按照 INSTALL_FOR_AI.md 安装 gemini-codex-collab，并把自检结果告诉我。
```

### 方式二：手动一键安装

**Windows（PowerShell）**：

```powershell
git clone https://github.com/zhudali956-dotcom/gemini-codex-collab.git
cd gemini-codex-collab
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

**macOS / Linux**：

```bash
git clone https://github.com/zhudali956-dotcom/gemini-codex-collab.git
cd gemini-codex-collab
bash ./install.sh
```

> 如果也想附加可选的「极简前端设计规范与边做边说习惯」，安装时加参数 `-WithFrontendPreset`（Windows）或 `--with-frontend-preset`（macOS/Linux）。

安装完成后，**新开一个 Antigravity 对话** 即可自动加载全局规则与技能。

---

## 日常怎么用（3 句常用口令）

1. **大需求先做双方案盲评**
   > 帮我用双模型盲评设计这个需求的完整方案，列出共识、分歧和需要我拍板的取舍。
2. **定好接口后派后端给 Codex**
   > 先把接口契约定死，前端你来做，把后端模块派给 `codex-worker` 在独立 worktree 里实现并跑通测试。
3. **合并前跑门禁审查**
   > 用 `codex-review` 审查当前分支改动；涉及权限和资金，加上 `--sensitive`。

---

## 自定义模型（如默认模型不可用）

三个封装命令支持通过命令行参数或环境变量覆盖默认模型与推理档位：

| 命令 | 默认模型 | 默认档位 | 覆盖环境变量 |
| --- | --- | --- | --- |
| `codex-plan` | `gpt-6.2-sol` | `high` | `CODEX_PLAN_MODEL` / `CODEX_PLAN_EFFORT` |
| `codex-worker` | `gpt-6.2-astra` | `xhigh` | `CODEX_WORKER_MODEL` / `CODEX_WORKER_EFFORT` |
| `codex-review` | `gpt-6.2-sol` | `high`（`--sensitive` 为 `xhigh`） | `CODEX_REVIEW_MODEL` / `CODEX_REVIEW_EFFORT` |

如果你的 Codex 账号使用的模型名不同，只需设置对应环境变量（设为 `default` 可直接沿用 `~/.codex/config.toml` 的默认模型），或在调用时传 `--model <模型名>`。

---

## 仓库结构

```text
gemini-codex-collab/
├── README.md                          # 给人看的图文指南
├── INSTALL_FOR_AI.md                  # 给 AI 看的标准化安装契约
├── assets/workflow.svg                # 协作流转总览图（矢量高清）
├── plugin/gemini-codex-collab/        # Antigravity 全局插件（规则 + 技能）
│   ├── plugin.json
│   ├── rules/AGENTS.md
│   └── skills/codex-collab/SKILL.md
├── bin/
│   ├── windows/                       # Windows PowerShell + CMD 封装命令
│   └── unix/                          # macOS / Linux Bash 封装命令
├── presets/frontend-minimal.md        # 可选扩展：极简前端界面规范与汇报节奏
├── install.ps1 / install.sh           # 一键安装脚本
└── tests/verify.ps1                   # 仓库完整性与脱敏守卫检查
```

---

## 可编辑流程图源码（Mermaid）

```mermaid
flowchart LR
    U[用户提出需求] --> G1[Gemini: 拆解目标与接口]
    G1 -.大需求信息隔离.-> C1[codex-plan<br/>只读盲评]
    C1 -.核实合并双方案.-> G1
    G1 --> G2[Gemini: 前端/视觉/小改/联调]
    G1 -.独立后端/算法.-> C2[codex-worker<br/>git worktree 沙箱]
    C2 -.读 diff 跑测试后合并.-> G2
    G2 --> C3[codex-review<br/>PASS / BLOCK 门禁]
    C3 -.BLOCK 修复并补测试<br/>最多 2 轮.-> G2
    C3 -.PASS.-> G4[Gemini: 浏览器真实路径验收与交付]
```

## 许可协议

[MIT](./LICENSE)
