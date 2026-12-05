<#
.SYNOPSIS
  Sandboxed Codex worker for interface-locked standalone backend/algorithm modules in a git worktree.
.EXAMPLE
  codex-worker D:\my-project-wt "实现模块 X，接口见 ...，验收标准 ..."
  codex-worker --resume <session-id> D:\my-project-wt "补充处理空数组边界"
#>
param(
    [switch]$Resume,
    [string]$Model = "",
    [string]$Effort = "",
    [string]$OutFile = "",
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
codex-worker - 独立工作树后端/算法执行器（固定 workspace-write 沙箱，禁止越权与 push）

用法:
  codex-worker <工作树目录> "<完整任务（含定死接口、验收标准、同类清单）>" [--model gpt-6.2-astra] [--effort xhigh] [--out <路径>]
  codex-worker --resume <会话ID> <工作树目录> "<追加指令>" [--model gpt-6.2-astra] [--effort xhigh]

约束:
  - 仅在指定工作树目录内写代码与跑本地测试
  - 禁止 git push、禁止安装全局依赖、禁止修改工作树之外的文件
  - 可用环境变量 CODEX_WORKER_MODEL / CODEX_WORKER_EFFORT 覆盖默认值（填 default 用本地默认）
  - 完成后由主控读 git diff、跑测试并决定合并
"@
}

if (-not $Model)  { $Model  = if ($env:CODEX_WORKER_MODEL)  { $env:CODEX_WORKER_MODEL }  else { "gpt-6.2-astra" } }
if (-not $Effort) { $Effort = if ($env:CODEX_WORKER_EFFORT) { $env:CODEX_WORKER_EFFORT } else { "xhigh" } }

$positional = New-Object System.Collections.Generic.List[string]
$sessionId = ""
for ($i = 0; $i -lt $Rest.Count; $i++) {
    $arg = $Rest[$i]
    switch ($arg) {
        { $_ -in @("-h", "--help") } { $Help = $true }
        "--resume" {
            $Resume = $true
            if ($i + 1 -lt $Rest.Count) {
                $sessionId = $Rest[++$i]
            }
        }
        "--model" {
            if ($i + 1 -lt $Rest.Count) { $Model = $Rest[++$i] }
        }
        "--effort" {
            if ($i + 1 -lt $Rest.Count) { $Effort = $Rest[++$i] }
        }
        "--out" {
            if ($i + 1 -lt $Rest.Count) { $OutFile = $Rest[++$i] }
        }
        default { $positional.Add($arg) }
    }
}

if ($Help) {
    Show-Usage
    exit 0
}

if ($Effort -notin @("low", "medium", "high", "xhigh", "max")) {
    Write-Error "无效的推理档位: $Effort（允许值: low | medium | high | xhigh | max）"
    exit 1
}

if ($Resume) {
    if (-not $sessionId -and $positional.Count -ge 3) {
        $sessionId = $positional[0]
        $worktreeDir = $positional[1]
        $task = $positional[2]
    } elseif ($sessionId -and $positional.Count -ge 2) {
        $worktreeDir = $positional[0]
        $task = $positional[1]
    } else {
        Show-Usage
        exit 1
    }
} else {
    if ($positional.Count -lt 2) {
        Show-Usage
        exit 1
    }
    $worktreeDir = $positional[0]
    $task = $positional[1]
}

if (-not (Test-Path -LiteralPath $worktreeDir -PathType Container)) {
    Write-Error "工作树目录不存在: $worktreeDir"
    exit 1
}

$resolvedDir = (Resolve-Path -LiteralPath $worktreeDir).Path

$guardedPrompt = @"
你现在作为受限执行器在独立工作树中完成指定开发任务。严格遵守以下边界：
1. 只修改当前工作树内的相关文件；严禁执行 git push、严禁修改全局配置、严禁顺手重构无关代码。
2. 严格遵循任务中定死的接口、验收标准与同类同步清单；遇到歧义优先以仓库真实代码为准并说明假设。
3. 改完后在当前目录运行相关类型检查与单元测试。
4. 最后用简洁中文回执：改了哪些文件、跑了什么检查及结果、是否有未覆盖的边界条件。

任务内容：
$task
"@

if ($Resume) {
    Push-Location -LiteralPath $resolvedDir
    try {
        $argsList = @(
            "exec", "resume",
            "-c", "model_reasoning_effort=`"$Effort`"",
            "-c", "sandbox_mode=`"workspace-write`"",
            "--skip-git-repo-check"
        )
        if ($Model -and $Model -ne "default") { $argsList += @("-m", $Model) }
        if ($OutFile) { $argsList += @("-o", $OutFile) }
        $argsList += @($sessionId, "-")
        $guardedPrompt | & codex @argsList
        exit $LASTEXITCODE
    } finally {
        Pop-Location
    }
} else {
    $argsList = @(
        "exec",
        "--sandbox", "workspace-write",
        "--skip-git-repo-check",
        "-C", $resolvedDir,
        "-c", "model_reasoning_effort=`"$Effort`""
    )
    if ($Model -and $Model -ne "default") { $argsList += @("-m", $Model) }
    if ($OutFile) { $argsList += @("-o", $OutFile) }
    $argsList += "-"
    $guardedPrompt | & codex @argsList
    exit $LASTEXITCODE
}
