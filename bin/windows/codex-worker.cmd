@echo off
chcp 65001 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0codex-worker.ps1" %*
exit /b %ERRORLEVEL%
