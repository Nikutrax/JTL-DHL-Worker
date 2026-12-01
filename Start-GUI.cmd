@echo off
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0GUI\ShippingWorker-GUI.ps1"
if errorlevel 1 pause
