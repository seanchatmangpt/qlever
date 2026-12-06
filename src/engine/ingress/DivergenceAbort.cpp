// src/engine/ingress/DivergenceAbort.cpp
// EPIC 10.2: FMEA Abort Logic - Fail-Closed Error Handling
// Copyright 2026, University of Freiburg
// Chair of Algorithms and Data Structures

#include "DivergenceAbort.h"

#include <cstdio>
#include <cstring>

namespace qlever::ingress {

namespace {

const char* categoryToString(AbortCategory c) noexcept {
  switch (c) {
    case AbortCategory::HASH_MISMATCH:
      return "HASH_MISMATCH";
    case AbortCategory::CORRUPT_INDEX_DATA:
      return "CORRUPT_INDEX_DATA";
    case AbortCategory::EPOCH_VIOLATION:
      return "EPOCH_VIOLATION";
    case AbortCategory::OUT_OF_MEMORY:
      return "OUT_OF_MEMORY";
    case AbortCategory::RESOURCE_LIMIT_EXCEEDED:
      return "RESOURCE_LIMIT_EXCEEDED";
    case AbortCategory::MISSING_CRITICAL_FILE:
      return "MISSING_CRITICAL_FILE";
    case AbortCategory::IO_CORRUPTION:
      return "IO_CORRUPTION";
    case AbortCategory::GUARD_BREACH:
      return "GUARD_BREACH";
    case AbortCategory::INVARIANT_VIOLATION:
      return "INVARIANT_VIOLATION";
    case AbortCategory::INTERNAL_ERROR:
      return "INTERNAL_ERROR";
    default:
      return "UNKNOWN";
  }
}

void writeSv(FILE* f, std::string_view sv) noexcept {
  if (!f || sv.empty()) return;
  (void)std::fwrite(sv.data(), 1, sv.size(), f);
}

void writeLine(FILE* f, const char* s) noexcept {
  if (!f || !s) return;
  (void)std::fwrite(s, 1, std::strlen(s), f);
  (void)std::fwrite("\n", 1, 1, f);
}

}  // namespace

[[noreturn]] void DivergenceAbort(const AbortContext& ctx) noexcept {
  // Fail-closed: produce a deterministic, low-allocation diagnostic record
  // and terminate immediately with a stable exit code.

  FILE* f = stderr;
  writeLine(f, "==================== QLEVER DIVERGENCE ABORT ====================");

  writeLine(f, "Category:");
  writeLine(f, categoryToString(ctx.category));

  writeLine(f, "Location:");
  if (ctx.file) {
    (void)std::fprintf(f, "%s:%d\n", ctx.file, ctx.line);
  } else {
    writeLine(f, "(unknown)");
  }

  writeLine(f, "Function:");
  if (ctx.function) {
    writeLine(f, ctx.function);
  } else {
    writeLine(f, "(unknown)");
  }

  writeLine(f, "Message:");
  writeSv(f, ctx.message);
  (void)std::fwrite("\n", 1, 1, f);

  if (ctx.category == AbortCategory::HASH_MISMATCH) {
    writeLine(f, "Hash details:");
    (void)std::fprintf(f, "expected=0x%016llx actual=0x%016llx\n",
                       static_cast<unsigned long long>(ctx.expected_hash),
                       static_cast<unsigned long long>(ctx.actual_hash));
  }

  if (ctx.category == AbortCategory::OUT_OF_MEMORY ||
      ctx.category == AbortCategory::RESOURCE_LIMIT_EXCEEDED ||
      ctx.category == AbortCategory::GUARD_BREACH) {
    if (ctx.resource_requested || ctx.resource_available) {
      writeLine(f, "Resource details:");
      (void)std::fprintf(f, "requested=%zu available=%zu\n",
                         ctx.resource_requested, ctx.resource_available);
    }
  }

  writeLine(f, "==================================================================");

  // Flush stdio deterministically, then terminate.
  (void)std::fflush(stderr);
  (void)std::fflush(stdout);

  // Stable exit code for monitoring and crash triage.
  std::_Exit(42);
}

}  // namespace qlever::ingress
