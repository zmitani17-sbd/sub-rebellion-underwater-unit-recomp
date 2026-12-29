@echo off
rem The test station: start it once and leave the window open. See the top of "Test station.ps1" for what it does.
cd /d "%~dp0"
if not exist "tools\portable\env.ps1" (
  echo Put this file in the same folder as Start.cmd, then run it again.
  pause
  exit /b 1
)
title Sub Rebellion test station
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Test station.ps1"
echo.
echo The test station has stopped. Start it again whenever you like.
pause
