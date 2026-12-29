#!/usr/bin/env python3
"""Sirve la carpeta web/ (la página de prueba y mascotas.json). Solo escucha en este equipo: fuera se llega por Tailscale."""
import sys
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


class Web(SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cache-Control", "no-cache")
        self.send_header("X-Content-Type-Options", "nosniff")
        super().end_headers()

    def list_directory(self, path):
        self.send_error(404)

    def log_message(self, *a):
        pass


puerto = int(sys.argv[1]) if len(sys.argv) > 1 else 4920
ThreadingHTTPServer(("127.0.0.1", puerto), partial(Web, directory=Path(__file__).resolve().parent / "web")).serve_forever()
