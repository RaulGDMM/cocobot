#!/usr/bin/env python3
"""Local Whisper transcription server using faster-whisper.

Runs on CPU with the 'medium' model (~5GB RAM).
Listens on port 8787 for POST /transcribe with audio file.

Usage:
    py -3.12 whisper-server.py
    py -3.12 whisper-server.py --model large-v3 --port 8787
"""

import argparse
import io
import json
import os
import sys
import tempfile
import time
from http.server import HTTPServer, BaseHTTPRequestHandler

# Lazy-loaded model
_model = None
_model_name = None


def get_model(model_name: str):
    """Load the Whisper model (lazy, loads once on first request)."""
    global _model, _model_name
    if _model is None or _model_name != model_name:
        from faster_whisper import WhisperModel
        print(f"[whisper] Loading model '{model_name}' on CPU (int8)...")
        t0 = time.time()
        _model = WhisperModel(model_name, device="cpu", compute_type="int8")
        _model_name = model_name
        print(f"[whisper] Model loaded in {time.time() - t0:.1f}s")
    return _model


class WhisperHandler(BaseHTTPRequestHandler):
    """HTTP handler for /transcribe endpoint."""

    model_name = "medium"

    def do_POST(self):
        if self.path != "/transcribe":
            self.send_error(404, "Not Found")
            return

        # Read uploaded audio data
        content_length = int(self.headers.get("Content-Length", 0))
        if content_length == 0:
            self.send_error(400, "No audio data")
            return

        audio_data = self.rfile.read(content_length)

        # Get optional language and prompt from headers
        language = self.headers.get("X-Language", "es")
        prompt = self.headers.get("X-Prompt", None)

        # Write to temp file (faster-whisper needs a file path)
        with tempfile.NamedTemporaryFile(suffix=".ogg", delete=False) as tmp:
            tmp.write(audio_data)
            tmp_path = tmp.name

        try:
            model = get_model(self.model_name)
            t0 = time.time()

            kwargs = {"language": language, "beam_size": 5, "vad_filter": True}
            if prompt:
                kwargs["initial_prompt"] = prompt

            segments, info = model.transcribe(tmp_path, **kwargs)
            text = " ".join(seg.text.strip() for seg in segments)
            elapsed = time.time() - t0

            result = {
                "text": text,
                "language": info.language,
                "language_probability": round(info.language_probability, 3),
                "duration": round(info.duration, 2),
                "processing_time": round(elapsed, 2),
            }

            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            self.wfile.write(json.dumps(result, ensure_ascii=False).encode("utf-8"))

            print(f"[whisper] Transcribed {info.duration:.1f}s audio in {elapsed:.1f}s: {text[:80]}...")

        except Exception as e:
            self.send_error(500, str(e))
        finally:
            os.unlink(tmp_path)

    def do_GET(self):
        if self.path == "/health":
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            self.wfile.write(json.dumps({
                "status": "ok",
                "model": self.model_name,
                "loaded": _model is not None,
            }).encode("utf-8"))
        else:
            self.send_error(404, "Not Found")

    def log_message(self, format, *args):
        # Quieter logging
        pass


def main():
    parser = argparse.ArgumentParser(description="Faster-Whisper transcription server")
    parser.add_argument("--model", default="medium", help="Whisper model (tiny/base/small/medium/large-v3)")
    parser.add_argument("--port", type=int, default=8787, help="Server port")
    parser.add_argument("--preload", action="store_true", help="Load model immediately on startup")
    args = parser.parse_args()

    WhisperHandler.model_name = args.model

    if args.preload:
        get_model(args.model)

    server = HTTPServer(("0.0.0.0", args.port), WhisperHandler)
    print(f"[whisper] Server listening on http://0.0.0.0:{args.port}")
    print(f"[whisper] Model: {args.model} | Device: CPU (int8)")
    print(f"[whisper] {'Model preloaded' if args.preload else 'Model will load on first request'}")
    print(f"[whisper] Press Ctrl+C to stop")

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\n[whisper] Shutting down...")
        server.shutdown()


if __name__ == "__main__":
    main()
