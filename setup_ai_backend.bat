@echo off
setlocal enabledelayedexpansion

echo =====================================================================
echo    SilentSync - Offline Python AI & Vision Setup (100%% Free)
echo =====================================================================
echo.

echo [1/4] Checking Python installation...
where python >nul 2>&1
if %ERRORLEVEL% neq 0 (
    echo [ERROR] Python is NOT installed on this PC or not added to PATH.
    echo.
    echo Please install Python (version 3.10, 3.11, or 3.12):
    echo 1. Download installer from: https://www.python.org/downloads/
    echo 2. IMPORTANT: Check the box "Add python.exe to PATH" during installation!
    echo.
    pause
    exit /b 1
)
python --version
echo [OK] Python detected.
echo.

echo [2/4] Checking Ollama installation (Local LLM & Vision engine)...
where ollama >nul 2>&1
if %ERRORLEVEL% neq 0 (
    echo [NOTICE] Ollama is not installed yet.
    echo Download free Ollama for Windows from: https://ollama.com/download/windows
    echo.
) else (
    echo [OK] Ollama detected.
    echo Pulling free local models (Llama 3.2 text and LLaVA vision)...
    ollama pull llama3.2:3b
    ollama pull llava:7b
)
echo.

echo [3/4] Checking Tesseract OCR (Optical Character Recognition)...
if exist "C:\Program Files\Tesseract-OCR\tesseract.exe" (
    echo [OK] Tesseract OCR detected at C:\Program Files\Tesseract-OCR\tesseract.exe
) else (
    where tesseract >nul 2>&1
    if %ERRORLEVEL% equ 0 (
        echo [OK] Tesseract OCR detected on PATH.
    ) else (
        echo [NOTICE] Tesseract OCR not detected.
        echo To extract text from timetable photos, download the Windows installer:
        echo https://github.com/UB-Mannheim/tesseract/wiki
    )
)
echo.

echo [4/4] Setting up Python virtual environment and dependencies...
if not exist ".venv" (
    echo Creating virtual environment in .venv...
    python -m venv .venv
)

echo Installing required Python packages...
.venv\Scripts\python.exe -m pip install --upgrade pip
.venv\Scripts\python.exe -m pip install -r python_ai\requirements.txt

echo.
echo =====================================================================
echo [SUCCESS] Setup complete!
echo You can now run "start_ai_backend.bat" to start the AI server.
echo =====================================================================
echo.
pause

