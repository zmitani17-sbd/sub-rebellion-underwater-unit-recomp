@echo off
rem Unpacks the HD texture pack for Sub Rebellion (games\Sub-Rebellion\hd-textures-v2-part*.zip) into games\Sub-Rebellion\hd-textures.
rem The first version of the pack (hd-textures-part*.zip, replaced by v2) is removed first, and so are textures from an earlier unpack,
rem so the folder holds exactly this pack. switches.txt already points the game at that folder. The zip files are removed once unpacked.
setlocal
cd /d "%~dp0"
if not exist "games\Sub-Rebellion\hd-textures-v2-part01.zip" (
  echo The pack files are not here yet: games\Sub-Rebellion\hd-textures-v2-part01.zip is missing.
  pause
  exit /b 1
)
echo Unpacking the HD textures. This takes a minute or two.
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $dir='games\Sub-Rebellion'; Remove-Item \"$dir\hd-textures-part*.zip\" -ErrorAction SilentlyContinue; if (Test-Path \"$dir\hd-textures\") { Remove-Item \"$dir\hd-textures\*.dds\" -ErrorAction SilentlyContinue }; Get-ChildItem \"$dir\hd-textures-v2-part*.zip\" | Sort-Object Name | ForEach-Object { Write-Host $_.Name; Expand-Archive -LiteralPath $_.FullName -DestinationPath \"$dir\hd-textures\" -Force }; $n=(Get-ChildItem \"$dir\hd-textures\" -Filter *.dds).Count; Write-Host \"$n textures in games\Sub-Rebellion\hd-textures\"; if ($n -lt 1000) { exit 1 }; Remove-Item \"$dir\hd-textures-v2-part*.zip\""
if errorlevel 1 (
  echo.
  echo Unpacking stopped. Send Claude a screenshot of this window.
) else (
  echo.
  echo Done. Start the game as usual; F1, Texture pack switches the HD textures on and off.
)
pause
