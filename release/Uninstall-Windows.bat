@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem 30 FPS Grass and Water Fix 1.2.3 - uninstaller for Windows.
rem Works from the game folder (the installer leaves a copy there as 30FPSGrassWaterFix-Uninstall.bat)
rem or from the extracted archive (it then finds the game the same way the installer does; or drag
rem the game folder onto this file).
rem What it does:
rem   1. Deletes Bin\Win64\KCDGrassWater.asi and its .log/.ini/.cmd files, and what is left of the plugins
rem      of version 1.1.0 (KCDGrassFix.asi, KCDGrassFix.asi.off, KCDWater.asi).
rem   2. Deletes Bin\Win64\version.dll if it is the loader this mod installed and no other .asi
rem      plugin is left in Bin\Win64 (another plugin would still need it).
rem   3. Deletes 30FPSGrassWaterFix-Uninstall.bat (and 30FPSGrassFix-Uninstall.bat of 1.0.0) from the game folder.
title 30 FPS Grass ^& Water Fix - uninstall
set "UAL_SIZE=@UAL_SIZE@"
set "SELF=%~dp0"
set "SELF=%SELF:~0,-1%"
set "ARG=%~1"
echo 30 FPS Grass ^& Water Fix 1.2.3 - uninstall
rem the copy in the game folder works on that folder only: it must never go on to another copy of the game
if not defined ARG if /i "%~n0"=="30FPSGrassWaterFix-Uninstall" set "ARG=%SELF%"
call :findgame
if not defined GAME goto :nogame
echo Game folder: "%GAME%"
tasklist /fi "imagename eq KingdomCome.exe" 2>nul | find /i "KingdomCome.exe" >nul && goto :running

del /f /q "%B%\KCDGrassWater.asi" "%B%\KCDGrassWater.log" "%B%\KCDGrassWater.ini" "%B%\KCDGrassWater.cmd" 2>nul
del /f /q "%B%\KCDGrassFix.asi" "%B%\KCDGrassFix.asi.off" "%B%\KCDGrassFix.log" 2>nul
del /f /q "%B%\KCDWater.asi" "%B%\KCDWater.log" "%B%\KCDWater.ini" "%B%\KCDWater.cmd" 2>nul
for %%F in (KCDGrassWater.asi KCDGrassFix.asi KCDWater.asi) do if exist "%B%\%%F" (set "ERR=Could not delete %BN%\%%F. Try right-click, Run as administrator." & goto :fail)
echo Plugin: %BN%\KCDGrassWater.asi removed.
if exist "%B%\KCDDLSS.asi" echo Note: Native DLSS Support is still installed and keeps its own grass and water fix.
if not exist "%B%\version.dll" (echo Loader: no version.dll there.& goto :done)
for %%F in ("%B%\version.dll") do set "CUR=%%~zF"
rem no brackets around lines with a folder name: a ) in it would end them
if not "%CUR%"=="%UAL_SIZE%" echo Loader: %BN%\version.dll is not the file this mod installs. Left alone.& goto :done
set "OTHER="
if exist "%B%\*.asi" set "OTHER=1"
rem the loader also looks in every folder inside these three
for %%D in (scripts plugins update) do dir /s /b /a-d "%B%\%%D\*.asi" >nul 2>nul && set "OTHER=1"
if defined OTHER echo Loader: another .asi plugin is still in %BN%. version.dll left in place for it.& goto :done
del /f /q "%B%\version.dll" "%B%\Ultimate-ASI-Loader-LICENSE.txt" 2>nul
if exist "%B%\version.dll" (set "ERR=Could not delete %BN%\version.dll. Try right-click, Run as administrator." & goto :fail)
echo Loader: %BN%\version.dll removed.

:done
echo.
if exist "%B%\KCDDLSS.asi" (echo Done. This mod is removed. Native DLSS Support can still make grass and ripples smooth.) else echo Done. The game is back to its original grass and water ripple animation.
echo.
pause
del /q "%GAME%\30FPSGrassFix-Uninstall.bat" 2>nul
if /i "%SELF%"=="%GAME%" goto :delself
del /q "%GAME%\30FPSGrassWaterFix-Uninstall.bat" 2>nul
exit /b 0
:delself
(goto) 2>nul & del /q "%~f0"

:nogame
set "ERR=Kingdom Come: Deliverance not found. Drag the game folder (the one with Bin, Data and Engine) onto this file."
goto :fail
:running
set "ERR=The game is running. Close it first."
:fail
echo.
setlocal EnableDelayedExpansion
echo ERROR: !ERR!
endlocal
echo.
pause
exit /b 1

rem Paths go to the subroutines in variables (T, L), not as arguments: "call" expands a second time and would eat a % in a folder name.
rem Game folder search: around this file, the dragged folder, then what Steam, GOG and Epic have written down themselves.
rem Sets GAME and B, the folder in Bin that holds KingdomCome.exe (its name differs: Win64, on Epic Win64MasterMasterEpicPGO).
@KCD_FINDGAME@
