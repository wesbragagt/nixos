@echo off
rem Battle.net drops --exec when it is passed before sign-in, so wait for the login line in the log first.
setlocal enabledelayedexpansion
set "logs=%LOCALAPPDATA%\Battle.net\Logs"
set "old="
for /f "delims=" %%f in ('dir /b /o-n "%logs%\battle.net-*.log"') do if not defined old set "old=%%f"
cd /d "C:\Program Files (x86)\Battle.net"
start "" Battle.net.exe
for /l %%i in (1,1,120) do (
  set "new="
  for /f "delims=" %%f in ('dir /b /o-n "%logs%\battle.net-*.log"') do if not defined new set "new=%%f"
  if not "!new!"=="!old!" (
    findstr /c:"Logged into Battle.net successfully" "%logs%\!new!" >nul && goto ready
  )
  ping -n 2 127.0.0.1 >nul
)
echo timed out
exit /b 1
:ready
Battle.net.exe "--exec=launch WoWF"
