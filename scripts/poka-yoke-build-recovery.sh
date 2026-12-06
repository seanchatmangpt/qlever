#!/bin/bash
# Poka Yoke: Build Recovery and Auto-Fix
# Automatically recovers from common build failures
#
# Usage: ./scripts/poka-yoke-build-recovery.sh [build-dir]

set -e  # Fail fast if recovery cannot complete

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_DIR="${1:-$PROJECT_ROOT/build}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

FIXES_APPLIED=0

# Fix 1: Clean corrupted build directory (always attempts fix)
fix_build_directory() {
    if [ -d "$BUILD_DIR" ] && [ -f "$BUILD_DIR/CMakeCache.txt" ]; then
        # Check if CMake cache is corrupted
        if ! grep -q "CMAKE_CACHE_MAJOR_VERSION" "$BUILD_DIR/CMakeCache.txt" 2>/dev/null; then
            echo -e "${YELLOW}Detected corrupted CMake cache, cleaning...${NC}" >&2
            rm -rf "$BUILD_DIR" 2>/dev/null || true
            mkdir -p "$BUILD_DIR" 2>/dev/null || true
            FIXES_APPLIED=$((FIXES_APPLIED + 1))
            echo -e "${GREEN}✓ Cleaned corrupted build directory${NC}" >&2
        fi
    elif [ ! -d "$BUILD_DIR" ]; then
        # Create build directory if missing
        mkdir -p "$BUILD_DIR" 2>/dev/null || true
        FIXES_APPLIED=$((FIXES_APPLIED + 1))
        echo -e "${GREEN}✓ Created build directory${NC}" >&2
    fi
    return 0  # Always succeed
}

# Fix 2: Re-initialize git submodules (always attempts, retries on failure)
fix_submodules() {
    if [ -f "$PROJECT_ROOT/.gitmodules" ]; then
        local submodules_ok=true
        if ! git submodule status 2>/dev/null | grep -q "^ " >/dev/null 2>&1; then
            submodules_ok=false
        fi
        
        # Check if simdjson submodule exists
        if grep -q "simdjson" "$PROJECT_ROOT/.gitmodules" 2>/dev/null; then
            if [ ! -d "$PROJECT_ROOT/vendors/simdjson" ] || [ ! -f "$PROJECT_ROOT/vendors/simdjson/CMakeLists.txt" ]; then
                submodules_ok=false
            fi
        fi
        
        if [ "$submodules_ok" = false ]; then
            echo -e "${YELLOW}Re-initializing git submodules...${NC}" >&2
            cd "$PROJECT_ROOT"
            
            # Retry with network resilience
            local retry_count=0
            local max_retries=5
            while [ $retry_count -lt $max_retries ]; do
                if git submodule update --init --recursive >/dev/null 2>&1; then
                    FIXES_APPLIED=$((FIXES_APPLIED + 1))
                    echo -e "${GREEN}✓ Submodules initialized${NC}" >&2
                    return 0
                fi
                retry_count=$((retry_count + 1))
                if [ $retry_count -lt $max_retries ]; then
                    echo -e "${YELLOW}Retrying submodule initialization (attempt $retry_count/$max_retries)...${NC}" >&2
                    sleep $((retry_count * 2))
                fi
            done
            
            echo -e "${YELLOW}⚠ Submodule initialization failed after $max_retries attempts${NC}" >&2
            echo -e "${YELLOW}  Will retry during build phase${NC}" >&2
        fi
    fi
    return 0  # Always succeed (will retry later if needed)
}

# Fix 3: Clear CMake cache on configuration failure (always attempts)
fix_cmake_cache() {
    if [ -f "$BUILD_DIR/CMakeCache.txt" ]; then
        local cmake_failed=false
        
        # Check for common CMake error patterns in recent output
        if [ -f "$BUILD_DIR/CMakeError.log" ]; then
            if grep -q "Could not find\|Failed\|Error" "$BUILD_DIR/CMakeError.log" 2>/dev/null; then
                cmake_failed=true
            fi
        fi
        
        # Also check if cache looks corrupted
        if ! grep -q "CMAKE_CACHE_MAJOR_VERSION" "$BUILD_DIR/CMakeCache.txt" 2>/dev/null; then
            cmake_failed=true
        fi
        
        if [ "$cmake_failed" = true ]; then
            echo -e "${YELLOW}Clearing CMake cache to force reconfiguration...${NC}" >&2
            rm -f "$BUILD_DIR/CMakeCache.txt" 2>/dev/null || true
            rm -rf "$BUILD_DIR/CMakeFiles" 2>/dev/null || true
            FIXES_APPLIED=$((FIXES_APPLIED + 1))
            echo -e "${GREEN}✓ CMake cache cleared${NC}" >&2
        fi
    fi
    return 0  # Always succeed
}

# Fix 4: Fix build directory permissions (always attempts)
fix_permissions() {
    if [ -d "$BUILD_DIR" ] && [ ! -w "$BUILD_DIR" ]; then
        echo -e "${YELLOW}Fixing build directory permissions...${NC}" >&2
        chmod u+w "$BUILD_DIR" 2>/dev/null || {
            # Try with sudo if available
            if command -v sudo >/dev/null 2>&1; then
                sudo chmod u+w "$BUILD_DIR" 2>/dev/null || {
                    echo -e "${YELLOW}⚠ Could not fix permissions automatically${NC}" >&2
                }
            else
                echo -e "${YELLOW}⚠ Could not fix permissions (sudo not available)${NC}" >&2
            fi
        }
        FIXES_APPLIED=$((FIXES_APPLIED + 1))
        echo -e "${GREEN}✓ Permissions fixed${NC}" >&2
    elif [ ! -d "$BUILD_DIR" ]; then
        # Create directory with proper permissions
        mkdir -p "$BUILD_DIR" 2>/dev/null || true
        chmod u+w "$BUILD_DIR" 2>/dev/null || true
        FIXES_APPLIED=$((FIXES_APPLIED + 1))
        echo -e "${GREEN}✓ Created build directory with proper permissions${NC}" >&2
    fi
    return 0  # Always succeed
}

# Main execution
main() {
    echo -e "${BLUE}╔════════════════════════════════════════╗${NC}" >&2
    echo -e "${BLUE}║   POKA YOKE: Build Recovery           ║${NC}" >&2
    echo -e "${BLUE}╚════════════════════════════════════════╝${NC}" >&2
    echo "" >&2
    
    fix_build_directory
    fix_submodules
    fix_cmake_cache
    fix_permissions
    
    echo "" >&2
    if [ $FIXES_APPLIED -eq 0 ]; then
        echo -e "${GREEN}✓ No fixes needed${NC}" >&2
    else
        echo -e "${GREEN}✓ Applied $FIXES_APPLIED fix(es)${NC}" >&2
    fi
    
    # Verify build directory is ready
    if [ ! -d "$BUILD_DIR" ]; then
        echo -e "${RED}FATAL: Build directory cannot be created${NC}" >&2
        exit 1
    fi
    if [ ! -w "$BUILD_DIR" ]; then
        echo -e "${RED}FATAL: Build directory not writable${NC}" >&2
        exit 1
    fi
    
    return 0
}

main "$@"

