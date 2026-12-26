# SilentSync Python AI Backend (100% Free & Open-Source)

This module provides a completely free, local AI backend for the **Smart Phone Silencer (SilentSync)** Flutter application.

## 🚀 Key Features
- **100% Free & Open-Source**: Zero paid APIs (No Gemini, No OpenAI, No monthly fees).
- **Local LLM**: Powered by **Ollama** running **Llama 3.2 3B** or **1B** on your machine.
- **Sub-millisecond Rule Engine**: Deterministic NLP & regex for common commands without waiting for LLM inference.
- **Multi-turn Memory**: Remembers context across conversation turns (e.g. asking for missing times, follow-up updates, confirmations).
- **Timetable Image AI**: Extracts college/school timetables using **OpenCV** + **Tesseract OCR** with LLM structuring.
- **Native Flutter Integration**: Produces structured actions that map directly to Flutter's `TimeSchedule` and `ScheduleRepository`.

---

## 🛠️ Prerequisites & Installation

### 1. Install Python 3.10+
Download and install Python 3.10, 3.11, or 3.12 from [python.org](https://www.python.org/downloads/). Make sure to check **"Add Python to PATH"** during installation.

### 2. Install Ollama & Download Local LLM
1. Download Ollama from [ollama.com](https://ollama.com/download).
2. Install Ollama and run it.
3. Open your terminal and pull the lightweight Llama 3.2 model:
   ```bash
   ollama pull llama3.2:3b
   ```
   *(If you have an older laptop with less than 8GB RAM, you can pull the ultra-lightweight 1B version: `ollama pull llama3.2:1b`)*

### 3. (Optional for Timetable Photos) Install Tesseract OCR
- **Windows**: Download the installer from [UB-Mannheim Tesseract OCR](https://github.com/UB-Mannheim/tesseract/wiki) (defaults to `C:\Program Files\Tesseract-OCR\tesseract.exe`).
- **Linux (Ubuntu/Debian)**: `sudo apt-get install tesseract-ocr`
- **macOS**: `brew install tesseract`

### 4. Install Python Dependencies
Open terminal in the `python_ai` directory:
```bash
cd python_ai
python -m venv venv

# On Windows:
venv\Scripts\activate

# On Mac/Linux:
source venv/bin/activate

pip install -r requirements.txt
```

---

## ▶️ Running the Server

Start the FastAPI server:
```bash
# From python_ai folder:
uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```

The server will be accessible at:
- **API Base**: `http://localhost:8000`
- **Interactive Swagger Docs**: `http://localhost:8000/docs`
- **Health Check**: `http://localhost:8000/health`

---

## 📱 Connecting the Flutter App

In the Flutter app, configure the Python AI backend URL in `lib/features/ai_assistant/data/ai_assistant_service.dart`:

| Environment | Backend URL to use |
| :--- | :--- |
| **Android Emulator** | `http://10.0.2.2:8000` *(maps to your PC's localhost)* |
| **Physical Android Phone (Same Wi-Fi)** | `http://192.168.x.x:8000` *(replace with your PC's local IP address)* |
| **Windows Desktop App** | `http://127.0.0.1:8000` |
| **Free Cloud Tunnel (Ngrok / Cloudflare)** | `https://your-tunnel-subdomain.ngrok-free.app` |

---

## 🧪 Testing

Run automated tests:
```bash
pytest tests/test_backend.py
```
