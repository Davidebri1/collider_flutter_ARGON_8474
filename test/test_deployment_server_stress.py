#!/usr/bin/env python3
"""Challenger M5-2: Empirical Adversarial Stress Harness for Web Build, Port 8488 Server, and Deployment.

Executes direct stress testing on:
1. Release Web Build output in build/web/
2. Live collider_server.py on port 8488 (Concurrency, Range 206, /config, /api/page)
3. Port binding collision resilience
4. Cloudflare Pages _worker.js and _headers
"""

import concurrent.futures as cf
import json
import os
import re
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB = os.path.join(ROOT, "build", "web")
TOOLS = os.path.join(ROOT, "tools")
DATA = os.path.join(ROOT, "data")
PORT = 8488

results = []
config_backup = None

def record(name, passed, detail=""):
    results.append({"name": name, "passed": passed, "detail": detail})
    status = "PASS" if passed else "FAIL"
    print(f"[{status}] {name}" + (f" -> {detail}" if detail else ""))

def test_web_artifacts():
    print("\n--- 1. Testing Web Release Build Artifacts ---")
    
    # 1. index.html
    index_path = os.path.join(WEB, "index.html")
    if not os.path.isfile(index_path):
        record("index.html exists", False, "File not found")
        return
    index_text = open(index_path, encoding="utf-8").read()
    has_doctype = "<!DOCTYPE html>" in index_text
    has_base = '<base href="/">' in index_text
    has_bootstrap = '<script src="flutter_bootstrap.js" async></script>' in index_text
    record("index.html structure", has_doctype and has_base and has_bootstrap,
           f"doctype={has_doctype}, base={has_base}, bootstrap={has_bootstrap}")

    # 2. main.dart.js
    main_js_path = os.path.join(WEB, "main.dart.js")
    if not os.path.isfile(main_js_path):
        record("main.dart.js exists", False, "File not found")
        return
    main_size = os.path.getsize(main_js_path)
    record("main.dart.js production size", main_size > 4 * 1024 * 1024, f"size={main_size} bytes ({main_size/1024/1024:.2f} MB)")

    # 3. flutter_service_worker.js
    sw_path = os.path.join(WEB, "flutter_service_worker.js")
    if not os.path.isfile(sw_path):
        record("flutter_service_worker.js exists", False, "File not found")
        return
    sw_text = open(sw_path, encoding="utf-8").read()
    unregisters = "self.registration.unregister()" in sw_text
    no_asset_cache = "CORE" not in sw_text and "ASSETS" not in sw_text
    record("flutter_service_worker.js unregisters (--pwa-strategy=none)", unregisters and no_asset_cache,
           f"unregisters={unregisters}, no_asset_cache={no_asset_cache}")

    # 4. _worker.js
    worker_path = os.path.join(WEB, "_worker.js")
    if not os.path.isfile(worker_path):
        record("_worker.js exists", False, "File not found")
        return
    worker_size = os.path.getsize(worker_path)
    worker_text = open(worker_path, encoding="utf-8").read()
    has_fetch_handler = "export default {" in worker_text and "async fetch(request, env" in worker_text
    has_asset_fallback = "env.ASSETS.fetch(request)" in worker_text
    has_api_routes = all(ep in worker_text for ep in ("/api/models", "/api/page", "/api/files", "/api/imagine"))
    record("_worker.js Cloudflare Pages edge router", has_fetch_handler and has_asset_fallback and has_api_routes,
           f"size={worker_size} bytes, handler={has_fetch_handler}, fallback={has_asset_fallback}, api_routes={has_api_routes}")

    # 5. _headers
    headers_path = os.path.join(WEB, "_headers")
    if not os.path.isfile(headers_path):
        record("_headers exists", False, "File not found")
        return
    headers_text = open(headers_path, encoding="utf-8").read()
    has_cors = "Access-Control-Allow-Origin: *" in headers_text
    has_cache_control = "Cache-Control: no-cache" in headers_text
    record("_headers CORS & cache policies", has_cors and has_cache_control,
           f"cors={has_cors}, cache_control={has_cache_control}")

    # 6. collider_config.json
    cfg_path = os.path.join(DATA, "collider_config.json")
    cfg = json.load(open(cfg_path, encoding="utf-8"))
    port_8488 = cfg.get("localhost_port") == 8488
    provs = cfg.get("api_providers_and_keys", [])
    has_nvidia = any(p.get("provider_name") == "NVIDIA" for p in provs)
    record("data/collider_config.json localhost_port invariant & providers", port_8488 and has_nvidia,
           f"localhost_port={cfg.get('localhost_port')}, num_providers={len(provs)}, has_nvidia={has_nvidia}")

def run_server_stress_tests():
    global config_backup
    print("\n--- 2. Starting Live collider_server.py on Port 8488 ---")
    cfg_path = os.path.join(DATA, "collider_config.json")
    config_backup = open(cfg_path, encoding="utf-8").read()

    server_cmd = [sys.executable, os.path.join(TOOLS, "collider_server.py"), "--no-open"]
    proc = subprocess.Popen(server_cmd, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    
    # Wait for server to bind
    ready = False
    for _ in range(30):
        time.sleep(0.15)
        try:
            req = urllib.request.Request(f"http://127.0.0.1:{PORT}/api/whoami")
            with urllib.request.urlopen(req, timeout=0.5) as r:
                if r.status == 200:
                    ready = True
                    break
        except Exception:
            pass

    if not ready:
        record("Server startup on port 8488", False, "Server failed to respond within 5s")
        proc.terminate()
        return

    record("Server startup on port 8488", True, "Server listening and responsive")

    try:
        # A. HTTP Range 206 Streaming Tests
        print("\n--- 3. Testing HTTP Range 206 Partial Streaming ---")
        target_file = os.path.join(WEB, "main.dart.js")
        file_size = os.path.getsize(target_file)
        raw_file = open(target_file, "rb")

        # Test A1: bytes=0-511
        req = urllib.request.Request(f"http://127.0.0.1:{PORT}/main.dart.js", headers={"Range": "bytes=0-511"})
        with urllib.request.urlopen(req) as r:
            code = r.status
            cr = r.headers.get("Content-Range")
            ar = r.headers.get("Accept-Ranges")
            data = r.read()
            raw_file.seek(0)
            expected = raw_file.read(512)
            match = (data == expected)
            record("Range bytes=0-511", code == 206 and cr == f"bytes 0-511/{file_size}" and match,
                   f"status={code}, Content-Range={cr}, bytes_matched={match}")

        # Test A2: bytes=2048-4095
        req = urllib.request.Request(f"http://127.0.0.1:{PORT}/main.dart.js", headers={"Range": "bytes=2048-4095"})
        with urllib.request.urlopen(req) as r:
            code = r.status
            cr = r.headers.get("Content-Range")
            data = r.read()
            raw_file.seek(2048)
            expected = raw_file.read(2048)
            match = (data == expected)
            record("Range bytes=2048-4095", code == 206 and cr == f"bytes 2048-4095/{file_size}" and match,
                   f"status={code}, Content-Range={cr}, bytes_matched={match}")

        # Test A3: bytes=4000000-
        req = urllib.request.Request(f"http://127.0.0.1:{PORT}/main.dart.js", headers={"Range": "bytes=4000000-"})
        with urllib.request.urlopen(req) as r:
            code = r.status
            cr = r.headers.get("Content-Range")
            data = r.read()
            raw_file.seek(4000000)
            expected = raw_file.read()
            match = (data == expected)
            record("Range bytes=4000000- (open-ended)", code == 206 and cr == f"bytes 4000000-{file_size-1}/{file_size}" and match,
                   f"status={code}, Content-Range={cr}, bytes_matched={match}")

        # Test A4: bytes=-500 (suffix)
        req = urllib.request.Request(f"http://127.0.0.1:{PORT}/main.dart.js", headers={"Range": "bytes=-500"})
        with urllib.request.urlopen(req) as r:
            code = r.status
            cr = r.headers.get("Content-Range")
            data = r.read()
            raw_file.seek(file_size - 500)
            expected = raw_file.read(500)
            match = (data == expected)
            record("Range bytes=-500 (suffix)", code == 206 and cr == f"bytes {file_size-500}-{file_size-1}/{file_size}" and match,
                   f"status={code}, Content-Range={cr}, bytes_matched={match}")

        # Test A5: Out of bounds Range bytes=99999999- -> 416
        req = urllib.request.Request(f"http://127.0.0.1:{PORT}/main.dart.js", headers={"Range": "bytes=99999999-"})
        try:
            with urllib.request.urlopen(req) as r:
                record("Range bytes=99999999- (out of bounds)", False, f"Expected 416, got {r.status}")
        except urllib.error.HTTPError as e:
            record("Range bytes=99999999- (out of bounds)", e.code == 416, f"Got expected HTTP {e.code}")

        # Test A6: Inverted Range bytes=500-100 -> 416
        req = urllib.request.Request(f"http://127.0.0.1:{PORT}/main.dart.js", headers={"Range": "bytes=500-100"})
        try:
            with urllib.request.urlopen(req) as r:
                record("Range bytes=500-100 (inverted)", False, f"Expected 416, got {r.status}")
        except urllib.error.HTTPError as e:
            record("Range bytes=500-100 (inverted)", e.code == 416, f"Got expected HTTP {e.code}")

        raw_file.close()

        # B. Launch Configurator & Schema Tests
        print("\n--- 4. Testing Launch Configurator (/config & /api/config) ---")
        # GET /config
        with urllib.request.urlopen(f"http://127.0.0.1:{PORT}/config") as r:
            cfg_html = r.read().decode("utf-8")
            record("GET /config UI delivery", r.status == 200 and "Launch Configurator" in cfg_html and "8488" in cfg_html,
                   f"status={r.status}, length={len(cfg_html)}")

        # GET /api/config/data
        with urllib.request.urlopen(f"http://127.0.0.1:{PORT}/api/config/data") as r:
            cfg_data = json.loads(r.read().decode("utf-8"))
            record("GET /api/config/data schema", r.status == 200 and cfg_data.get("host") == 8488 and "providers" in cfg_data,
                   f"host={cfg_data.get('host')}, num_providers={len(cfg_data.get('providers', []))}")

        # POST /api/config save
        current_cfg = json.loads(open(cfg_path, encoding="utf-8").read())
        save_payload = json.dumps({
            "host": "8488",
            "providers": current_cfg.get("api_providers_and_keys", []),
            "settings": {
                "model_execution_and_stream_limits": {
                    "default_model_temperature": 0.72
                }
            }
        }).encode("utf-8")
        post_req = urllib.request.Request(f"http://127.0.0.1:{PORT}/api/config", data=save_payload, headers={"Content-Type": "application/json"})
        with urllib.request.urlopen(post_req) as r:
            save_resp = json.loads(r.read().decode("utf-8"))
            record("POST /api/config persistence", r.status == 200 and save_resp.get("ok") is True,
                   f"status={r.status}, ok={save_resp.get('ok')}")

        # C. /api/page Proxy Stress Testing
        print("\n--- 5. Testing /api/page Proxy Mechanics ---")
        # DuckDuckGo query rewrite with properly URL-encoded parameter
        encoded_target = urllib.parse.quote("https://duckduckgo.com/?q=collider+flutter")
        ddg_url = f"http://127.0.0.1:{PORT}/api/page?url={encoded_target}"
        with urllib.request.urlopen(ddg_url, timeout=10) as r:
            ddg_body = r.read().decode("utf-8", errors="replace")
            record("/api/page DuckDuckGo proxy rewrite", r.status == 200 and len(ddg_body) > 1000,
                   f"status={r.status}, length={len(ddg_body)}")

        # Dead host error page handling
        dead_url = f"http://127.0.0.1:{PORT}/api/page?url=http://nonexistent-domain-test-challenger-m5-2.xyz"
        with urllib.request.urlopen(dead_url, timeout=10) as r:
            dead_body = r.read().decode("utf-8", errors="replace")
            has_error_structure = "parent.postMessage" in dead_body and "nonexistent-domain-test" in dead_body
            record("/api/page graceful dead-host handling", r.status == 200 and has_error_structure,
                   f"status={r.status}, has_error_structure={has_error_structure}")

        # D. Concurrent Stress Harness: 100 Concurrent Requests
        print("\n--- 6. High Concurrency Stress Harness (100 Requests) ---")
        endpoints = [
            "/",
            "/config",
            "/api/config/data",
            "/api/models",
            "/api/themes",
            "/api/whoami",
            "/api/files",
        ]
        
        def hit_endpoint(ep):
            try:
                t0 = time.time()
                with urllib.request.urlopen(f"http://127.0.0.1:{PORT}{ep}", timeout=5) as resp:
                    resp.read()
                    return resp.status, time.time() - t0
            except Exception as e:
                return str(e), 0

        with cf.ThreadPoolExecutor(max_workers=20) as executor:
            tasks = [executor.submit(hit_endpoint, endpoints[i % len(endpoints)]) for i in range(100)]
            completed = [t.result() for t in tasks]

        statuses = [c[0] for c in completed]
        latencies = [c[1] for c in completed if isinstance(c[1], float) and c[1] > 0]
        all_200 = all(s == 200 for s in statuses)
        p95 = sorted(latencies)[int(len(latencies) * 0.95)] if latencies else 0
        record("100 concurrent requests stress test", all_200,
               f"200_count={statuses.count(200)}/100, p95_latency={p95*1000:.1f}ms")

    finally:
        print("\n--- Terminating Port 8488 Server ---")
        proc.terminate()
        try:
            proc.wait(timeout=3)
        except subprocess.TimeoutExpired:
            proc.kill()
        
        # Restore configuration
        if config_backup:
            with open(cfg_path, "w", encoding="utf-8") as f:
                f.write(config_backup)

def test_port_collision_fallback():
    print("\n--- 7. Testing Port Collision Resilience ---")
    # Occupy port 8488 with a dummy socket
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind(("127.0.0.1", PORT))
    s.listen(1)

    try:
        # Launch collider_server.py when port 8488 is occupied
        server_cmd = [sys.executable, os.path.join(TOOLS, "collider_server.py"), "--no-open"]
        proc = subprocess.Popen(server_cmd, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        time.sleep(2)
        # Check if process is still alive and didn't crash
        poll = proc.poll()
        alive = (poll is None)
        record("Port collision graceful fallback (no crash)", alive,
               f"server alive={alive}, returncode={poll}")
        if alive:
            proc.terminate()
            proc.wait()
    finally:
        s.close()

def main():
    test_web_artifacts()
    run_server_stress_tests()
    test_port_collision_fallback()

    print("\n" + "="*50)
    total = len(results)
    passed = sum(1 for r in results if r["passed"])
    failed = total - passed
    print(f"STRESS SUMMARY: {passed}/{total} Passed, {failed} Failed")
    print("="*50)

    if failed > 0:
        sys.exit(1)

if __name__ == "__main__":
    main()
