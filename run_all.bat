@echo off
setlocal EnableExtensions
title StockFlow Launcher

set "ROOT_DIR=%~dp0"
set "BACKEND_DIR=%ROOT_DIR%backend"
set "FRONTEND_DIR=%ROOT_DIR%frontend"
set "BACKEND_URL=http://localhost:3001/health"
set "MAX_WAIT=60"

echo Starting StockFlow backend...
if not exist "%BACKEND_DIR%" (
  echo Backend directory not found: %BACKEND_DIR%
  pause
  exit /b 1
)
pushd "%BACKEND_DIR%" || goto :fail

if not exist ".env" (
  if not exist ".env.example" (
    echo Missing .env.example in %BACKEND_DIR%
    popd
    pause
    exit /b 1
  )
  echo Creating .env from .env.example...
  copy /Y ".env.example" ".env" >nul || goto :fail_backend
)

call npm install || goto :fail_backend

if not exist "node_modules\.prisma\client" (
  echo Generating Prisma Client...
  call npx prisma generate || goto :fail_backend
)
if not exist "prisma\dev.db" (
  echo Creating SQLite database...
  call npx prisma db push || goto :fail_backend
)

echo Launching API in a separate window...
start "StockFlow Backend" /D "%BACKEND_DIR%" cmd /k "npm run dev"
popd

echo Waiting for %BACKEND_URL% ...
set /a WAITED=0
:health_loop
powershell -NoProfile -ExecutionPolicy Bypass -Command "try { $r = Invoke-WebRequest -Uri '%BACKEND_URL%' -UseBasicParsing -TimeoutSec 2; if ($r.StatusCode -eq 200) { exit 0 } } catch { }; exit 1"
if not errorlevel 1 goto :backend_ready
set /a WAITED+=1
if %WAITED% GEQ %MAX_WAIT% goto :backend_timeout
ping -n 2 127.0.0.1 >nul
goto :health_loop

:backend_timeout
echo Backend did not respond at %BACKEND_URL% within %MAX_WAIT% seconds.
echo Check the StockFlow Backend window for errors.
pause
exit /b 1

:backend_ready
echo Backend is ready.
echo Starting Flutter web app on http://127.0.0.1:8080 ...
pushd "%FRONTEND_DIR%" || goto :fail
call flutter pub get || goto :fail_frontend
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8080
set "EXIT_CODE=%ERRORLEVEL%"
popd
exit /b %EXIT_CODE%

:fail_backend
echo Backend setup failed.
popd
pause
exit /b 1

:fail_frontend
echo Frontend setup failed.
popd
pause
exit /b 1

:fail
echo StockFlow launcher failed.
pause
exit /b 1
