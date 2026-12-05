<#
.SYNOPSIS
  Pre-merge / pre-CI hard-gate code reviewer powered by Codex CLI (two-tier severity: BLOCK vs SUGGESTION).
.EXAMPLE
  codex-review
  codex-review D:\my-project --base main
  codex-review D:\my-project --base main --sensitive
  codex-review D:\my-project --uncommitted
#>
param(
    [switch]$Help,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Rest
)

$ErrorActionPreference = "Stop"
[Console]::InputEncoding  = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding           = [System.Text.Encoding]::UTF8

function Show-Usage {
    Write-Host @"
codex-review - 合并前代码审查门禁（只读模式，两级判定：BLOCK / SUGGESTION）

用法:
  codex-review [仓库目录] [选项]

选项:
  --base <分支>      对比指定基准分支（如 main）审查改动
  --commit <SHA>     审查指定单次提交
  --uncommitted      审查当前未提交改动（未传 --base/--commit 时默认启用）
  --sensitive        敏感改动（涉及资金、权限/登录、对外发消息、删数据）自动升档为 xhigh
  --model <模型>     默认: gpt-6.2-sol（可用 CODEX_REVIEW_MODEL 覆盖，填 default 用本地默认）
  --effort <档位>    覆盖推理档位（默认 high，--sensitive 时为 xhigh）
  --out <文件>       将审查结果写入文件
  -h, --help         显示本帮助
"@
}

$targetDir = (Get-Location).Path
$baseBranch = ""
$commitSha = ""
$uncommitted = $false
$sensitive = $false
$model = if ($env:CODEX_REVIEW_MODEL) { $env:CODEX_REVIEW_MODEL } else { "gpt-6.2-sol" }
$effort = if ($env:CODEX_REVIEW_EFFORT) { $env:CODEX_REVIEW_EFFORT } else { "" }
$outFile = ""

$positional = New-Object System.Collections.Generic.List[string]
for ($i = 0; $i -lt $Rest.Count; $i++) {
    $arg = $Rest[$i]
    switch ($arg) {
        { $_ -in @("-h", "--help") } { $Help = $true }
        "--base"        { if ($i + 1 -lt $Rest.Count) { $baseBranch = $Rest[++$i] } }
        "--commit"      { if ($i + 1 -lt $Rest.Count) { $commitSha  = $Rest[++$i] } }
        "--uncommitted" { $uncommitted = $true }
        "--sensitive"   { $sensitive = $true }
        "--model"       { if ($i + 1 -lt $Rest.Count) { $model   = $Rest[++$i] } }
        "--effort"      { if ($i + 1 -lt $Rest.Count) { $effort  = $Rest[++$i] } }
        "--out"         { if ($i + 1 -lt $Rest.Count) { $outFile = $Rest[++$i] } }
        default         { $positional.Add($arg) }
    }
}

if ($Help) {
    Show-Usage
    exit 0
}

if ($positional.Count -ge 1) {
    $targetDir = $positional[0]
}

if (-not (Test-Path -LiteralPath $targetDir -PathType Container)) {
    Write-Error "目录不存在: $targetDir"
    exit 1
}

if (-not $effort) {
    $effort = if ($sensitive) { "xhigh" } else { "high" }
}

if ($effort -notin @("low", "medium", "high", "xhigh", "max")) {
    Write-Error "无效的推理档位: $effort（允许值: low | medium | high | xhigh | max）"
    exit 1
}

$resolvedDir = (Resolve-Path -LiteralPath $targetDir).Path

$diffScope = ""
if ($baseBranch) {
    $diffScope = "使用 `git diff $baseBranch...HEAD` 和 `git status` 检查当前分支相对 $baseBranch 的全部改动。"
} elseif ($commitSha) {
    $diffScope = "使用 `git show $commitSha` 检查该次提交的全部改动。"
} else {
    $diffScope = "使用 `git status`、`git diff` 和 `git diff --cached` 检查当前工作区与暂存区的全部未提交改动。"
}

$prompt = @"
你现在担任合并前代码审查门禁（只读模式，严禁修改任何文件）。
请先在当前仓库中执行：$diffScope
并结合相关源码上下文，按严格的【两级严重度】标准审查本次改动：

1. **BLOCK（必须阻断合并）**——仅限严重、确定且能讲清因果链的缺陷：
   - 算错钱/数值与账务错误
   - 丢数据、数据损坏、静默覆盖
   - 越权、鉴权/登录绕过、密钥/敏感信息泄露
   - 对外发错消息或误触发外部写操作
   - 必然导致构建失败、崩溃、死循环或线上事故的 Bug
   - 同一事实/规则明显改漏同类入口或留下前后矛盾
2. **SUGGESTION（非阻断建议）**：
   - 代码风格、命名、注释、轻微性能或可读性优化，仅记录，绝不因此判 BLOCK。

输出格式（用简洁中文，第一行必须严格二选一）：
VERDICT: PASS 或 VERDICT: BLOCK

### BLOCK 项（无则写“无”）
- [文件:行号] 问题描述 → 触发路径与后果 → 建议改法（以及是否应补类型检查/守卫测试拦住同类错误）

### SUGGESTION 项（无则写“无”）
- [文件:行号] 简要建议
"@

$argsList = @(
    "exec",
    "--sandbox", "read-only",
    "--ephemeral",
    "-C", $resolvedDir,
    "-c", "model_reasoning_effort=`"$effort`""
)

if ($model -and $model -ne "default") {
    $argsList += @("-m", $model)
}
if ($outFile) {
    $argsList += @("-o", $outFile)
}

$argsList += "-"

$prompt | & codex @argsList
exit $LASTEXITCODE
