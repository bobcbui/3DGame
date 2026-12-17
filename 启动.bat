@echo off
chcp 65001 >nul
cd /d "%~dp0"
if exist "build\desktop\windows-x64\牛马宇宙.exe" (
  start "" "build\desktop\windows-x64\牛马宇宙.exe"
  exit /b
)
if not exist "node_modules\.bin\electron.cmd" (
  call npm.cmd ci
  if errorlevel 1 goto failed
)
call npm.cmd start
if not errorlevel 1 exit /b
:failed
echo 请检查 Node.js、Zig 和项目根目录下的构建日志。
pause
exit /b 1
