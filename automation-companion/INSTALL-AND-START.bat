@echo off
title Tacoma Nights Streamlabs Companion
cd /d "%~dp0"
echo ==============================================
echo  TACOMA NIGHTS - STREAMLABS COMPANION
echo ==============================================
where node >nul 2>nul
if errorlevel 1 (
  echo Node.js was not found. Install Node.js 20 LTS or newer from https://nodejs.org/
  pause
  exit /b 1
)
for /f "tokens=1 delims=." %%V in ('node -p "process.versions.node"') do set "NODE_MAJOR=%%V"
if not defined NODE_MAJOR (
  echo ERROR: Could not determine the installed Node.js version.
  pause
  exit /b 1
)
if %NODE_MAJOR% LSS 20 (
  echo ERROR: This companion requires Node.js 20 or newer.
  echo Installed version:
  node --version
  echo Install the current Node.js LTS release, then run this launcher again.
  pause
  exit /b 1
)
where npm >nul 2>nul
if errorlevel 1 (
  echo ERROR: npm was not found. Reinstall Node.js with npm included.
  pause
  exit /b 1
)
if not defined COMPANION_PORT set "COMPANION_PORT=8765"
if not exist node_modules (
  echo Installing companion dependencies...
  call npm install
  if errorlevel 1 (
    echo Dependency installation failed.
    pause
    exit /b 1
  )
)
echo.
echo.
echo Select a companion performance profile:
echo   1 - Roblox + Live (lower background polling)
echo   2 - Balanced (more frequent status checks)
set "COMPANION_PERFORMANCE_MODE=gaming"
set /p "PERF_CHOICE=Choose 1 or 2 [1]: "
if "%PERF_CHOICE%"=="2" set "COMPANION_PERFORMANCE_MODE=balanced"
echo.
echo Starting local companion in %COMPANION_PERFORMANCE_MODE% mode with crash recovery.
echo Keep this window open during the broadcast.
echo Close this window or press Ctrl+C to stop the companion.
echo.
set "RESTART_DELAY=5"
:restart
REM Do not enter a restart loop if another process already owns the companion port.
netstat -ano -p TCP | findstr /R /C:":%COMPANION_PORT% .*LISTENING" >nul
if not errorlevel 1 goto port_in_use

call npm start
if errorlevel 1 (
  echo.
  echo Companion exited with an error. Checking the port before retrying...
)
echo.
echo Companion stopped. Next restart attempt in %RESTART_DELAY% seconds.
echo Press Ctrl+C to stop recovery and close this window.
timeout /t %RESTART_DELAY% /nobreak >nul
if %RESTART_DELAY% LSS 30 (
  set /a RESTART_DELAY+=5
  if %RESTART_DELAY% GTR 30 set "RESTART_DELAY=30"
)
goto restart

:port_in_use
echo.
echo ERROR: TCP port %COMPANION_PORT% is already in use.
echo Another companion instance or another application may be using it.
echo Close that process, or change COMPANION_PORT to a free port before starting.
echo The launcher will not repeatedly restart while the port is occupied.
pause
exit /b 1
