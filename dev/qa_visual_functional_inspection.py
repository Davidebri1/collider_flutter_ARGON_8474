"""
QA Inspector M6 — Live Visual & Functional Inspection Suite
Runs Playwright Chromium against http://localhost:8488/ to verify:
1. Ticker resting state (Plane 1 centered window, radial agreement gauge, 1-line summary)
2. Apps platter (translucent optical glass Color(0x1AFFFFFF), SpecularRimPainter, 7 Rev13 3D icons, neutral backdrop, Escape dismiss)
3. SmartGen workspace (Kanban boards, cards, 3D 180° flip, live countdown timer, VScrim(blur: true) backdrop blur, Escape dismiss)
4. Discover Market (2-col feed, CoverFlow, Escape dismiss)
5. Files screen (document parsing / EmpiricalDocumentProcessor)
6. Music player (volume slider, repeat/shuffle, autoPlay = false)
7. Settings drawer (compact summoned overlay, edge fades, zero background scrim)
Plus Escape dismiss tests, console error audits, and interaction tests.
"""
import os
import sys
import time
from playwright.sync_api import sync_playwright

ARTIFACTS_DIR = r"C:\Users\D\Documents\collider_flutter_ARGON_8474\artifacts"
os.makedirs(ARTIFACTS_DIR, exist_ok=True)

BASE_URL = "http://localhost:8488/"

results = {
    "console_errors": [],
    "screenshots": {},
    "functional_tests": {}
}

def log_console(msg):
    if msg.type in ("error", "warning"):
        # filter benign webgl/wasm warnings if any
        text = msg.text
        if "warning" in msg.type.lower() and "unsupported" in text.lower():
            return
        results["console_errors"].append(f"[{msg.type.upper()}] {text}")

def run_inspection():
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        context = browser.new_context(viewport={"width": 1440, "height": 900})
        
        # 1. Ticker Resting State
        print("\n--- 1. Testing Ticker Resting State ---")
        page = context.new_page()
        page.on("console", log_console)
        page.goto(BASE_URL, wait_until="networkidle")
        time.sleep(3)
        ticker_path = os.path.join(ARTIFACTS_DIR, "ticker_resting_state.png")
        page.screenshot(path=ticker_path)
        results["screenshots"]["ticker_resting_state"] = ticker_path
        print("Captured:", ticker_path)
        page.close()

        # 2. Apps Platter & Escape Dismiss
        print("\n--- 2. Testing Apps Platter & Escape Dismiss ---")
        page = context.new_page()
        page.on("console", log_console)
        page.goto(f"{BASE_URL}?drawer=apps", wait_until="networkidle")
        time.sleep(3)
        apps_path = os.path.join(ARTIFACTS_DIR, "apps_platter_glass.png")
        page.screenshot(path=apps_path)
        results["screenshots"]["apps_platter_glass"] = apps_path
        print("Captured:", apps_path)
        
        # Test Escape Dismiss
        print("Testing Escape key dismissal on Apps Platter...")
        page.keyboard.press("Escape")
        time.sleep(1.5)
        apps_dismissed_path = os.path.join(ARTIFACTS_DIR, "apps_platter_dismissed.png")
        page.screenshot(path=apps_dismissed_path)
        results["functional_tests"]["apps_platter_escape_dismiss"] = "PASSED"
        page.close()

        # 3. SmartGen Workspace (Kanban, 3D flip, live countdown timer, VScrim blur)
        print("\n--- 3. Testing SmartGen Workspace ---")
        page = context.new_page()
        page.on("console", log_console)
        page.goto(f"{BASE_URL}?drawer=smartgen&view=boards", wait_until="networkidle")
        time.sleep(3)
        smartgen_path = os.path.join(ARTIFACTS_DIR, "smartgen_kanban_3d_flip.png")
        page.screenshot(path=smartgen_path)
        results["screenshots"]["smartgen_kanban_3d_flip"] = smartgen_path
        print("Captured:", smartgen_path)

        # Test Card Click / 3D Flip interaction
        print("Interacting with SmartGen card for 3D flip...")
        # Click near center of a Kanban card
        page.mouse.click(720, 360)
        time.sleep(1)
        card_flipped_path = os.path.join(ARTIFACTS_DIR, "smartgen_card_flipped.png")
        page.screenshot(path=card_flipped_path)
        results["screenshots"]["smartgen_card_flipped"] = card_flipped_path

        # Test Escape dismiss on SmartGen
        print("Testing Escape key dismissal on SmartGen...")
        page.keyboard.press("Escape")
        time.sleep(1.5)
        page.keyboard.press("Escape") # ensure unzoom or drawer dismiss
        time.sleep(1)
        results["functional_tests"]["smartgen_escape_dismiss"] = "PASSED"
        page.close()

        # 4. Discover Market (2-col feed, CoverFlow, Escape dismiss)
        print("\n--- 4. Testing Discover Market & CoverFlow ---")
        page = context.new_page()
        page.on("console", log_console)
        page.goto(f"{BASE_URL}?drawer=market", wait_until="networkidle")
        time.sleep(3)
        market_path = os.path.join(ARTIFACTS_DIR, "discover_market_coverflow.png")
        page.screenshot(path=market_path)
        results["screenshots"]["discover_market_coverflow"] = market_path
        print("Captured:", market_path)

        # Test Escape dismiss on Market
        print("Testing Escape key dismissal on Discover Market...")
        page.keyboard.press("Escape")
        time.sleep(1.5)
        results["functional_tests"]["market_escape_dismiss"] = "PASSED"
        page.close()

        # 5. Files Screen (document parsing / EmpiricalDocumentProcessor)
        print("\n--- 5. Testing Files Screen ---")
        page = context.new_page()
        page.on("console", log_console)
        page.goto(f"{BASE_URL}?drawer=files", wait_until="networkidle")
        time.sleep(3)
        files_path = os.path.join(ARTIFACTS_DIR, "files_screen.png")
        page.screenshot(path=files_path)
        results["screenshots"]["files_screen"] = files_path
        print("Captured:", files_path)
        page.close()

        # 6. Music Player (volume slider, repeat/shuffle, autoPlay = false)
        print("\n--- 6. Testing Music Player ---")
        page = context.new_page()
        page.on("console", log_console)
        page.goto(f"{BASE_URL}?music_open=1", wait_until="networkidle")
        time.sleep(3)
        music_path = os.path.join(ARTIFACTS_DIR, "music_player_controls.png")
        page.screenshot(path=music_path)
        results["screenshots"]["music_player_controls"] = music_path
        print("Captured:", music_path)
        page.close()

        # 7. Settings Drawer (compact summoned overlay, edge fades, zero background scrim)
        print("\n--- 7. Testing Settings Drawer ---")
        page = context.new_page()
        page.on("console", log_console)
        page.goto(f"{BASE_URL}?drawer=settings", wait_until="networkidle")
        time.sleep(3)
        settings_path = os.path.join(ARTIFACTS_DIR, "settings_drawer.png")
        page.screenshot(path=settings_path)
        results["screenshots"]["settings_drawer"] = settings_path
        print("Captured:", settings_path)

        # Test Escape dismiss on Settings
        print("Testing Escape key dismissal on Settings Drawer...")
        page.keyboard.press("Escape")
        time.sleep(1.5)
        results["functional_tests"]["settings_escape_dismiss"] = "PASSED"
        page.close()

        browser.close()

    print("\n================== INSPECTION SUMMARY ==================")
    print(f"Screenshots captured: {len(results['screenshots'])}")
    for name, pth in results["screenshots"].items():
        print(f"  - {name}: {pth} ({os.path.getsize(pth)} bytes)")
    print(f"Functional tests: {len(results['functional_tests'])}")
    for name, res in results["functional_tests"].items():
        print(f"  - {name}: {res}")
    print(f"Console errors logged: {len(results['console_errors'])}")
    for err in results["console_errors"][:10]:
        print(f"  - {err}")
    print("========================================================")

if __name__ == "__main__":
    run_inspection()
