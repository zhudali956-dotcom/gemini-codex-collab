<#
.SYNOPSIS
  Read-only independent technical planner powered by Codex CLI (replaces blind-review advisor).
.EXAMPLE
  codex-plan D:\my-project "用户原始需求与必要背景"
  codex-plan D:\my-project "需求说明" --model gpt-6.2-sol --effort xhigh --out plan.md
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
codex-plan - 只读独立方案军师（固定 read-only 沙箱，不修改任何文件）

用法:
  codex-plan <目录> "<任务说明（仅给用户原话+必要背景，不给主控草稿）>" [选项]

选项:
  --model / -Model <模型>     默认: gpt-6.2-sol（可用 CODEX_PLAN_MODEL 覆盖，填 default 用本地默认）
  --effort / -Effort <档位>   low | medium | high | xhigh | max（默认: high）
  --out / -OutFile <路径>     将最终回答同时写入指定文件
  -h, --help                  显示本帮助
"@
}

$model = if ($env:CODEX_PLAN_MODEL) { $env:CODEX_PLAN_MODEL } else { "gpt-6.2-sol" }
$effort = if ($env:CODEX_PLAN_EFFORT) { $env:CODEX_PLAN_EFFORT } else { "high" }
$outFile = ""
$positional = New-Object System.Collections.Generic.List[string]

for ($i = 0; $i -lt $Rest.Count; $i++) {
    $arg = $Rest[$i]
    switch ($arg) {
        { $_ -in @("-h", "--help", "-Help") } { $Help = $true }
        { $_ -in @("--model", "-Model") }     { if ($i + 1 -lt $Rest.Count) { $model = $Rest[++$i] } }
        { $_ -in @("--effort", "-Effort") }   { if ($i + 1 -lt $Rest.Count) { $effort = $Rest[++$i] } }
        { $_ -in @("--out", "-OutFile") }     { if ($i + 1 -lt $Rest.Count) { $outFile = $Rest[++$i] } }
        default                               { $positional.Add($arg) }
    }
}

if ($Help) {
    Show-Usage
    exit 0
}

if ($positional.Count -lt 2) {
    Show-Usage
    exit 1
}

$targetDir = $positional[0]
$task = $positional[1]

if ($effort -notin @("low", "medium", "high", "xhigh", "max")) {
    Write-Error "无效的推理档位: $effort（允许值: low | medium | high | xhigh | max）"
    exit 1
}

if (-not (Test-Path -LiteralPath $targetDir -PathType Container)) {
    Write-Error "目录不存在: $targetDir"
    exit 1
}

$resolvedDir = (Resolve-Path -LiteralPath $targetDir).Path

$prompt = @"
你现在担任独立技术方案军师（只读模式，严禁尝试修改、创建或删除任何文件）。
请基于当前目录的真实代码与配置，独立给出你的方案，不要迎合任何外部预设。

要求：
1. 凡是提及的文件路径、函数名、表结构、配置项，必须先实际读取核实；无法核实的内容必须显式标注【推测】。
2. 用简洁中文输出，包含以下 4 部分：
   - 核心方案与实现思路（尽量简单、少造概念）
   - 涉及改动范围与关键接口/数据结构
   - 边界条件、并发/数据/安全风险与潜在坑点
   - 需要人工拍板的取舍项（如有）

任务与背景：
$task
"@

$argsList = @(
    "exec",
    "--sandbox", "read-only",
    "--ephemeral",
    "--skip-git-repo-check",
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
