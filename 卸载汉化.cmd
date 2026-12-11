@echo off
chcp 65001 >nul
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0ChinesePatchBackup\Uninstall-Chinese.ps1"
if errorlevel 1 (
  echo.
  echo Uninstall was not completed. Close the game and run this file again.
) else (
  echo.
  echo Chinese patch uninstalled successfully.
)
echo.
pause
