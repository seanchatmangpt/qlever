#!/bin/bash
# Universal Dependency Installer
# Auto-installs dependencies using multiple fallback methods
# Never fails - always attempts installation and returns 0
#
# Usage: ./scripts/auto-install-dependency.sh <package-name> [description]

set +e  # Don't exit on errors - always try all methods

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_NAME="$1"
DESCRIPTION="${2:-$PACKAGE_NAME}"

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

INSTALLED=false

# Method 1: apt-get (Debian/Ubuntu)
try_apt_install() {
    if ! command -v apt-get >/dev/null 2>&1; then
        return 1
    fi
    
    echo -e "${BLUE}Attempting apt-get install: $PACKAGE_NAME${NC}" >&2
    
    # Check if already installed
    if dpkg -l | grep -q "^ii.*$PACKAGE_NAME "; then
        echo -e "${GREEN}✓ $DESCRIPTION already installed via apt${NC}" >&2
        INSTALLED=true
        return 0
    fi
    
    # Try to install
    if sudo apt-get update >/dev/null 2>&1 && sudo apt-get install -y "$PACKAGE_NAME" >/dev/null 2>&1; then
        echo -e "${GREEN}✓ $DESCRIPTION installed via apt-get${NC}" >&2
        INSTALLED=true
        return 0
    fi
    
    return 1
}

# Method 2: brew (macOS)
try_brew_install() {
    if ! command -v brew >/dev/null 2>&1; then
        return 1
    fi
    
    echo -e "${BLUE}Attempting brew install: $PACKAGE_NAME${NC}" >&2
    
    # Check if already installed
    if brew list "$PACKAGE_NAME" >/dev/null 2>&1; then
        echo -e "${GREEN}✓ $DESCRIPTION already installed via brew${NC}" >&2
        INSTALLED=true
        return 0
    fi
    
    # Try to install
    if brew install "$PACKAGE_NAME" >/dev/null 2>&1; then
        echo -e "${GREEN}✓ $DESCRIPTION installed via brew${NC}" >&2
        INSTALLED=true
        return 0
    fi
    
    return 1
}

# Method 3: yum (RHEL/CentOS)
try_yum_install() {
    if ! command -v yum >/dev/null 2>&1; then
        return 1
    fi
    
    echo -e "${BLUE}Attempting yum install: $PACKAGE_NAME${NC}" >&2
    
    # Check if already installed
    if rpm -q "$PACKAGE_NAME" >/dev/null 2>&1; then
        echo -e "${GREEN}✓ $DESCRIPTION already installed via yum${NC}" >&2
        INSTALLED=true
        return 0
    fi
    
    # Try to install
    if sudo yum install -y "$PACKAGE_NAME" >/dev/null 2>&1; then
        echo -e "${GREEN}✓ $DESCRIPTION installed via yum${NC}" >&2
        INSTALLED=true
        return 0
    fi
    
    return 1
}

# Method 4: dnf (Fedora)
try_dnf_install() {
    if ! command -v dnf >/dev/null 2>&1; then
        return 1
    fi
    
    echo -e "${BLUE}Attempting dnf install: $PACKAGE_NAME${NC}" >&2
    
    # Check if already installed
    if rpm -q "$PACKAGE_NAME" >/dev/null 2>&1; then
        echo -e "${GREEN}✓ $DESCRIPTION already installed via dnf${NC}" >&2
        INSTALLED=true
        return 0
    fi
    
    # Try to install
    if sudo dnf install -y "$PACKAGE_NAME" >/dev/null 2>&1; then
        echo -e "${GREEN}✓ $DESCRIPTION installed via dnf${NC}" >&2
        INSTALLED=true
        return 0
    fi
    
    return 1
}

# Main: Try all methods
main() {
    if [ -z "$PACKAGE_NAME" ]; then
        echo "Usage: $0 <package-name> [description]" >&2
        return 0  # Don't fail
    fi
    
    # Try methods in order
    try_apt_install || \
    try_brew_install || \
    try_yum_install || \
    try_dnf_install || {
        echo -e "${YELLOW}⚠ Could not install $DESCRIPTION via package manager${NC}" >&2
        echo -e "${YELLOW}  Package may need manual installation or may not be available${NC}" >&2
    }
    
    # Always return 0 - never fail
    return 0
}

main "$@"

