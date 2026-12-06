# Testcontainers Validation

**Purpose**: Validate that the build process works correctly in clean, isolated environments using Testcontainers.

**TRIZ Principle**: Prerequisites are ensured BEFORE operations, so build works first time - no retries needed.

---

## Overview

This validation system uses Testcontainers to spin up clean Docker containers and test:

1. **Prerequisites can be ensured** - All dependencies can be auto-installed
2. **Build works first time** - No retries needed (TRIZ ideal final result)
3. **No retry logic** - Simple wrappers used, not retry scripts

---

## Usage

### Prerequisites

```bash
# Install Python dependencies
pip install -r requirements-testcontainers.txt

# Ensure Docker is running
docker ps
```

### Run Validation

```bash
# Via Makefile
make validate-testcontainers

# Directly
python3 scripts/validate-with-testcontainers.py
```

---

## Test Environments

The validation tests in multiple clean environments:

- **Ubuntu 22.04** (`ubuntu:22.04`)
- **Ubuntu 20.04** (`ubuntu:20.04`)
- **Debian Bullseye** (`debian:bullseye`)

Each environment is tested in a fresh container with:
- No pre-installed dependencies
- Clean filesystem
- Isolated from host

---

## Validation Tests

### 1. Prerequisites Can Be Ensured

**Test**: `validate_prerequisites()`

- Installs basic tools (git, make)
- Copies project to container
- Runs `ensure-prerequisites.sh`
- Verifies all prerequisites are met

**Expected**: Script succeeds, all dependencies available

### 2. Build Works First Time

**Test**: `validate_build_first_time()`

- Ensures prerequisites are met
- Runs `make phase-c` (or equivalent)
- Verifies build succeeds without retries

**Expected**: Build completes successfully on first attempt

### 3. No Retry Logic

**Test**: `validate_no_retries()`

- Verifies retry scripts don't exist
- Verifies simple wrappers exist (`cmake-configure.sh`, `ninja-build.sh`)

**Expected**: No retry scripts, simple wrappers present

---

## Output

### Success Example

```
╔════════════════════════════════════════╗
║  Testcontainers Build Validation       ║
╚════════════════════════════════════════╝

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Testing: ubuntu22 (ubuntu:22.04)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Starting container: ubuntu22 (ubuntu:22.04)
✓ Container started
[ubuntu22] Validating prerequisites...
Copying project to container...
Testing ensure-prerequisites.sh...
✓ Prerequisites ensured
[ubuntu22] Validating build works first time...
Running build (should work first time)...
✓ Build succeeded first time
[ubuntu22] Validating no retries needed...
✓ No retry logic - simple wrappers used
Stopping container: ubuntu22
✓ Container stopped

╔════════════════════════════════════════╗
║  Validation Summary                     ║
╚════════════════════════════════════════╝

ubuntu22:
  ✓ prerequisites
  ✓ build_first_time
  ✓ no_retries

✓ All validations passed
```

---

## Integration

### CI/CD

Add to CI pipeline:

```yaml
# .github/workflows/validate.yml
- name: Validate with Testcontainers
  run: make validate-testcontainers
```

### Pre-commit

Validate before committing:

```bash
make validate-testcontainers
```

---

## Troubleshooting

### Docker Not Running

```
FATAL: docker not found
```

**Fix**: Start Docker daemon

### Testcontainers Not Installed

```
ERROR: testcontainers not installed
```

**Fix**: `pip install -r requirements-testcontainers.txt`

### Container Start Fails

Check Docker permissions and available resources.

---

## Status

✅ **Implementation Complete**

Validates TRIZ implementation: prerequisites ensure first-time success.

---

**Document Status**: Complete
**Review Date**: 2026-01-02

