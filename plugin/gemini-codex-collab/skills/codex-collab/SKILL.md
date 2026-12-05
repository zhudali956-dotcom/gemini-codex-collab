---
name: codex-collab
description: >-
  Orchestrate the Gemini (Antigravity) + GPT (Codex CLI) dual-model workflow using
  codex-plan (read-only blind planning), codex-worker (git worktree backend delegation),
  and codex-review (pre-merge hard gate). Activate when planning major changes,
  delegating standalone backend/algorithm modules to Codex, or running pre-merge code reviews.
---

# Gemini + Codex 双模型协同操作手册

本机 `~/.local/bin` 已配置 3 个受限封装命令（复用 `~/.codex` 的 Codex CLI 登录态），按阶段调用如下：

## 阶段一：大需求独立双方案盲评（`codex-plan`）

适用场景：架构设计、数据库/存储结构变更、跨模块重构、新服务集成。小需求跳过。

1. **信息隔离**：准备传给 `codex-plan` 的任务文本，**只放用户的原始需求 + 客观背景**，严禁包含你自己的草稿、结论或倾向。
2. **并行启动**：你自己查代码起草方案的同时，后台调用：
   ```bash
   codex-plan "<项目目录>" "<用户原话与必要背景>"
   ```
   - 默认模型：`gpt-6.2-sol`（可用环境变量 `CODEX_PLAN_MODEL` 或 `--model` 覆盖），推理档位：`high`（极复杂系统可加 `--effort xhigh`）。
   - 沙箱强制锁定为 `read-only` + `--ephemeral`，不会修改任何文件。
3. **代码核实与合并汇报**：
   - 对照仓库真实代码核实 Codex 方案中的每一处事实（尤其是它标注 `【推测】` 的地方）。
   - 合并成一份简洁方案交用户拍板，明确写清 4 栏：**双方一致 / 采纳 Codex / 不采纳 Codex 及理由 / 待用户拍板的取舍**。

## 阶段二：前端由你做，独立后端派给 `codex-worker`

适用场景：接口契约已定死、与 UI 页面解耦的独立后端模块、复杂算法、数据处理、性能优化。
（几十行的小改、前端/视觉/文案、联调、装依赖、git commit/push 均由你直接完成。）

1. **创建独立工作树**（防止与你当前分支改动冲突）：
   ```bash
   git worktree add ../<repo>-wt-<task> -b codex/<task>
   ```
2. **后台派活**（将定死的接口、文件路径、验收标准和需同步改的同类写清）：
   ```bash
   codex-worker "<工作树绝对路径>" "<完整任务单：接口定义 + 验收标准 + 约束>"
   ```
   - 默认模型：`gpt-6.2-astra`（可用环境变量 `CODEX_WORKER_MODEL` 或 `--model` 覆盖），推理档位：`xhigh`，沙箱强制锁定为 `workspace-write`。
   - 需要追加修改时续跑同一会话：
     ```bash
     codex-worker --resume <会话ID> "<工作树绝对路径>" "<追加指令>"
     ```
3. **验收与合并**：
   - Codex 返回后，在工作树中亲自查看 `git diff` 并运行测试/类型检查。
   - 验收通过后再合并回主开发分支，并清理工作树：
     ```bash
     git worktree remove "<工作树绝对路径>"
     ```

## 阶段三：合并前代码审查门禁（`codex-review`）

适用场景：功能完成准备提交/开 PR 合并前。

1. **执行审查**：
   - 审查未提交改动：
     ```bash
     codex-review "<仓库目录>" --uncommitted
     ```
   - 审查分支相对主分支的全部改动：
     ```bash
     codex-review "<仓库目录>" --base main
     ```
   - 涉及**资金、鉴权/登录、对外发消息、删除数据**等高危文件时，必须加 `--sensitive`（自动升档为 `xhigh`）：
     ```bash
     codex-review "<仓库目录>" --base main --sensitive
     ```
2. **两级处理与 2 轮上限**：
   - `VERDICT: PASS`：直接放行进入测试/合并/上线核实；`SUGGESTION` 项按性价比选择性采纳。
   - `VERDICT: BLOCK`：逐条核实 `BLOCK` 项，修复并在**同一次提交里补充类型检查或守卫测试**（防止同类错再发），然后重跑 `codex-review`。
   - **最多 2 轮**：若第 2 轮仍返回 `VERDICT: BLOCK`，停止自动死循环，把争议点和你的判断汇总交用户拍板。

## 阶段四：上线与本地验收

- 前端/网页改动调用 Antigravity 内置 Browser 子 Agent 按真实用户路径点一遍核实；
- 全部验证通过后，用简短中文向用户汇报最终结果与可见变化。
