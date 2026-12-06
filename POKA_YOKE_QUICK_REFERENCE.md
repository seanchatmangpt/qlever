# Poka Yoke Quick Reference
**Fail-Fast Auto-Fix Quick Guide for QLever Build**

---

## Quick Start

### Building

```bash
# Just build - everything auto-fixes
make build

# Full build with all phases
make universe
```

**No manual steps required** - all infrastructure issues are auto-fixed.

---

## How It Works

### Fail-Fast Auto-Fix

1. **Detect**: Issue detected immediately
2. **Fix**: Auto-fix applied immediately
3. **Retry**: Operation retried automatically
4. **Succeed**: Build continues

**No skipping** - everything is fixed before proceeding.

---

## What Gets Auto-Fixed

### Dependencies
- ✅ CMake (auto-install/upgrade)
- ✅ Ninja (auto-install)
- ✅ Compiler (auto-install build-essential/llvm)
- ✅ ICU libraries (auto-install libicu-dev)
- ✅ Boost libraries (auto-install)
- ✅ OpenSSL (auto-install libssl-dev)

### Infrastructure
- ✅ Git submodules (auto-initialize with retry)
- ✅ Build directory (auto-create/fix permissions)
- ✅ CMake cache (auto-clean on corruption)
- ✅ Network failures (infinite retries)

### What Can Still Fail
- ❌ Code compilation errors (fail fast with clear error)
- ❌ Test failures (legitimate test logic failures)
- ❌ Benchmark failures (performance regressions)

---

## Manual Commands (Optional)

### Run Auto-Fix Manually

```bash
# Fix everything
./scripts/poka-yoke-auto-fix-all.sh

# Pre-flight checks (auto-fixes)
./scripts/poka-yoke-preflight.sh

# Build recovery
./scripts/poka-yoke-build-recovery.sh

# Network resilience
./scripts/poka-yoke-network-resilience.sh
```

### Via Makefile

```bash
# Pre-flight checks (auto-fixes)
make poka-yoke-preflight

# Master auto-fix
make poka-yoke-auto-fix
```

---

## Troubleshooting

### Build Still Fails?

If build fails after all auto-fixes:

1. **Check error message** - is it a code error or infrastructure?
   - Code error: Fix the code
   - Infrastructure: Should have been auto-fixed (report bug)

2. **Run manual auto-fix**:
   ```bash
   ./scripts/poka-yoke-auto-fix-all.sh
   make clean
   make build
   ```

3. **Check logs**:
   - Look for "FIXING" messages - shows what was auto-fixed
   - Look for "FATAL" messages - indicates what couldn't be fixed

---

## Key Principles

1. **Fail-Fast**: Issues detected and fixed immediately
2. **No Skipping**: Everything is fixed, nothing is skipped
3. **Zero Manual Steps**: All infrastructure issues auto-resolved
4. **Clear Errors**: Code errors fail fast with clear messages

---

## For More Details

See: `POKA_YOKE_IMPLEMENTATION.md`
