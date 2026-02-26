#!/usr/bin/env python3
"""
install-gh.py — Downloads gh CLI and installs a security wrapper.
The wrapper restricts ALL gh operations to GH_REPO only.
Run during Docker sandbox setupCommand.
"""
import urllib.request, json, tarfile, io, os, stat, textwrap

def install_gh_binary():
    """Download latest gh CLI and install as gh-real."""
    print("Downloading latest gh CLI...")
    resp = urllib.request.urlopen("https://api.github.com/repos/cli/cli/releases/latest")
    version = json.loads(resp.read())["tag_name"][1:]  # strip 'v'
    url = f"https://github.com/cli/cli/releases/download/v{version}/gh_{version}_linux_amd64.tar.gz"
    data = urllib.request.urlopen(url).read()
    t = tarfile.open(fileobj=io.BytesIO(data))
    members = [m for m in t.getmembers() if m.name.endswith("bin/gh")]
    members[0].name = "gh-real"
    t.extract(members[0], "/usr/local/bin")
    os.chmod("/usr/local/bin/gh-real", 0o755)
    print(f"gh v{version} installed as /usr/local/bin/gh-real")

def install_wrapper():
    """Write the security wrapper as /usr/local/bin/gh."""
    allowed_repo = os.environ.get("GH_REPO", "RaulGDMM/cocobot-pages")
    owner, name = allowed_repo.split("/", 1)

    wrapper = textwrap.dedent(f'''\
        #!/bin/bash
        set -euo pipefail
        ALLOWED_REPO="{allowed_repo}"
        ALLOWED_OWNER="{owner}"
        ALLOWED_NAME="{name}"
        REAL_GH="/usr/local/bin/gh-real"

        block() {{
          echo "BLOCKED: gh access restricted to $ALLOWED_REPO only." >&2
          echo "Attempted: gh $*" >&2
          exit 1
        }}

        # Check --repo / -R flags
        prev=""
        for arg in "$@"; do
          case "$prev" in
            --repo|-R) [ "$arg" != "$ALLOWED_REPO" ] && block "$@" ;;
          esac
          case "$arg" in
            --repo=*|-R=*) val="${{arg#*=}}"; [ "$val" != "$ALLOWED_REPO" ] && block "$@" ;;
          esac
          prev="$arg"
        done

        # Block dangerous and discovery subcommands
        cmd="${{1:-}}"
        sub="${{2:-}}"
        case "$cmd" in
          auth) case "$sub" in login|logout|switch|setup-git) block "$@" ;; esac ;;
          repo) case "$sub" in list|create|delete|fork|rename|archive|unarchive) block "$@" ;; esac ;;
          ssh-key|gpg-key|secret|variable) block "$@" ;;
          config) [ "$sub" = "set" ] && block "$@" ;;
          search) block "$@" ;;
        esac

        # For 'api' subcommand, validate URL paths
        if [ "$cmd" = "api" ]; then
          for arg in "$@"; do
            case "$arg" in -*) continue ;; esac
            # Block user-level repo listing endpoints
            if echo "$arg" | grep -qEi "^/user/repos"; then
              block "$@"
            fi
            if echo "$arg" | grep -qEi "^/users/[^/]+/repos"; then
              block "$@"
            fi
            # Block repos belonging to other owners
            if echo "$arg" | grep -qEi "/repos/[A-Za-z0-9._-]+/[A-Za-z0-9._-]+"; then
              if ! echo "$arg" | grep -qi "/repos/$ALLOWED_OWNER/$ALLOWED_NAME"; then
                block "$@"
              fi
            fi
          done
        fi

        exec "$REAL_GH" "$@"
    ''')

    with open("/usr/local/bin/gh", "w") as f:
        f.write(wrapper)
    os.chmod("/usr/local/bin/gh", 0o755)
    print(f"gh wrapper installed — restricted to {allowed_repo}")

if __name__ == "__main__":
    install_gh_binary()
    install_wrapper()
