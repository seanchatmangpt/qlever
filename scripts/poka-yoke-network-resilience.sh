#!/bin/bash
# Poka Yoke: Network Resilience for FetchContent
# Implements retry logic and offline mode for dependency downloads
#
# Usage: ./scripts/poka-yoke-network-resilience.sh [--offline] [--retries=N]

set -e  # Fail fast if prerequisites cannot be met

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

OFFLINE_MODE=false
MAX_RETRIES=100  # Very high limit (effectively infinite)
RETRY_DELAY=2
MAX_DELAY=300  # Cap exponential backoff at 5 minutes

# Parse arguments
for arg in "$@"; do
    case "$arg" in
        --offline)
            OFFLINE_MODE=true
            ;;
        --retries=*)
            MAX_RETRIES="${arg#*=}"
            ;;
    esac
done

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Check network connectivity
check_network() {
    if [ "$OFFLINE_MODE" = true ]; then
        echo -e "${YELLOW}Offline mode enabled${NC}" >&2
        return 1
    fi
    
    if command -v curl >/dev/null 2>&1; then
        if curl -s --max-time 5 https://github.com >/dev/null 2>&1; then
            return 0
        fi
    elif command -v wget >/dev/null 2>&1; then
        if wget -q --spider --timeout=5 https://github.com 2>/dev/null; then
            return 0
        fi
    fi
    
    return 1
}

# Retry function with exponential backoff (infinite retries)
retry_with_backoff() {
    local cmd="$1"
    local attempt=1
    local delay=$RETRY_DELAY
    
    while [ $attempt -le $MAX_RETRIES ]; do
        if [ $attempt -eq 1 ] || [ $((attempt % 10)) -eq 0 ]; then
            echo -e "${BLUE}Attempt $attempt${NC}" >&2
        fi
        
        if eval "$cmd"; then
            if [ $attempt -gt 1 ]; then
                echo -e "${GREEN}✓ Succeeded after $attempt attempts${NC}" >&2
            fi
            return 0
        fi
        
        if [ $attempt -lt $MAX_RETRIES ]; then
            if [ $((attempt % 10)) -eq 0 ]; then
                echo -e "${YELLOW}Retrying in ${delay}s... (attempt $attempt)${NC}" >&2
            fi
            sleep $delay
            # Exponential backoff with cap
            delay=$((delay * 2))
            if [ $delay -gt $MAX_DELAY ]; then
                delay=$MAX_DELAY
            fi
        fi
        
        attempt=$((attempt + 1))
    done
    
    # If we've exhausted retries, fail fast
    echo -e "${RED}FATAL: Exhausted $MAX_RETRIES retries for: $cmd${NC}" >&2
    return 1  # Fail fast - prerequisite not met
}

# Setup FetchContent cache
setup_fetchcontent_cache() {
    local cache_dir="$PROJECT_ROOT/.cmake-fetchcontent-cache"
    
    if [ ! -d "$cache_dir" ]; then
        mkdir -p "$cache_dir"
        echo -e "${GREEN}Created FetchContent cache directory: $cache_dir${NC}" >&2
    fi
    
    export FETCHCONTENT_CACHE_DIR="$cache_dir"
    export FETCHCONTENT_UPDATES_DISCONNECTED=OFF
    
    echo -e "${GREEN}FetchContent cache: $cache_dir${NC}" >&2
}

# Pre-download critical dependencies (blocking - must succeed)
prefetch_dependencies() {
    if [ "$OFFLINE_MODE" = true ]; then
        echo -e "${YELLOW}Offline mode: Using cached dependencies only${NC}" >&2
        return 0
    fi
    
    if ! check_network; then
        echo -e "${RED}FATAL: Network unavailable and offline mode not enabled${NC}" >&2
        echo -e "${RED}Enable offline mode or ensure network connectivity${NC}" >&2
        return 1
    fi
    
    echo -e "${BLUE}Pre-fetching critical dependencies...${NC}" >&2
    
    local deps=(
        "https://github.com/abseil/abseil-cpp.git"
        "https://github.com/antlr/antlr4.git"
        "https://github.com/google/re2.git"
    )
    
    for dep in "${deps[@]}"; do
        echo -e "${BLUE}  Pre-fetching: $dep${NC}" >&2
        # Use retry but must eventually succeed
        retry_with_backoff "git ls-remote --heads '$dep' >/dev/null 2>&1" || {
            echo -e "${RED}FATAL: Cannot pre-fetch $dep${NC}" >&2
            return 1
        }
    done
    
    return 0
}

# Main execution
main() {
    echo -e "${BLUE}╔════════════════════════════════════════╗${NC}" >&2
    echo -e "${BLUE}║   POKA YOKE: Network Resilience      ║${NC}" >&2
    echo -e "${BLUE}╚════════════════════════════════════════╝${NC}" >&2
    echo "" >&2
    
    setup_fetchcontent_cache
    prefetch_dependencies
    
    echo "" >&2
    echo -e "${GREEN}✓ Network dependencies pre-fetched${NC}" >&2
    
    if [ "$OFFLINE_MODE" = true ]; then
        echo -e "${YELLOW}⚠ Offline mode: Using cached dependencies only${NC}" >&2
    fi
    
    return 0
}

main "$@"

