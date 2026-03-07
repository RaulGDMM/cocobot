#!/usr/bin/env python3
"""
GitHub Pages Deploy - Sube archivos HTML a GitHub Pages y devuelve la URL pública.

Uso:
    python3 /workspace/scripts/gh_pages_deploy.py /workspace/mi-web.html
    python3 /workspace/scripts/gh_pages_deploy.py /workspace/mi-web.html --name "recetas-gatos"
    python3 /workspace/scripts/gh_pages_deploy.py /workspace/mi-web.html --name "recetas-gatos" --assets /workspace/img1.png /workspace/style.css
    python3 /workspace/scripts/gh_pages_deploy.py --dir /workspace/mi-sitio/ --name "mi-sitio"

Variables de entorno requeridas:
    GH_PAGES_TOKEN  - GitHub Personal Access Token (fine-grained, Contents: read/write)
    GH_PAGES_REPO   - Repositorio (default: RaulGDMM/openclaw-pages)
"""

import argparse
import base64
import json
import os
import re
import sys
import urllib.request
import urllib.error
from pathlib import Path
from datetime import datetime


REPO = os.environ.get("GH_PAGES_REPO", "RaulGDMM/cocobot-pages")
TOKEN = os.environ.get("GH_PAGES_TOKEN", "") or os.environ.get("GH_PAGES_TKN", "")
BRANCH = "main"
# Derive Pages URL dynamically from repo name
_owner, _repo_name = REPO.split("/", 1)
PAGES_BASE = f"https://{_owner.lower()}.github.io/{_repo_name}"
API_BASE = f"https://api.github.com/repos/{REPO}/contents"
API_ROOT = f"https://api.github.com/repos/{REPO}"


def slugify(text: str) -> str:
    """Convierte texto a un slug URL-friendly."""
    text = text.lower().strip()
    text = re.sub(r'[áàäâ]', 'a', text)
    text = re.sub(r'[éèëê]', 'e', text)
    text = re.sub(r'[íìïî]', 'i', text)
    text = re.sub(r'[óòöô]', 'o', text)
    text = re.sub(r'[úùüû]', 'u', text)
    text = re.sub(r'[ñ]', 'n', text)
    text = re.sub(r'[^a-z0-9]+', '-', text)
    text = text.strip('-')
    return text or 'page'


def github_api(method: str, path: str, data: dict = None) -> dict:
    """Llama a la API de GitHub (Contents API)."""
    url = f"{API_BASE}/{path}"
    headers = {
        "Authorization": f"Bearer {TOKEN}",
        "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
    }

    body = None
    if data:
        body = json.dumps(data).encode("utf-8")
        headers["Content-Type"] = "application/json"

    req = urllib.request.Request(url, data=body, headers=headers, method=method)

    try:
        with urllib.request.urlopen(req) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        error_body = e.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"GitHub API {e.code}: {error_body}") from e


def github_api_raw(method: str, url_path: str, data: dict = None) -> dict:
    """Llama a la API de GitHub con URL relativa al repo (para Git Data API)."""
    url = f"{API_ROOT}/{url_path}"
    headers = {
        "Authorization": f"Bearer {TOKEN}",
        "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
    }

    body = None
    if data:
        body = json.dumps(data).encode("utf-8")
        headers["Content-Type"] = "application/json"

    req = urllib.request.Request(url, data=body, headers=headers, method=method)

    try:
        with urllib.request.urlopen(req) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        error_body = e.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"GitHub API {e.code}: {error_body}") from e


def get_existing_sha(path: str) -> str | None:
    """Obtiene el SHA de un archivo existente (necesario para actualizarlo)."""
    try:
        result = github_api("GET", path)
        return result.get("sha")
    except RuntimeError:
        return None


def upload_file(local_path: str, repo_path: str, commit_msg: str) -> str:
    """Sube un archivo al repo y devuelve la URL pública."""
    content = Path(local_path).read_bytes()
    b64_content = base64.b64encode(content).decode("ascii")

    data = {
        "message": commit_msg,
        "content": b64_content,
        "branch": BRANCH,
    }

    # Si el archivo ya existe, necesitamos su SHA para actualizarlo
    sha = get_existing_sha(repo_path)
    if sha:
        data["sha"] = sha

    github_api("PUT", repo_path, data)
    return f"{PAGES_BASE}/{repo_path}"


def collect_files_from_dir(directory: Path, base: Path = None) -> list[tuple[Path, str]]:
    """Recursively collect all files from a directory, returning (local_path, relative_path) pairs."""
    if base is None:
        base = directory
    files = []
    for item in sorted(directory.iterdir()):
        if item.name.startswith('.'):
            continue
        if item.is_file():
            rel = str(item.relative_to(base)).replace('\\', '/')
            files.append((item, rel))
        elif item.is_dir():
            files.extend(collect_files_from_dir(item, base))
    return files


def main():
    parser = argparse.ArgumentParser(description="Deploy HTML a GitHub Pages")
    parser.add_argument("html_file", nargs="?", default=None, help="Ruta al archivo HTML principal")
    parser.add_argument("--dir", "-d", default="", help="Directorio completo a subir (sube todos los archivos recursivamente)")
    parser.add_argument("--name", "-n", default="", help="Nombre para la página (se genera slug)")
    parser.add_argument("--assets", "-a", nargs="*", default=[], help="Archivos adicionales (imágenes, CSS, etc.)")
    args = parser.parse_args()

    if not TOKEN:
        print("ERROR: Variable GH_PAGES_TOKEN no configurada", file=sys.stderr)
        sys.exit(1)

    if not args.html_file and not args.dir:
        print("ERROR: Especifica un archivo HTML o usa --dir para subir un directorio", file=sys.stderr)
        sys.exit(1)

    # === Modo directorio: sube toda la carpeta en UN solo commit ===
    if args.dir:
        dir_path = Path(args.dir)
        if not dir_path.is_dir():
            print(f"ERROR: No existe el directorio: {dir_path}", file=sys.stderr)
            sys.exit(1)

        if args.name:
            folder_name = slugify(args.name)
        else:
            folder_name = slugify(dir_path.name)

        timestamp = datetime.now().strftime("%Y%m%d-%H%M")
        folder = f"pages/{folder_name}"
        files = collect_files_from_dir(dir_path)

        if not files:
            print(f"ERROR: Directorio vacío: {dir_path}", file=sys.stderr)
            sys.exit(1)

        print(f"📤 Subiendo directorio a GitHub Pages (single commit)...")
        print(f"   Repo: {REPO}")
        print(f"   Carpeta: {folder}")
        print(f"   Archivos: {len(files)}")

        # Step 1: Get the latest commit SHA and tree SHA for the branch
        ref = github_api_raw("GET", f"git/ref/heads/{BRANCH}")
        latest_commit_sha = ref["object"]["sha"]
        commit = github_api_raw("GET", f"git/commits/{latest_commit_sha}")
        base_tree_sha = commit["tree"]["sha"]

        # Step 2: Create blobs for each file
        tree_items = []
        for local_path, rel_path in files:
            content_bytes = local_path.read_bytes()
            b64_content = base64.b64encode(content_bytes).decode("ascii")
            blob = github_api_raw("POST", "git/blobs", {
                "content": b64_content,
                "encoding": "base64"
            })
            repo_path = f"{folder}/{rel_path}"
            tree_items.append({
                "path": repo_path,
                "mode": "100644",
                "type": "blob",
                "sha": blob["sha"]
            })
            size_kb = local_path.stat().st_size / 1024
            print(f"   📦 {rel_path} ({size_kb:.1f} KB)")

        # Step 3: Create a new tree with all files at once
        new_tree = github_api_raw("POST", "git/trees", {
            "base_tree": base_tree_sha,
            "tree": tree_items
        })

        # Step 4: Create a single commit
        commit_msg = f"Deploy: {folder_name} ({timestamp}) - {len(files)} files"
        new_commit = github_api_raw("POST", "git/commits", {
            "message": commit_msg,
            "tree": new_tree["sha"],
            "parents": [latest_commit_sha]
        })

        # Step 5: Update the branch reference
        github_api_raw("PATCH", f"git/refs/heads/{BRANCH}", {
            "sha": new_commit["sha"],
            "force": True
        })

        print(f"   ✅ Commit: {new_commit['sha'][:8]} ({len(files)} archivos)")

        public_url = f"{PAGES_BASE}/{folder}/"
        print(f"\n🌐 URL pública: {public_url}")
        print(f"\n(GitHub Pages puede tardar ~30 segundos en publicar la primera vez)")
        print(f"\nDEPLOY_URL={public_url}")
        return

    # === Modo archivo único (original) ===
    html_path = Path(args.html_file)
    if not html_path.exists():
        print(f"ERROR: No existe el archivo: {html_path}", file=sys.stderr)
        sys.exit(1)

    # Generar nombre del directorio
    if args.name:
        folder_name = slugify(args.name)
    else:
        folder_name = slugify(html_path.stem)

    timestamp = datetime.now().strftime("%Y%m%d-%H%M")
    folder = f"pages/{folder_name}"

    print(f"📤 Subiendo a GitHub Pages...")
    print(f"   Repo: {REPO}")
    print(f"   Carpeta: {folder}")

    # Subir HTML principal
    repo_path = f"{folder}/index.html"
    commit_msg = f"Deploy: {folder_name} ({timestamp})"
    url = upload_file(str(html_path), repo_path, commit_msg)
    print(f"   ✅ HTML subido: {repo_path}")

    # Subir assets adicionales
    for asset in args.assets:
        asset_path = Path(asset)
        if not asset_path.exists():
            print(f"   ⚠️ Asset no encontrado, saltando: {asset}", file=sys.stderr)
            continue
        asset_repo_path = f"{folder}/{asset_path.name}"
        upload_file(str(asset_path), asset_repo_path, f"Asset: {asset_path.name}")
        print(f"   ✅ Asset subido: {asset_repo_path}")

    # URL final (sin index.html, GitHub Pages lo resuelve automáticamente)
    public_url = f"{PAGES_BASE}/{folder}/"

    print()
    print(f"🌐 URL pública: {public_url}")
    print()
    print(f"(GitHub Pages puede tardar ~30 segundos en publicar la primera vez)")

    # Imprimir solo la URL al final para que el agente pueda capturarla fácilmente
    print(f"\nDEPLOY_URL={public_url}")


if __name__ == "__main__":
    main()
