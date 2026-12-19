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
echo Starting local companion. Keep this window open.
echo.
call npm start
pause
