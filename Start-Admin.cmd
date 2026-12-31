@echo off
setlocal
pushd "%~dp0admin_panel" || exit /b 1
where node.exe >nul 2>nul || (echo Install Node.js 22 or newer first. & pause & exit /b 1)
if not exist "node_modules\firebase-admin\package.json" (
  call npm.cmd ci --no-audit --no-fund
  if errorlevel 1 goto failed
)
if not exist "%LOCALAPPDATA%\LabourLink\Admin\access.json" (
  node setup.js
  if errorlevel 1 goto failed
)
node server.js --open
if errorlevel 1 goto failed
popd
exit /b 0
:failed
echo Check the error above. Run Setup-Admin.cmd if your account or key location changed.
pause
popd
exit /b 1
