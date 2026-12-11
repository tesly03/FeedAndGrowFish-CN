@echo off
chcp 65001 >nul
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0ChinesePatchBackup\Uninstall-Chinese.ps1" -DeferredSelfDelete %*
if errorlevel 1 (
  echo.
  echo Uninstall was not completed. Check the message above and try again.
  echo.
  pause
  exit /b 1
)
echo.
echo Chinese patch uninstalled successfully.
echo.
pause
if exist "%~dp0ChinesePatchBackup\.delete_uninstall_cmd" (
  del /f /q "%~dp0ChinesePatchBackup\.delete_uninstall_cmd" >nul 2>&1
  del /f /q "%~f0" >nul 2>&1 & exit /b 0
)
exit /b 0
