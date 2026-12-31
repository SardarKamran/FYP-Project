@echo off
setlocal
pushd "%~dp0"
if not "%~1"=="" set "GOOGLE_APPLICATION_CREDENTIALS=%~f1"
if defined GOOGLE_APPLICATION_CREDENTIALS goto run
if exist "%APPDATA%\LabourLink\firebase-admin.json" goto run
echo Drag your Firebase Admin JSON file onto this shortcut to start notifications.
echo Keep that file outside the app project.
pause
popd
exit /b 1
:run
node functions\local-sender.js
if errorlevel 1 pause
popd
