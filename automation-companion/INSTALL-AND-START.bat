@echo off
title Tacoma Nights Streamlabs Companion
cd /d "%~dp0"
echo ==============================================
echo  TACOMA NIGHTS - STREAMLABS COMPANION
echo ==============================================
where node >nul 2>nul
if errorlevel 1 (
  echo Node.js was not found. Install Node.js LTS from https://nodejs.org/
  pause
  exit /b 1
)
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
echo Starting local companion with automatic crash recovery.
echo Keep this window open during the broadcast.
echo Close this window or press Ctrl+C to stop the companion.
echo.
:restart
call npm start
echo.
echo Companion stopped unexpectedly. Restarting in 5 seconds...
timeout /t 5 /nobreak >nul
goto restart
