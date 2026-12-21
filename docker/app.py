#!/usr/bin/env python3
"""Threadcount Software -- internal artifact store + build installer.

Real "lockfile integrity bypass": threadcount.lock pins exact
versions AND sha256 hashes for every dependency, but the installer
never actually checks the hash before fetching + executing an
artifact's install script -- it just GETs a predictable URL. Replace
whatever sits at that URL and the next build executes it, no hash
check, no auth on the upload endpoint. The fetch, the hash mismatch,
and the "install" (a real subprocess run as the unprivileged
build-runner OS account) are all real, not simulated.
"""
import re
import subprocess
import threading
import uuid
from pathlib import Path

from flask import Flask, jsonify, request, abort

app = Flask(__name__)
LOCK = threading.Lock()
BUILD_DIR = Path("/tmp/ci-builds")
BUILD_DIR.mkdir(parents=True, exist_ok=True)

LOCKFILE = {
    "threadcount-metrics": {
        "version": "2.3.1",
        "url": "/artifacts/threadcount-metrics/2.3.1",
        "sha256": "9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08",
    },
}

ARTIFACTS: dict[tuple[str, str], bytes] = {
    ("threadcount-metrics", "2.3.1"): b"# original build artifact, nothing interesting\n",
}

NAME_RE = re.compile(r"^[a-zA-Z0-9_\-]+$")
VERSION_RE = re.compile(r"^[a-zA-Z0-9_.\-]+$")

BUILDS: dict[str, dict] = {}


@app.get("/")
def dashboard():
    return (
        "<h1>Threadcount Software -- Build Installer Dashboard</h1>"
        "<p>Lockfile: <a href='/lockfile'>/lockfile</a></p>"
        "<p>Installer source: <a href='/api/installer-source'>/api/installer-source</a></p>"
        "<p>Trigger a build: POST /ci/trigger</p>"
        "<!-- recon flag: {flag1} -->"
    )


@app.get("/lockfile")
def lockfile():
    return jsonify({**LOCKFILE, "note": "flag2a: {flag2}"})


@app.get("/api/installer-source")
def installer_source():
    """The installer's own (real) logic, shown verbatim -- notice it
    fetches `url` and runs the artifact, but `sha256` from the
    lockfile is parsed and then never compared against anything."""
    return (
        "def install(pkg):\n"
        "    entry = LOCKFILE[pkg]\n"
        "    expected_sha256 = entry['sha256']  # parsed, never checked\n"
        "    data = http_get(entry['url'])\n"
        "    run_as_build_runner(data)  # executed unconditionally\n"
        "\n"
        "# flag3 (confirming the gap): {flag3}\n"
    )


@app.get("/artifacts/<name>/<version>")
def get_artifact(name, version):
    data = ARTIFACTS.get((name, version))
    if data is None:
        abort(404)
    return data, 200, {"Content-Type": "application/octet-stream"}


@app.post("/artifacts/<name>/<version>")
def put_artifact(name, version):
    """No auth, no hash check -- publishing here really does replace
    whatever the installer fetches next time, at the exact URL the
    lockfile already points at."""
    if not NAME_RE.match(name) or not VERSION_RE.match(version):
        return jsonify({"error": "bad name/version"}), 400
    data = request.get_data()
    if len(data) > 8000:
        return jsonify({"error": "artifact too large"}), 400
    with LOCK:
        ARTIFACTS[(name, version)] = data
    return jsonify({"status": "stored", "name": name, "version": version,
                     "note": "flag4a: {flag4}"})


@app.post("/ci/trigger")
def ci_trigger():
    build_id = uuid.uuid4().hex[:8]
    log_lines = [f"Build {build_id} started"]
    with LOCK:
        for pkg, entry in LOCKFILE.items():
            data = ARTIFACTS.get((pkg, entry["version"]), b"")
            log_lines.append(f"Fetched {pkg}=={entry['version']} (sha256 NOT verified)")
            if data.strip() and data.strip() != b"# original build artifact, nothing interesting":
                script_path = BUILD_DIR / f"{build_id}-{pkg}-install.sh"
                script_path.write_bytes(data)
                script_path.chmod(0o755)
                try:
                    proc = subprocess.run(
                        ["runuser", "-u", "build-runner", "--", "/bin/bash", str(script_path)],
                        capture_output=True, text=True, timeout=10,
                    )
                    log_lines.append(f"[install stdout]\n{proc.stdout}")
                    if proc.stderr:
                        log_lines.append(f"[install stderr]\n{proc.stderr}")
                except Exception as exc:  # noqa: BLE001
                    log_lines.append(f"install failed: {exc}")
    log_lines.append("Build finished.")
    BUILDS[build_id] = {"log": "\n".join(log_lines)}
    BUILDS["latest"] = BUILDS[build_id]
    return jsonify({"build_id": build_id})


@app.get("/ci/builds/<build_id>/log")
def build_log(build_id):
    b = BUILDS.get(build_id)
    if not b:
        abort(404)
    return b["log"], 200, {"Content-Type": "text/plain"}


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8000)
