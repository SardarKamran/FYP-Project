@echo off
setlocal
pushd "%~dp0admin_panel" || exit /b 1
if not exist "node_modules\firebase-admin\package.json" (
  call npm.cmd ci --no-audit --no-fund
  if errorlevel 1 exit /b 1
)
set "GOOGLE_APPLICATION_CREDENTIALS="
set /p "GOOGLE_APPLICATION_CREDENTIALS=Full path to private Firebase Admin JSON outside this project: "
node setup.js
pause
popd
