@echo off
setlocal
rem Starts the Bloodboard server in WSL and opens it in your Windows browser.
set "DISTRO=Ubuntu-26.04"

where wsl.exe >nul 2>nul
if errorlevel 1 (
    echo WSL is not installed. Install WSL2 and the Ubuntu-26.04 distro first.
    exit /b 1
)

for /f "usebackq delims=" %%p in (`wsl.exe -d %DISTRO% -- wslpath -a "%~dp0start-in-wsl.sh"`) do set "WSH=%%p"
if not defined WSH (
    echo Could not reach the WSL distro "%DISTRO%".
    exit /b 1
)

wsl.exe -d %DISTRO% -- bash "%WSH%"
if errorlevel 1 exit /b 1

if /i "%~1"=="--no-open" exit /b 0
start "" "http://localhost:8787/"
endlocal
