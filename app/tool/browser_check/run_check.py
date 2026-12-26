"""Compiles each *_check.dart here to JS, serves it, runs it in headless
Chrome/Edge, and prints the report the page POSTs back.

Usage (repo root):
  python -I app/tool/browser_check/run_check.py              # every check
  python -I app/tool/browser_check/run_check.py image_processor # just one
Exit code 0 only if every check printed PASS.
"""
import http.server
import os
import shutil
import subprocess
import sys
import tempfile
import threading

HERE = os.path.dirname(os.path.abspath(__file__))
APP = os.path.abspath(os.path.join(HERE, "..", ".."))
ROOT = os.path.dirname(APP)

BROWSERS = [
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
]
browser = next((b for b in BROWSERS if os.path.exists(b)), shutil.which("chrome"))
if not browser:
    sys.exit("Chrome or Edge not found.")

dart = shutil.which("dart") or os.path.join(os.environ.get("USERPROFILE", ""), "flutter", "bin", "dart.bat")

def run_one(name):
    work = tempfile.mkdtemp(prefix="browsercheck_")
    try:
        subprocess.run(
            [dart, "compile", "js", os.path.join(HERE, name + "_check.dart"),
             "--packages=" + os.path.join(APP, ".dart_tool", "package_config.json"),
             "-o", os.path.join(work, "check.js")],
            cwd=APP, check=True, stdout=subprocess.DEVNULL, shell=dart.endswith(".bat"))

        with open(os.path.join(work, "index.html"), "w") as f:
            f.write('<!doctype html><meta charset="utf-8"><pre id="result">RUNNING</pre>'
                    '<script src="check.js"></script>')

        done = threading.Event()
        report = []

        class Handler(http.server.SimpleHTTPRequestHandler):
            def __init__(self, *a, **k):
                super().__init__(*a, directory=work, **k)

            def do_POST(self):
                n = int(self.headers.get("Content-Length", 0))
                report.append(self.rfile.read(n).decode("utf-8", "replace"))
                self.send_response(204)
                self.end_headers()
                done.set()

            def log_message(self, *a):
                pass

        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        port = server.server_address[1]
        threading.Thread(target=server.serve_forever, daemon=True).start()

        profile = os.path.join(work, "profile")
        proc = subprocess.Popen(
            [browser, "--headless=new", "--disable-gpu", "--no-first-run",
             "--user-data-dir=" + profile, f"http://127.0.0.1:{port}/index.html"],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            finished = done.wait(timeout=90)
        finally:
            proc.terminate()
            server.shutdown()

        if not finished:
            print(f"== {name}: Timed out, the page never reported results.")
            return False
        text = report[0]
        print(f"== {name}")
        print(text)
        return "DONE" in text and "FAIL" not in text
    finally:
        shutil.rmtree(work, ignore_errors=True)


names = sys.argv[1:] or sorted(
    f[: -len("_check.dart")] for f in os.listdir(HERE) if f.endswith("_check.dart"))
results = [run_one(n) for n in names]
sys.exit(0 if all(results) else 1)
