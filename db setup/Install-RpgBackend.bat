@echo off
setlocal

set "RPG_SETUP_SCRIPT=%~dp0Setup-RpgBackend.ps1"
set "RPG_API_SOURCE=%~dp0rpg_api"
set "RPG_SQL_DUMP=%~dp0rpg_database.sql"

if not exist "%RPG_SETUP_SCRIPT%" (
	echo Missing Setup-RpgBackend.ps1. Keep the installer files together.
	pause
	exit /b 1
)
if not exist "%RPG_API_SOURCE%\auth.php" (
	echo Missing rpg_api\auth.php. Keep the installer files together.
	pause
	exit /b 1
)
if not exist "%RPG_SQL_DUMP%" (
	echo Missing rpg_database.sql. Keep the installer files together.
	pause
	exit /b 1
)

echo Requesting administrator permission to install to C:\xampp...
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$childArgs = '-NoProfile -ExecutionPolicy Bypass -NoExit -File ' + [char]34 + $env:RPG_SETUP_SCRIPT + [char]34; Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $childArgs"
if errorlevel 1 (
	echo Could not start the installer. If you cancelled the permission prompt, double-click this file again and approve it.
	pause
	exit /b 1
)

exit /b 0
