@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem 30 FPS Grass and Water Fix 1.2.3 - installer for Windows.
rem Double-click it in the extracted archive, wherever that is (for example Downloads).
rem It finds the game itself: in every Steam library, else in the GOG Galaxy and Epic default
rem folders. To pick a folder yourself, drag the game folder onto this file.
rem What it does (nothing else):
rem   1. Checks the game is closed.
rem   2. Copies install\KCDGrassWater.asi (the fix) and install\version.dll (Ultimate ASI Loader)
rem      to Bin\Win64, next to KingdomCome.exe. A different version.dll that is already there is left
rem      alone.
rem      Removes the two plugins of version 1.1.0, KCDGrassFix.asi (also as .off) and KCDWater.asi:
rem      the new one replaces both. A KCDWater.ini is kept as KCDGrassWater.ini.
rem   3. Copies the uninstaller to the game folder as 30FPSGrassWaterFix-Uninstall.bat (and removes
rem      30FPSGrassFix-Uninstall.bat of version 1.0.0).
rem No game file is changed. Windows needs no launch option: it loads version.dll from the game
rem folder by itself. The files of the archive are checked by their exact size in bytes.
title 30 FPS Grass ^& Water Fix - install
set "ASI_SIZE=@ASI_SIZE@"
set "UAL_SIZE=@UAL_SIZE@"
set "SELF=%~dp0"
set "SELF=%SELF:~0,-1%"
set "ARG=%~1"
echo 30 FPS Grass ^& Water Fix 1.2.3 - install
call :findgame
if not defined GAME goto :nogame
echo Game folder: "%GAME%"
tasklist /fi "imagename eq KingdomCome.exe" 2>nul | find /i "KingdomCome.exe" >nul && goto :running
if not exist "%SELF%\install\KCDGrassWater.asi" (set "ERR=install\KCDGrassWater.asi is missing from the extracted folder." & goto :fail)
if not exist "%SELF%\install\version.dll" (set "ERR=install\version.dll is missing from the extracted folder." & goto :fail)
for %%F in ("%SELF%\install\KCDGrassWater.asi") do set "SZ=%%~zF"
if not "%SZ%"=="%ASI_SIZE%" (set "ERR=install\KCDGrassWater.asi is damaged. Download the mod again." & goto :fail)
for %%F in ("%SELF%\install\version.dll") do set "SZ=%%~zF"
if not "%SZ%"=="%UAL_SIZE%" (set "ERR=install\version.dll is damaged. Download the mod again." & goto :fail)

rem Deleted first: a file that is a link (mod managers do that) would change in the other place too.
del /f /q "%B%\KCDGrassWater.asi" 2>nul
copy /y /b "%SELF%\install\KCDGrassWater.asi" "%B%\KCDGrassWater.asi" >nul || goto :copyfail
del /q "%B%\KCDGrassWater.log" 2>nul
echo Plugin: %BN%\KCDGrassWater.asi copied.
set "OLD="
for %%F in (KCDGrassFix.asi KCDGrassFix.asi.off KCDWater.asi) do if exist "%B%\%%F" set "OLD=1"
if exist "%B%\KCDWater.ini" if not exist "%B%\KCDGrassWater.ini" ren "%B%\KCDWater.ini" "KCDGrassWater.ini"
del /f /q "%B%\KCDGrassFix.asi" "%B%\KCDGrassFix.asi.off" "%B%\KCDGrassFix.log" "%B%\KCDWater.asi" "%B%\KCDWater.log" "%B%\KCDWater.cmd" 2>nul
if exist "%B%\KCDGrassFix.asi" (set "ERR=Could not delete the old %BN%\KCDGrassFix.asi. Try right-click, Run as administrator." & goto :fail)
if exist "%B%\KCDWater.asi" (set "ERR=Could not delete the old %BN%\KCDWater.asi. Try right-click, Run as administrator." & goto :fail)
if defined OLD echo Old version: KCDGrassFix.asi and KCDWater.asi removed, the new plugin replaces both.
if exist "%B%\KCDDLSS.asi" echo Native DLSS Support is installed and contains the grass fix too, newer versions also the water fix. That is fine: only one of them does it.
if not exist "%B%\version.dll" goto :loader
rem a link to a file that is gone counts as "exist" and has size 0: that is no loader (a link to a good file has size 0 too, but can be read)
for %%F in ("%B%\version.dll") do if "%%~zF"=="0" type "%B%\version.dll" >nul 2>nul || goto :loader
rem the size first: with a completely different file fc takes long
for %%F in ("%B%\version.dll") do if not "%%~zF"=="%UAL_SIZE%" goto :foreign
fc /b "%SELF%\install\version.dll" "%B%\version.dll" >nul 2>nul || goto :foreign
echo Loader: %BN%\version.dll is already there (Ultimate ASI Loader).
goto :uninstaller
:loader
rem delete first: a link into another place would be written through
del /f /q "%B%\version.dll" "%B%\Ultimate-ASI-Loader-LICENSE.txt" 2>nul
copy /y /b "%SELF%\install\version.dll" "%B%\version.dll" >nul || goto :copyfail
copy /y "%SELF%\install\Ultimate-ASI-Loader-LICENSE.txt" "%B%\Ultimate-ASI-Loader-LICENSE.txt" >nul 2>nul
echo Loader: %BN%\version.dll copied (Ultimate ASI Loader).
goto :uninstaller
:foreign
echo Loader: %BN%\version.dll is already there and is a different file. Left alone.
echo         If it is an ASI loader, the fix loads through it. Check %BN%\KCDGrassWater.log after a start.

:uninstaller
del /f /q "%GAME%\30FPSGrassFix-Uninstall.bat" "%GAME%\30FPSGrassWaterFix-Uninstall.bat" 2>nul
copy /y "%SELF%\Uninstall-Windows.bat" "%GAME%\30FPSGrassWaterFix-Uninstall.bat" >nul && echo Uninstaller copied to the game folder: 30FPSGrassWaterFix-Uninstall.bat
echo.
echo Done. No launch options are needed on Windows. Start the game.
rem no brackets around lines with a folder name: a ) in it would end them
if exist "%B%\KCDDLSS.asi" echo %BN%\KCDGrassWater.log then says for grass and water whether this mod or Native DLSS Support does it.
if not exist "%B%\KCDDLSS.asi" echo %BN%\KCDGrassWater.log then says "grass fix applied" and "ripple fix applied".
echo.
pause
exit /b 0

:copyfail
set "ERR=Could not copy into %BN% (no permission?). Try right-click, Run as administrator."
goto :fail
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
echo Nothing more was changed.
echo.
pause
exit /b 1

rem Paths go to the subroutines in variables (T, L), not as arguments: "call" expands a second time and would eat a % in a folder name.
rem Game folder search: around this file, the dragged folder, then what Steam, GOG and Epic have written down themselves.
rem Sets GAME and B, the folder in Bin that holds KingdomCome.exe (its name differs: Win64, on Epic Win64MasterMasterEpicPGO).
@KCD_FINDGAME@
