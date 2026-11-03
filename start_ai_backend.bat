@echo off
setlocal

echo =====================================================================
echo    SilentSync - Starting 100%% Free Offline AI & Vision Backend
echo =====================================================================
echo.

:: 1. Check if Ollama is running, launch if available
where ollama >nul 2>&1
if %ERRORLEVEL% equ 0 (
    echo Starting Ollama local background daemon...
    start "" /B ollama serve >nul 2>&1
) else (
    echo [NOTICE] Ollama not found on PATH. If already running, continuing...
)

:: 2. Determine Python executable (use .venv if created, otherwise system python)
set PYTHON_BIN=python
if exist ".venv\Scripts\python.exe" (
    set PYTHON_BIN=.venv\Scripts\python.exe
)

:: 3. Show Local IP for Physical Devices
echo.
echo ---------------------------------------------------------------------
echo DEVICE CONNECTIVITY GUIDE:
echo   - Android Emulator:  Use http://10.0.2.2:8000 (default)
echo   - Windows App:       Use http://localhost:8000
echo   - Physical Phone:    Connect to your PC's Wi-Fi IP shown below:
for /f "tokens=4" %%a in ('route print 0.0.0.0 ^| find "0.0.0.0" ^| findstr /v "Default"') do (
    echo                        http://%%a:8000
    goto :ip_done
)
:ip_done
echo ---------------------------------------------------------------------
echo.

:: 4. Launch FastAPI server
echo Starting SilentSync FastAPI server on port 8000...
echo (Press Ctrl+C to stop)
echo.

%PYTHON_BIN% -m uvicorn python_ai.main:app --host 0.0.0.0 --port 8000 --reload

