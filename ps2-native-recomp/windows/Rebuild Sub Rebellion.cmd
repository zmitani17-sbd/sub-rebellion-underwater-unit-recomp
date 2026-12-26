@echo off
rem Builds Sub Rebellion again with the seabed fix, 21:9, maximum draw distance, sharper text, an unstretched HUD, camera options, texture filtering, ambient occlusion, shadows, light shafts, surface reflections, sun glints, water colour, caustics, absorption, murk, shimmer, bloom, shadow maps (steadier: the sub's own shadow fresh each frame, worked out at the lighting's size) the water of each place and a farther sonar ping (PS2_SONAR_RANGE) and smooth motion (PS2_SMOOTH, off until you set it). Shots and blasts no longer light the scene. Saves are kept.
setlocal
cd /d "%~dp0"
if not exist "tools\portable\env.ps1" (
  echo Put this file in the same folder as Start.cmd, then run it again.
  pause
  exit /b 1
)
set "MISSING="
findstr /c:"efu_ercpr" "runtime\include\ps2\vu_ops.hpp" >nul || set "MISSING=1"
findstr /c:"wide_aspect" "runtime\src\system.cpp" >nul || set "MISSING=1"
findstr /c:"g_scaled_rest" "runtime\src\system.cpp" >nul || set "MISSING=1"
findstr /c:"GSSharpText" "pcsx2-gs\pcsx2\GS\Renderers\HW\GSTextureCache.cpp" >nul || set "MISSING=1"
if not exist "pcsx2-gs\pcsx2\GS\Renderers\HW\GSSharpText.h" set "MISSING=1"
findstr /c:"ui_added" "runtime\include\ps2\generated.hpp" >nul || set "MISSING=1"
findstr /c:"ui_hook" "scripts\port.sh" >nul || set "MISSING=1"
if not exist "scripts\ui_hook.py" set "MISSING=1"
if not exist "games\Sub-Rebellion\ui.txt" set "MISSING=1"
findstr /c:"place == 13" "runtime\src\system.cpp" >nul || set "MISSING=1"
findstr /c:"anisotropy" "runtime\src\gs\pcsx2\game_list.cpp" >nul || set "MISSING=1"
findstr /c:"DoSceneLighting" "pcsx2-gs\pcsx2\GS\Renderers\HW\GSRendererHW.cpp" >nul || set "MISSING=1"
findstr /c:"scenelight" "cmake\pcsx2-gs.cmake" >nul || set "MISSING=1"
if not exist "pcsx2-gs\bin\resources\shaders\dx11\scenelight.fx" set "MISSING=1"
if not exist "pcsx2-gs\bin\resources\shaders\vulkan\scenelight.glsl" set "MISSING=1"
findstr /c:"scene_hook" "scripts\port.sh" >nul || set "MISSING=1"
if not exist "scripts\scene_hook.py" set "MISSING=1"
if not exist "games\Sub-Rebellion\scene.txt" set "MISSING=1"
findstr /c:"kScene" "runtime\src\gs\queue.hpp" >nul || set "MISSING=1"
findstr /c:"lamp_drawn" "runtime\src\system.cpp" >nul || set "MISSING=1"
findstr /c:"ps_water" "pcsx2-gs\bin\resources\shaders\vulkan\scenelight.glsl" >nul || set "MISSING=1"
findstr /c:"ps_shadowmap" "pcsx2-gs\bin\resources\shaders\vulkan\scenelight.glsl" >nul || set "MISSING=1"
findstr /c:"ps_envreflect" "pcsx2-gs\bin\resources\shaders\vulkan\scenelight.glsl" >nul || set "MISSING=1"
findstr /c:"s_offscreen_triangle" "pcsx2-gs\pcsx2\GS\GSState.h" >nul || set "MISSING=1"
findstr /c:"map_blocked" "pcsx2-gs\bin\resources\shaders\vulkan\scenelight.glsl" >nul || set "MISSING=1"
findstr /c:"shadow_softness" "pcsx2-gs\pcsx2\GS\Renderers\HW\GSRendererHW.cpp" >nul || set "MISSING=1"
findstr /c:"clip_culls" "runtime\include\ps2\vu_ops.hpp" >nul || set "MISSING=1"
findstr /c:"ps_temporal" "pcsx2-gs\bin\resources\shaders\vulkan\scenelight.glsl" >nul || set "MISSING=1"
findstr /c:"ps_shadowfill" "pcsx2-gs\bin\resources\shaders\vulkan\scenelight.glsl" >nul || set "MISSING=1"
findstr /c:"ShadowMapMul" "pcsx2-gs\pcsx2\GS\Renderers\Common\GSDevice.h" >nul || set "MISSING=1"
findstr /c:"ShadowRasterPlayer" "pcsx2-gs\pcsx2\GS\Renderers\HW\GSRendererHW.cpp" >nul || set "MISSING=1"
findstr /c:"m_z_top" "pcsx2-gs\pcsx2\GS\Renderers\HW\GSTextureCache.h" >nul || set "MISSING=1"
findstr /c:"fog_draws" "pcsx2-gs\pcsx2\GS\Renderers\HW\GSRendererHW.cpp" >nul || set "MISSING=1"
findstr /c:"LiveSwitches" "pcsx2-gs\pcsx2\GS\Renderers\HW\GSRendererHW.cpp" >nul || set "MISSING=1"
findstr /c:"PS2_SWITCH_FILE" "host\main.cpp" >nul || set "MISSING=1"
findstr /c:"sonar_live" "runtime\src\system.cpp" >nul || set "MISSING=1"
findstr /c:"sonar_live" "scripts\scene_hook.py" >nul || set "MISSING=1"
findstr /c:"namespace smooth" "runtime\src\gs\pcsx2\wire.cpp" >nul || set "MISSING=1"
findstr /c:"pump_backend" "runtime\src\gs\gs.cpp" >nul || set "MISSING=1"
if defined MISSING (
  echo The changes are not in this folder any more, probably because the app updated itself. Tell Claude.
  pause
  exit /b 1
)
echo Close the game first. This takes a few minutes.
pause
powershell -NoProfile -ExecutionPolicy Bypass -Command ". .\tools\portable\env.ps1 -Quiet; & .\tools\portable\mingit\usr\bin\bash.exe scripts/port.sh Sub-Rebellion games/Sub-Rebellion/disc.iso --native-only --no-explore; exit $LASTEXITCODE"
if errorlevel 1 (
  echo.
  echo The build stopped. Send Claude a screenshot of this window.
) else (
  echo.
  echo Done. Start the game as usual with Start.cmd.
  echo If a line above says the new graphics could not be built, send Claude a screenshot.
)
pause
