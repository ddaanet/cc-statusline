import 'plugin-dev/release.just'

# cc-statusline — Claude Code statusline

link := "~/.claude/statusline-command.sh"

[private]
default:
    @just --list --unsorted

# Symlink the status line into ~/.claude and print its settings.json block
install:
    #!/usr/bin/env bash
    set -euo pipefail
    mkdir -p ~/.claude
    ln -sf "{{ justfile_directory() }}/statusline-command.sh" {{ link }}
    echo "Installed {{ link }} -> {{ justfile_directory() }}/statusline-command.sh"
    # 0.1.1 also linked a subagentStatusLine renderer, since removed
    old=~/.claude/subagent-statusline.sh
    # a link into this checkout, or one left dangling by a moved or re-cloned one
    if [ -L "$old" ] && { [ ! -e "$old" ] || [ "$(readlink "$old")" = "{{ justfile_directory() }}/subagent-statusline.sh" ]; }; then
        rm -f "$old"
        echo "Removed $old (0.1.1's agent-row renderer; the plugin draws those rows)"
    fi
    if grep -q '"subagentStatusLine"' ~/.claude/settings.json 2>/dev/null; then
        echo "~/.claude/settings.json still has a subagentStatusLine block: remove it if it runs subagent-statusline.sh"
    fi
    echo
    echo "Add this to ~/.claude/settings.json (the path must be absolute, ~ is not expanded):"
    cat <<JSON
    {
      "statusLine": {
        "type": "command",
        "command": "$HOME/.claude/statusline-command.sh",
        "refreshInterval": 60
      }
    }
    JSON

# Remove the symlink (the settings.json block stays; remove it by hand)
uninstall:
    @rm -f {{ link }}
    @echo "Removed {{ link }}"

# Run the test suite
test:
    bash test-statusline-helpers.sh

# shellcheck every script
lint:
    shellcheck -x statusline-command.sh lib/*.sh test-statusline-helpers.sh

# Run the suite again under /bin/bash when it is bash 3.2 (macOS): a PATH shim
# makes the statusline-command.sh the suite spawns run under 3.2 too. Skipped
# elsewhere.
test-bash32:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! /bin/bash -c '(( BASH_VERSINFO[0] < 4 ))' 2>/dev/null; then
        echo "test-bash32: /bin/bash is not bash 3.2, skipped"
        exit 0
    fi
    shim=$(mktemp -d "${TMPDIR:-/tmp}/bash32-shim.XXXXXX")
    trap 'rm -rf "$shim"' EXIT
    ln -s /bin/bash "$shim/bash"
    PATH="$shim:$PATH" /bin/bash test-statusline-helpers.sh

# The mod's tests (hooks/*.test.ts) under Claude Code's own plugin host
test-mod:
    claude plugin test .

# lint + test (+ the bash 3.2 run on macOS)
precommit: check-refs lint test test-bash32 test-mod

# the gate `release` depends on
prerelease: precommit
