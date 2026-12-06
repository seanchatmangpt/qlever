#!/bin/bash
# Ensure All Prerequisites - TRIZ Ideal Final Result
# Ensures everything is ready BEFORE operations begin
# No retries needed - if this succeeds, operations work first time
#
# Usage: ./scripts/ensure-prerequisites.sh

set -e  # Fail fast if prerequisites cannot be met

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${BLUE}Ensuring all prerequisites are met...${NC}" >&2

# Step 1: Install all dependencies (blocking - must succeed)
echo -e "${BLUE}[1/4] Installing all dependencies...${NC}" >&2
"$SCRIPT_DIR/poka-yoke-preflight.sh" || {
    echo -e "${RED}FATAL: Prerequisites cannot be met${NC}" >&2
    exit 1
}

# Step 2: Initialize all submodules (blocking - must succeed)
echo -e "${BLUE}[2/4] Initializing all submodules...${NC}" >&2
cd "$PROJECT_ROOT"
if [ -f ".gitmodules" ]; then
    # Ensure all submodules are initialized
    if ! git submodule status 2>/dev/null | grep -q "^ " >/dev/null 2>&1 || \
       [ ! -d "vendors/simdjson" ] || [ ! -f "vendors/simdjson/CMakeLists.txt" ]; then
        echo -e "${YELLOW}Initializing git submodules...${NC}" >&2
        git submodule update --init --recursive || {
            echo -e "${RED}FATAL: Cannot initialize submodules${NC}" >&2
            exit 1
        }
    fi
fi

# Step 3: Pre-fetch all network dependencies (blocking - must succeed)
echo -e "${BLUE}[3/4] Pre-fetching network dependencies...${NC}" >&2
"$SCRIPT_DIR/poka-yoke-network-resilience.sh" || {
    echo -e "${RED}FATAL: Cannot pre-fetch dependencies${NC}" >&2
    exit 1
}

# Step 4: Prepare build directory (blocking - must succeed)
echo -e "${BLUE}[4/4] Preparing build directory...${NC}" >&2
"$SCRIPT_DIR/poka-yoke-build-recovery.sh" "$PROJECT_ROOT/build" || {
    echo -e "${RED}FATAL: Cannot prepare build directory${NC}" >&2
    exit 1
}

echo -e "${GREEN}✓ All prerequisites ensured - operations will work first time${NC}" >&2
return 0

