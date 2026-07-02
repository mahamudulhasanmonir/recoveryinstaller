@echo off
title OnyxCentral Recovery Installer
:: Launcher for the modern PowerShell Recovery Installer
:: Bypasses execution policy for this single run only
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install-Recovery.ps1"
if %errorlevel% neq 0 (
    echo.
    echo Script exited with error code %errorlevel%
    pause
)
