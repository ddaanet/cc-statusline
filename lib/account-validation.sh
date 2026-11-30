#!/usr/bin/env bash
# Account state checks, shared by the statusline and the claude-account switcher.
# Authority lives here; ../cc-switch sources this file. Keep the public names
# (get_mode, get_api_provider, check_oauth_in_keychain, check_api_in_claude_env,
# validate_state) and the overridable path variables below stable for it.

# Configuration paths (can be overridden by sourcing script)
CLAUDE_DIR=${CLAUDE_DIR:-$HOME/.claude}
MODE_FILE=${MODE_FILE:-$CLAUDE_DIR/account-mode}
CONFIG_FILE=${CONFIG_FILE:-$CLAUDE_DIR/account-config.json}
OAUTH_CREDS_FILE=${OAUTH_CREDS_FILE:-$CLAUDE_DIR/saved-oauth-creds}
SETTINGS_JSON=${SETTINGS_JSON:-$CLAUDE_DIR/settings.json}
CLAUDE_ENV_FILE=${CLAUDE_ENV_FILE:-$CLAUDE_DIR/claude-env}
API_KEY_FILE=${API_KEY_FILE:-$CLAUDE_DIR/api-key}
OPENROUTER_KEY_FILE=${OPENROUTER_KEY_FILE:-$CLAUDE_DIR/openrouter-key}
KEYCHAIN_SERVICE=${KEYCHAIN_SERVICE:-"Claude Code-credentials"}

# Get current account mode
get_mode() {
    if [[ -f "$MODE_FILE" ]]; then
        cat "$MODE_FILE"
    else
        echo "plan"
    fi
}

# Get API provider from config
get_api_provider() {
    if [[ -f "$CONFIG_FILE" ]]; then
        jq -r '.api_provider // "anthropic"' "$CONFIG_FILE" || true
    else
        echo "anthropic"
    fi
}

# Check if OAuth credentials exist (keychain on macOS, file on Linux)
check_oauth_in_keychain() {
    if command -v security &>/dev/null; then
        security find-generic-password -a "$USER" -s "$KEYCHAIN_SERVICE" &>/dev/null
    else
        # Linux: credentials stored in ~/.claude/.credentials.json
        [[ -s "$CLAUDE_DIR/.credentials.json" ]]
    fi
}

# Check if API key exists in claude-env file
check_api_in_claude_env() {
    if [[ ! -f "$CLAUDE_ENV_FILE" ]]; then
        return 1
    fi
    # Check for ANTHROPIC_AUTH_TOKEN (OpenRouter) or ANTHROPIC_API_KEY (Anthropic, LiteLLM) with non-empty value
    grep -q 'ANTHROPIC_AUTH_TOKEN="..*"' "$CLAUDE_ENV_FILE" 2>/dev/null || \
    grep -q 'ANTHROPIC_API_KEY="..*"' "$CLAUDE_ENV_FILE" 2>/dev/null
}

# Validate state consistency
# Returns 0 if consistent, 1 if inconsistent
validate_state() {
    local mode; mode=$(get_mode)
    local provider; provider=$(get_api_provider)
    local has_oauth_keychain=false
    local has_api_settings=false

    check_oauth_in_keychain && has_oauth_keychain=true
    check_api_in_claude_env && has_api_settings=true

    if [[ "$mode" == "plan" ]]; then
        # Plan mode: Should have OAuth (keychain or file), should NOT have API in settings
        if [[ "$has_api_settings" == true ]]; then
            return 1  # Inconsistent: API key in settings
        fi
        if [[ "$has_oauth_keychain" == false ]] && [[ ! -s "$OAUTH_CREDS_FILE" ]]; then
            return 1  # Inconsistent: No OAuth credentials
        fi
    elif [[ "$mode" == "api" ]]; then
        # API mode: Should have API in settings, should NOT have OAuth in keychain
        if [[ "$has_api_settings" == false ]]; then
            return 1  # Inconsistent: No API key in settings
        fi
        if [[ "$has_oauth_keychain" == true ]]; then
            return 1  # Inconsistent: OAuth still in keychain
        fi

        # The provider's expected base URL (empty: none may be set) and apiKeyHelper
        local want_url want_helper has_helper=false
        case "$provider" in
            openrouter) want_url='https://openrouter.ai/api' want_helper=false ;;
            anthropic)  want_url=''                          want_helper=true ;;
            litellm)    want_url='http://localhost:4000'     want_helper=false ;;
            '')         return 1 ;;  # Inconsistent: account-config.json unreadable
            *)          return 0 ;;  # Unknown provider: only the checks above apply
        esac
        if [[ -n "$want_url" ]]; then
            if ! grep -qF "ANTHROPIC_BASE_URL=\"$want_url\"" "$CLAUDE_ENV_FILE" 2>/dev/null; then
                return 1  # Inconsistent: BASE_URL missing/wrong
            fi
        elif grep -q 'ANTHROPIC_BASE_URL=' "$CLAUDE_ENV_FILE" 2>/dev/null; then
            return 1  # Inconsistent: BASE_URL set for a provider that takes none
        fi
        jq -e '.apiKeyHelper' "$SETTINGS_JSON" &>/dev/null && has_helper=true
        if [[ "$has_helper" != "$want_helper" ]]; then
            return 1  # Inconsistent: apiKeyHelper present/absent against the provider
        fi
    fi

    return 0  # Consistent
}
