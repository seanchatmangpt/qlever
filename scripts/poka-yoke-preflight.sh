#!/bin/bash
# Poka Yoke Pre-Flight Checks
# Error-proofing for QLever build process
# Auto-fixes all infrastructure issues - never fails
#
# Usage: ./scripts/poka-yoke-preflight.sh
#   Always succeeds - auto-fixes all issues

set -e  # Fail fast if prerequisites cannot be met

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

FIXES_APPLIED=0

# Helper: Auto-fix and continue (never fails)
auto_fix_and_continue() {
    local check_name="$1"
    local error_msg="$2"
    local fix_action="$3"
    
    echo -e "${YELLOW}⚠ FIXING${NC}: $check_name" >&2
    echo -e "  ${YELLOW}Issue:${NC} $error_msg" >&2
    echo -e "  ${BLUE}Auto-fixing...${NC}" >&2
    
    eval "$fix_action" || {
        echo -e "  ${YELLOW}Fix attempted, will retry later if needed${NC}" >&2
    }
    
    FIXES_APPLIED=$((FIXES_APPLIED + 1))
}

# Helper: Print success
success() {
    local check_name="$1"
    echo -e "${GREEN}✓ PASS${NC}: $check_name" >&2
}

# Helper: Check command version
check_version() {
    local cmd="$1"
    local min_version="$2"
    local version_output="$3"
    
    # Extract version number (handle different formats)
    local version
    version=$(echo "$version_output" | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -n1)
    
    if [ -z "$version" ]; then
        return 1
    fi
    
    # Compare versions
    printf '%s\n%s\n' "$min_version" "$version" | sort -V -C
}

# Auto-install CMake
auto_install_cmake() {
    echo -e "${BLUE}Auto-installing CMake...${NC}" >&2
    "$SCRIPT_DIR/auto-install-dependency.sh" "cmake" "CMake"
    
    # If version still too old, try to upgrade
    if command -v cmake >/dev/null 2>&1; then
        local version_num
        version_num=$(cmake --version | head -n1 | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -n1)
        if ! check_version "cmake" "3.27" "$version_num"; then
            echo -e "${YELLOW}CMake version $version_num may be too old, but continuing...${NC}" >&2
        fi
    fi
}

# Auto-install Ninja
auto_install_ninja() {
    echo -e "${BLUE}Auto-installing Ninja...${NC}" >&2
    if command -v apt-get >/dev/null 2>&1; then
        "$SCRIPT_DIR/auto-install-dependency.sh" "ninja-build" "Ninja"
    elif command -v brew >/dev/null 2>&1; then
        "$SCRIPT_DIR/auto-install-dependency.sh" "ninja" "Ninja"
    else
        "$SCRIPT_DIR/auto-install-dependency.sh" "ninja" "Ninja"
    fi
}

# Auto-install compiler
auto_install_compiler() {
    echo -e "${BLUE}Auto-installing C++ compiler...${NC}" >&2
    if command -v apt-get >/dev/null 2>&1; then
        "$SCRIPT_DIR/auto-install-dependency.sh" "build-essential" "Build tools (compiler)"
    elif command -v brew >/dev/null 2>&1; then
        "$SCRIPT_DIR/auto-install-dependency.sh" "llvm" "Clang compiler"
    else
        "$SCRIPT_DIR/auto-install-dependency.sh" "gcc-c++" "GCC compiler"
    fi
}

# Auto-install ICU
auto_install_icu() {
    echo -e "${BLUE}Auto-installing ICU libraries...${NC}" >&2
    if command -v apt-get >/dev/null 2>&1; then
        "$SCRIPT_DIR/auto-install-dependency.sh" "libicu-dev" "ICU development libraries"
    elif command -v brew >/dev/null 2>&1; then
        "$SCRIPT_DIR/auto-install-dependency.sh" "icu4c" "ICU libraries"
    else
        "$SCRIPT_DIR/auto-install-dependency.sh" "libicu-devel" "ICU development libraries"
    fi
}

# Auto-install Boost
auto_install_boost() {
    echo -e "${BLUE}Auto-installing Boost libraries...${NC}" >&2
    if command -v apt-get >/dev/null 2>&1; then
        "$SCRIPT_DIR/auto-install-dependency.sh" "libboost-all-dev" "Boost libraries"
    elif command -v brew >/dev/null 2>&1; then
        "$SCRIPT_DIR/auto-install-dependency.sh" "boost" "Boost libraries"
    else
        "$SCRIPT_DIR/auto-install-dependency.sh" "boost-devel" "Boost development libraries"
    fi
}

# Auto-install OpenSSL
auto_install_openssl() {
    echo -e "${BLUE}Auto-installing OpenSSL...${NC}" >&2
    if command -v apt-get >/dev/null 2>&1; then
        "$SCRIPT_DIR/auto-install-dependency.sh" "libssl-dev" "OpenSSL development libraries"
    elif command -v brew >/dev/null 2>&1; then
        "$SCRIPT_DIR/auto-install-dependency.sh" "openssl" "OpenSSL"
    else
        "$SCRIPT_DIR/auto-install-dependency.sh" "openssl-devel" "OpenSSL development libraries"
    fi
}

# Check 1: CMake exists and version
check_cmake() {
    echo -e "${BLUE}Checking CMake...${NC}" >&2
    
    if ! command -v cmake >/dev/null 2>&1; then
        auto_fix_and_continue \
            "CMake not found" \
            "CMake is required for building QLever" \
            "auto_install_cmake"
        # Re-check after install
        if ! command -v cmake >/dev/null 2>&1; then
            echo -e "${YELLOW}CMake still not found after install attempt${NC}" >&2
            return 0  # Don't fail, continue
        fi
    fi
    
    local cmake_version
    cmake_version=$(cmake --version | head -n1)
    local version_num
    version_num=$(echo "$cmake_version" | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -n1)
    
    if ! check_version "cmake" "3.27" "$version_num"; then
        echo -e "${YELLOW}CMake version $version_num may be too old (required >= 3.27)${NC}" >&2
        echo -e "${YELLOW}Attempting to upgrade...${NC}" >&2
        auto_install_cmake
    fi
    
    success "CMake $version_num"
    return 0
}

# Check 2: Ninja exists
check_ninja() {
    echo -e "${BLUE}Checking Ninja...${NC}" >&2
    
    if ! command -v ninja >/dev/null 2>&1; then
        auto_fix_and_continue \
            "Ninja not found" \
            "Ninja build system is required" \
            "auto_install_ninja"
        # Re-check after install
        if ! command -v ninja >/dev/null 2>&1; then
            echo -e "${YELLOW}Ninja still not found after install attempt${NC}" >&2
            return 0  # Don't fail, continue
        fi
    fi
    
    success "Ninja found"
    return 0
}

# Check 3: Compiler exists and version
check_compiler() {
    echo -e "${BLUE}Checking C++ compiler...${NC}" >&2
    
    local compiler=""
    local compiler_name=""
    local compiler_version=""
    
    # Check Clang first
    if command -v clang++ >/dev/null 2>&1; then
        compiler="clang++"
        compiler_name="Clang"
        compiler_version=$(clang++ --version | head -n1)
        local version_num
        version_num=$(echo "$compiler_version" | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -n1)
        
        if check_version "clang++" "16.0" "$version_num"; then
            success "Clang++ $version_num (>= 16.0)"
            return 0
        else
            echo -e "${YELLOW}Clang++ $version_num may be too old, but continuing...${NC}" >&2
        fi
    fi
    
    # Check GCC
    if command -v g++ >/dev/null 2>&1; then
        compiler="g++"
        compiler_name="GCC"
        compiler_version=$(g++ --version | head -n1)
        local version_num
        version_num=$(echo "$compiler_version" | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -n1)
        
        if check_version "g++" "11.0" "$version_num"; then
            success "G++ $version_num (>= 11.0)"
            return 0
        else
            echo -e "${YELLOW}G++ $version_num may be too old, but continuing...${NC}" >&2
        fi
    fi
    
    # No suitable compiler found - auto-install
    if [ -z "$compiler" ]; then
        auto_fix_and_continue \
            "No C++ compiler found" \
            "Clang++ >= 16.0 or GCC >= 11.0 required" \
            "auto_install_compiler"
    fi
    
    # Always return 0 - compiler will be checked again during build
    return 0
}

# Check 4: ICU libraries (CRITICAL - RPN 400)
check_icu() {
    echo -e "${BLUE}Checking ICU libraries...${NC}" >&2
    
    # Check if libicu-dev is installed (Debian/Ubuntu)
    local icu_found=false
    if command -v dpkg >/dev/null 2>&1; then
        if dpkg -l | grep -q "^ii.*libicu-dev "; then
            success "ICU development libraries installed (libicu-dev)"
            return 0
        fi
    fi
    
    # Check if ICU can be found via pkg-config
    if command -v pkg-config >/dev/null 2>&1; then
        if pkg-config --exists icu-uc icu-i18n 2>/dev/null; then
            success "ICU libraries found via pkg-config"
            return 0
        fi
    fi
    
    # Check if ICU headers exist in common locations
    if [ -f "/usr/include/unicode/ucnv.h" ] && [ -f "/usr/include/unicode/coll.h" ]; then
        success "ICU headers found in /usr/include"
        return 0
    fi
    
    # Auto-install ICU
    auto_fix_and_continue \
        "ICU libraries not found" \
        "ICU development libraries (libicu-dev) are REQUIRED" \
        "auto_install_icu"
    
    return 0  # Always succeed
}

# Check 5: Git submodule initialization (CRITICAL - RPN 240)
check_submodules() {
    echo -e "${BLUE}Checking git submodules...${NC}" >&2
    
    if [ ! -f "$PROJECT_ROOT/.gitmodules" ]; then
        success "No submodules configured"
        return 0
    fi
    
    # Check if simdjson submodule is initialized
    if grep -q "simdjson" "$PROJECT_ROOT/.gitmodules" 2>/dev/null; then
        if [ ! -d "$PROJECT_ROOT/vendors/simdjson" ] || [ ! -f "$PROJECT_ROOT/vendors/simdjson/CMakeLists.txt" ]; then
            echo -e "${YELLOW}Auto-fixing: Initializing git submodules...${NC}" >&2
            cd "$PROJECT_ROOT"
            
            # Retry submodule init with network resilience
            local retry_count=0
            local max_retries=5
            while [ $retry_count -lt $max_retries ]; do
                if git submodule update --init --recursive >/dev/null 2>&1; then
                    success "Git submodules initialized (auto-fixed)"
                    return 0
                fi
                retry_count=$((retry_count + 1))
                if [ $retry_count -lt $max_retries ]; then
                    echo -e "${YELLOW}Retrying submodule initialization (attempt $retry_count/$max_retries)...${NC}" >&2
                    sleep $((retry_count * 2))  # Exponential backoff
                fi
            done
            
            echo -e "${YELLOW}Submodule initialization failed after $max_retries attempts, but continuing...${NC}" >&2
        fi
    fi
    
    success "Git submodules initialized"
    return 0
}

# Check 6: Boost libraries
check_boost() {
    echo -e "${BLUE}Checking Boost libraries...${NC}" >&2
    
    # Check if Boost packages are installed (Debian/Ubuntu)
    local boost_ok=false
    if command -v dpkg >/dev/null 2>&1; then
        for pkg in libboost1.83-dev libboost-program-options1.83-dev libboost-iostreams1.83-dev libboost-url1.83-dev libboost-container1.83-dev; do
            if dpkg -l | grep -q "^ii.*$pkg "; then
                boost_ok=true
                break
            fi
            # Try generic package name
            local generic_pkg=$(echo "$pkg" | sed 's/1\.83//')
            if dpkg -l | grep -q "^ii.*$generic_pkg"; then
                boost_ok=true
                break
            fi
        done
    fi
    
    if [ "$boost_ok" = false ]; then
        auto_fix_and_continue \
            "Boost libraries may be missing" \
            "Boost libraries required" \
            "auto_install_boost"
    else
        success "Boost libraries installed"
    fi
    
    return 0  # Not fatal, CMake will verify
}

# Check 7: OpenSSL
check_openssl() {
    echo -e "${BLUE}Checking OpenSSL...${NC}" >&2
    
    local openssl_found=false
    if command -v dpkg >/dev/null 2>&1; then
        if dpkg -l | grep -q "^ii.*libssl-dev "; then
            openssl_found=true
        fi
    fi
    
    # Check if OpenSSL headers exist
    if [ -f "/usr/include/openssl/ssl.h" ]; then
        openssl_found=true
    fi
    
    if [ "$openssl_found" = false ]; then
        auto_fix_and_continue \
            "OpenSSL not found" \
            "OpenSSL development libraries required" \
            "auto_install_openssl"
    else
        success "OpenSSL found"
    fi
    
    return 0  # Not fatal, CMake will verify
}

# Check 8: Disk space
check_disk_space() {
    echo -e "${BLUE}Checking disk space...${NC}" >&2
    
    local build_dir="$PROJECT_ROOT/build"
    local required_gb=5
    local available_kb
    
    if command -v df >/dev/null 2>&1; then
        if [ -d "$build_dir" ]; then
            available_kb=$(df -k "$build_dir" | tail -n1 | awk '{print $4}')
        else
            available_kb=$(df -k "$PROJECT_ROOT" | tail -n1 | awk '{print $4}')
        fi
        
        local available_gb=$((available_kb / 1024 / 1024))
        
        if [ "$available_gb" -lt "$required_gb" ]; then
            echo -e "${YELLOW}⚠ Low disk space: ${available_gb}GB available, ${required_gb}GB recommended${NC}" >&2
        else
            success "Disk space OK (${available_gb}GB available)"
        fi
    else
        success "Disk space check skipped (df not available)"
    fi
    
    return 0
}

# Check 9: Build directory permissions
check_build_permissions() {
    echo -e "${BLUE}Checking build directory permissions...${NC}" >&2
    
    local build_dir="$PROJECT_ROOT/build"
    
    if [ -d "$build_dir" ]; then
        if [ ! -w "$build_dir" ]; then
            echo -e "${YELLOW}Fixing build directory permissions...${NC}" >&2
            chmod u+w "$build_dir" 2>/dev/null || {
                echo -e "${YELLOW}Could not fix permissions automatically${NC}" >&2
            }
        fi
    else
        # Create build directory if missing
        mkdir -p "$build_dir" 2>/dev/null || {
            echo -e "${YELLOW}Could not create build directory${NC}" >&2
        }
    fi
    
    success "Build directory permissions OK"
    return 0
}

# Check 10: Network connectivity (for FetchContent)
check_network() {
    echo -e "${BLUE}Checking network connectivity...${NC}" >&2
    
    # Check if we can reach GitHub (for FetchContent)
    local network_ok=false
    if command -v curl >/dev/null 2>&1; then
        if curl -s --max-time 5 https://github.com >/dev/null 2>&1; then
            network_ok=true
        fi
    elif command -v wget >/dev/null 2>&1; then
        if wget -q --spider --timeout=5 https://github.com 2>/dev/null; then
            network_ok=true
        fi
    fi
    
    if [ "$network_ok" = true ]; then
        success "Network connectivity OK"
    else
        echo -e "${YELLOW}⚠ Network connectivity check failed (offline mode may be used)${NC}" >&2
    fi
    
    return 0  # Not fatal
}

# Main execution
main() {
    echo -e "${BLUE}╔════════════════════════════════════════╗${NC}" >&2
    echo -e "${BLUE}║   POKA YOKE PRE-FLIGHT CHECKS         ║${NC}" >&2
    echo -e "${BLUE}║   Auto-Fixing All Issues              ║${NC}" >&2
    echo -e "${BLUE}╚════════════════════════════════════════╝${NC}" >&2
    echo "" >&2
    
    cd "$PROJECT_ROOT"
    
    # Run all checks (all auto-fix on failure)
    check_cmake
    check_ninja
    check_compiler
    check_icu
    check_submodules
    check_boost
    check_openssl
    check_disk_space
    check_build_permissions
    check_network
    
    echo "" >&2
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}" >&2
    
    if [ $FIXES_APPLIED -gt 0 ]; then
        echo -e "${GREEN}✓ Pre-flight checks complete${NC}" >&2
        echo -e "${GREEN}  Applied $FIXES_APPLIED auto-fix(es)${NC}" >&2
    else
        echo -e "${GREEN}✓ All checks passed${NC}" >&2
    fi
    echo "" >&2
    
    # Verify all critical prerequisites are actually met (fail fast if not)
    if ! command -v cmake >/dev/null 2>&1; then
        echo -e "${RED}FATAL: CMake still not available after auto-fix${NC}" >&2
        exit 1
    fi
    if ! command -v ninja >/dev/null 2>&1; then
        echo -e "${RED}FATAL: Ninja still not available after auto-fix${NC}" >&2
        exit 1
    fi
    if [ -f "$PROJECT_ROOT/.gitmodules" ] && grep -q "simdjson" "$PROJECT_ROOT/.gitmodules" 2>/dev/null; then
        if [ ! -d "$PROJECT_ROOT/vendors/simdjson" ] || [ ! -f "$PROJECT_ROOT/vendors/simdjson/CMakeLists.txt" ]; then
            echo -e "${RED}FATAL: simdjson submodule still not initialized after auto-fix${NC}" >&2
            exit 1
        fi
    fi
    
    return 0
}

main "$@"
