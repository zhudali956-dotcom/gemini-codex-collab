<#
.SYNOPSIS
  Install gemini-codex-collab plugin and sandboxed Codex wrapper commands on Windows.
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\install.ps1
  powershell -ExecutionPolicy Bypass -File .\install.ps1 -WithFrontendPreset
#>
param(
    [switch]$WithFrontendPreset,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

$repoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$homeDir = [Environment]::GetFolderPath("UserProfile")
$pluginDst = Join-Path $homeDir ".gemini\config\plugins\gemini-codex-collab"
$binDst = Join-Path $homeDir ".local\bin"

$pluginSrc = Join-Path $repoRoot "plugin\gemini-codex-collab"
$winBinSrc = Join-Path $repoRoot "bin\windows"
$presetFile = Join-Path $repoRoot "presets\frontend-minimal.md"

if ($DryRun) {
    Write-Host "[DryRun] 插件安装目录: $pluginDst"
    Write-Host "[DryRun] 命令安装目录: $binDst"
    Write-Host "[DryRun] 附带前端规范模板: $WithFrontendPreset"
    exit 0
}

New-Item -ItemType Directory -Force -Path (Join-Path $pluginDst "rules") | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $pluginDst "skills\codex-collab") | Out-Null
New-Item -ItemType Directory -Force -Path $binDst | Out-Null

Copy-Item -Force (Join-Path $pluginSrc "plugin.json") (Join-Path $pluginDst "plugin.json")
Copy-Item -Force (Join-Path $pluginSrc "rules\AGENTS.md") (Join-Path $pluginDst "rules\AGENTS.md")
Copy-Item -Force (Join-Path $pluginSrc "skills\codex-collab\SKILL.md") (Join-Path $pluginDst "skills\codex-collab\SKILL.md")

if ($WithFrontendPreset -and (Test-Path $presetFile)) {
    $presetBody = (Get-Content -Raw -Encoding UTF8 $presetFile) -replace "(?s)^.*?(?=# 前端界面设计规范)", ""
    Add-Content -Path (Join-Path $pluginDst "rules\AGENTS.md") -Encoding UTF8 -Value ("`n`n" + $presetBody.Trim())
}

foreach ($file in @("codex-plan.ps1", "codex-plan.cmd", "codex-worker.ps1", "codex-worker.cmd", "codex-review.ps1", "codex-review.cmd")) {
    Copy-Item -Force (Join-Path $winBinSrc $file) (Join-Path $binDst $file)
}

# Ensure ~/.local/bin is in user PATH
$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
$pathParts = if ($userPath) { $userPath -split ";" | Where-Object { $_ } } else { @() }
if (-not ($pathParts | Where-Object { $_.TrimEnd("\") -ieq $binDst.TrimEnd("\") })) {
    $newUserPath = if ($userPath) { "$userPath;$binDst" } else { $binDst }
    [Environment]::SetEnvironmentVariable("Path", $newUserPath, "User")
    Write-Host "已将 $binDst 加入用户级 PATH（新开终端生效）"
}

Write-Host "安装完成:"
Write-Host "  插件目录: $pluginDst"
Write-Host "  命令目录: $binDst"
Write-Host ""
Write-Host "运行自检:"
& (Join-Path $binDst "codex-plan.cmd") --help | Select-Object -First 2
& (Join-Path $binDst "codex-worker.cmd") --help | Select-Object -First 2
& (Join-Path $binDst "codex-review.cmd") --help | Select-Object -First 2
Write-Host ""
Write-Host "提示：请新开一个 Antigravity 对话以加载最新全局协作规则。"
