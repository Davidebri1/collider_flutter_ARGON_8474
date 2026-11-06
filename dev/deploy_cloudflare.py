# Collider on Cloudflare: builds the web app, puts the configuration where the hosted server reads it (R2), and
# deploys the Worker (cloud/). One command:  python dev/deploy_cloudflare.py   (--skip-build to reuse build/web)
import json, os, subprocess, sys

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLOUD = os.path.join(W, "cloud")
SEED = os.path.join(CLOUD, ".seed")
BUCKET = "collider-app-files"
sys.path.insert(0, os.path.join(W, "tools"))


def run(cmd, cwd=CLOUD, check=True):
    print(">", " ".join(cmd) if isinstance(cmd, list) else cmd, flush=True)
    r = subprocess.run(cmd, cwd=cwd, shell=isinstance(cmd, str))
    if check and r.returncode:
        sys.exit(r.returncode)
    return r.returncode


def seed():
    """The configurator's file, as the hosted server reads it, plus the configurator's catalogs and defaults."""
    import collider_config as ccfg
    import collider_server as cs
    data = os.path.join(W, "data")
    cfg = ccfg.load(data)
    cs.CONFIG = cfg
    cs.DATA = data
    cs.apply_settings(cfg)
    cs._extend_roster()
    initial = cs.build_form_initial("")
    os.makedirs(SEED, exist_ok=True)
    for name, obj in (("collider_config.json", cfg), ("form_initial.json", {k: v for k, v in initial.items() if k in ("uses", "key_catalog", "model_catalog")}),
                      ("defaults.json", cs.settings_defaults())):
        with open(os.path.join(SEED, name), "w", encoding="utf-8") as f:
            json.dump(obj, f, ensure_ascii=False, indent=1)
    return [os.path.join(SEED, n) for n in ("collider_config.json", "form_initial.json", "defaults.json")]


def main():
    if "--skip-build" not in sys.argv:
        flutter = os.path.join(os.environ.get("FLUTTER_ROOT", r"C:\Users\D\flutter"), "bin", "flutter.bat")
        run(f'"{flutter}" build web --release --no-tree-shake-icons', cwd=W)
    wrangler = "npx --yes wrangler"
    if not os.path.isdir(os.path.join(CLOUD, "node_modules")):
        run("npm install --silent")
    run(f"{wrangler} r2 bucket create {BUCKET}", check=False)
    files = seed()
    keep_live = "--keep-config" in sys.argv
    for path in files:
        name = os.path.basename(path)
        if keep_live and name == "collider_config.json":
            continue  # the hosted configurator's edits stay
        run(f'{wrangler} r2 object put "{BUCKET}/config/{name}" --file "{path}" --content-type application/json --remote')
    run(f"{wrangler} deploy")


if __name__ == "__main__":
    main()
