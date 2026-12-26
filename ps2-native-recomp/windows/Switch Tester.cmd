@echo off
rem Sub Rebellion switch tester: turns the lighting effects on one at a time while the game runs and logs how each one went.
rem Keep it in the ps2-native-recomp folder, next to Start.cmd. The execution policy is bypassed for this one start only.
start "" "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0Switch Tester.ps1"
