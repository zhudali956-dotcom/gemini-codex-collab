<#
.SYNOPSIS
  Repository guard checks: required files, JSON/SVG validity, PowerShell/Bash syntax, --help smoke tests, LF line endings, and secret/permission hygiene.
#>
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

$repoRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$failures = New-Object System.Collections.Generic.List[string]

function Assert-Condition {
    param([bool]$Condition, [string]$Message)
    if ($Condition) {
        Write-Host "[PASS] $Message"
    } else {
        Write-Host "[FAIL] $Message"
        $failures.Add($Message)
    }
}

# 1. Required files
$required = @(
    "README.md",
    "INSTALL_FOR_AI.md",
    "LICENSE",
    "assets\workflow.svg",
    "plugin\gemini-codex-collab\plugin.json",
    "plugin\gemini-codex-collab\rules\AGENTS.md",
    "plugin\gemini-codex-collab\skills\codex-collab\SKILL.md",
    "presets\frontend-minimal.md",
    "bin\windows\codex-plan.ps1",
    "bin\windows\codex-plan.cmd",
    "bin\windows\codex-worker.ps1",
    "bin\windows\codex-worker.cmd",
    "bin\windows\codex-review.ps1",
    "bin\windows\codex-review.cmd",
    "bin\unix\codex-plan",
    "bin\unix\codex-worker",
    "bin\unix\codex-review",
    "install.ps1",
    "install.sh"
)
foreach ($rel in $required) {
    $full = Join-Path $repoRoot $rel
    Assert-Condition (Test-Path -LiteralPath $full) "文件存在: $rel"
}

# 2. JSON & SVG validity
try {
    $pkg = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot "plugin\gemini-codex-collab\plugin.json") | ConvertFrom-Json
    Assert-Condition ($pkg.name -eq "gemini-codex-collab" -and [bool]$pkg.version) "plugin.json 结构有效"
} catch {
    Assert-Condition $false "plugin.json 解析失败: $_"
}

try {
    [xml]$svg = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot "assets\workflow.svg")
    Assert-Condition ($svg.DocumentElement.LocalName -eq "svg") "assets/workflow.svg XML 结构有效"
} catch {
    Assert-Condition $false "assets/workflow.svg XML 解析失败: $_"
}

# 3. PowerShell AST syntax checks
$psFiles = Get-ChildItem -Path $repoRoot -Recurse -Include "*.ps1"
foreach ($f in $psFiles) {
    $tokens = $null
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errors)
    Assert-Condition ($errors.Count -eq 0) "PowerShell 语法检查: $($f.Name)"
}

# 4. Windows smoke tests (--help and -DryRun)
foreach ($cmd in @("codex-plan.cmd", "codex-worker.cmd", "codex-review.cmd")) {
    $p = Join-Path $repoRoot "bin\windows\$cmd"
    $out = & $p --help 2>&1
    Assert-Condition ($LASTEXITCODE -eq 0 -and ($out -join "`n").Length -gt 20) "Windows 命令 --help 正常: $cmd"
}
$dryOut = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repoRoot "install.ps1") -DryRun 2>&1
Assert-Condition ($LASTEXITCODE -eq 0 -and ($dryOut -join "`n") -match "DryRun") "install.ps1 -DryRun 正常"

# 5. Unix scripts LF check & optional bash syntax/smoke check
$unixFiles = @(
    (Join-Path $repoRoot "install.sh"),
    (Join-Path $repoRoot "bin\unix\codex-plan"),
    (Join-Path $repoRoot "bin\unix\codex-worker"),
    (Join-Path $repoRoot "bin\unix\codex-review")
)
foreach ($uf in $unixFiles) {
    $bytes = [System.IO.File]::ReadAllBytes($uf)
    $hasCR = $bytes -contains 13
    Assert-Condition (-not $hasCR) "Unix 脚本使用 LF 换行符: $(Split-Path -Leaf $uf)"
}

$bashExe = $null
$gitCmd = Get-Command "git" -ErrorAction SilentlyContinue
if ($gitCmd) {
    $gitRoot = Split-Path -Parent (Split-Path -Parent $gitCmd.Source)
    $candidate = Join-Path $gitRoot "bin\bash.exe"
    if (Test-Path -LiteralPath $candidate) { $bashExe = $candidate }
}
if (-not $bashExe) {
    $bashCmd = Get-Command "bash" -All -ErrorAction SilentlyContinue | Where-Object { $_.Source -notmatch "System32\\bash\.exe$" } | Select-Object -First 1
    if ($bashCmd) { $bashExe = $bashCmd.Source }
}
if ($bashExe) {
    foreach ($uf in $unixFiles) {
        $unixPath = $uf -replace "\\", "/"
        & $bashExe -n $unixPath 2>&1 | Out-Null
        Assert-Condition ($LASTEXITCODE -eq 0) "Bash 语法检查: $(Split-Path -Leaf $uf)"
    }
    foreach ($name in @("codex-plan", "codex-worker", "codex-review")) {
        $unixPath = (Join-Path $repoRoot "bin\unix\$name") -replace "\\", "/"
        $bOut = & $bashExe $unixPath --help 2>&1
        Assert-Condition ($LASTEXITCODE -eq 0 -and ($bOut -join "`n").Length -gt 20) "Unix 命令 --help 正常: $name"
    }
    $shDryOut = & $bashExe ((Join-Path $repoRoot "install.sh") -replace "\\", "/") --dry-run 2>&1
    Assert-Condition ($LASTEXITCODE -eq 0 -and ($shDryOut -join "`n") -match "DryRun") "install.sh --dry-run 正常"
}

# 6. Hygiene & permission guard checks
$allFiles = Get-ChildItem -Path $repoRoot -Recurse -File | Where-Object { $_.FullName -notmatch "\\\.git\\" -and $_.Name -ne "verify.ps1" }
foreach ($f in $allFiles) {
    $text = Get-Content -Raw -Encoding UTF8 $f.FullName
    Assert-Condition ($text -notmatch "C:\\Users\\Administrator") "无本机绝对路径泄露: $($f.Name)"
    Assert-Condition ($text -notmatch "codex-ask") "无过时命令残留 (codex-ask): $($f.Name)"
}

$execScripts = Get-ChildItem -Path (Join-Path $repoRoot "bin") -Recurse -File
foreach ($s in $execScripts) {
    $text = Get-Content -Raw -Encoding UTF8 $s.FullName
    Assert-Condition ($text -notmatch "dangerously-bypass-approvals-and-sandbox|danger-full-access") "脚本无高权限越权参数: $($s.Name)"
}

Write-Host ""
if ($failures.Count -gt 0) {
    Write-Error "自检失败，共 $($failures.Count) 项未通过。"
    exit 1
}
Write-Host "全部自检通过！"
exit 0
