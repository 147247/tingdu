@echo off
chcp 65001 >nul
title 听读 - 一键发布到 GitHub
cd /d "%~dp0"

echo ============================================
echo    听读 - 一键开源发布到 GitHub
echo ============================================
echo.

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0publish.ps1"

echo.
pause
