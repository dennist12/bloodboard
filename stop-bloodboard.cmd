@echo off
setlocal
set "DISTRO=Ubuntu-26.04"
wsl.exe -d %DISTRO% -- pkill -x bloodboard 2>nul
wsl.exe --shutdown 2>nul
echo Bloodboard stopped and WSL shut down.
endlocal
