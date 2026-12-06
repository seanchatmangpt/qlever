// EPIC 10.3 AGENT 9: THE INSTRUCTION MASK
// CPU Capability Detection (Architecture-Neutral)

#include "util/qleverest_vmath_abstraction.hpp"

#ifdef __x86_64__
#include <cpuid.h>
#endif

#if defined(__aarch64__) && defined(__linux__)
#include <asm/hwcap.h>
#include <sys/auxv.h>
#endif

namespace qlever::vmath {

CpuCapabilities detectCpuCapabilities() noexcept {
  CpuCapabilities caps;

#ifdef __x86_64__
  unsigned int eax, ebx, ecx, edx;

  if (__get_cpuid(1, &eax, &ebx, &ecx, &edx)) {
    caps.hasSSE42 = (ecx & (1u << 20)) != 0;
  }

  if (__get_cpuid_count(7, 0, &eax, &ebx, &ecx, &edx)) {
    caps.hasAVX2 = (ebx & (1u << 5)) != 0;

    bool hasAVX512F = (ebx & (1u << 16)) != 0;
    bool hasAVX512VL = (ebx & (1u << 31)) != 0;
    bool hasAVX512BW = (ebx & (1u << 30)) != 0;
    caps.hasAVX512 = hasAVX512F && hasAVX512VL && hasAVX512BW;
  }
#endif

#if defined(__aarch64__) && defined(__linux__)
  unsigned long hwcap = getauxval(AT_HWCAP);
  caps.hasNEON = (hwcap & HWCAP_ASIMD) != 0;
#elif defined(__aarch64__) && defined(__APPLE__)
  // Apple Silicon: NEON is mandatory by architecture
  caps.hasNEON = true;
#endif

  return caps;
}

Backend CpuCapabilities::bestBackend() const noexcept {
  if (hasAVX512) return Backend::AVX512;
  if (hasAVX2) return Backend::AVX2;
  if (hasSSE42) return Backend::SSE42;
  if (hasNEON) return Backend::NEON;
  return Backend::Scalar;
}

const CpuCapabilities& getCpuCapabilities() noexcept {
  static const CpuCapabilities caps = detectCpuCapabilities();
  return caps;
}

bool isBackendAvailable(Backend backend) noexcept {
  const auto& c = getCpuCapabilities();
  switch (backend) {
    case Backend::Scalar:
      return true;
    case Backend::SSE42:
      return c.hasSSE42;
    case Backend::AVX2:
      return c.hasAVX2;
    case Backend::AVX512:
      return c.hasAVX512;
    case Backend::NEON:
      return c.hasNEON;
    default:
      return false;
  }
}

Backend selectOptimalBackend(size_t n) noexcept {
  const auto& c = getCpuCapabilities();

  if (n < 64) return Backend::Scalar;
  if (n >= 512) {
    if (c.hasAVX512) return Backend::AVX512;
    if (c.hasNEON) return Backend::NEON;
  }
  if (c.hasAVX2) return Backend::AVX2;
  if (c.hasNEON) return Backend::NEON;
  if (c.hasSSE42) return Backend::SSE42;
  return Backend::Scalar;
}

}  // namespace qlever::vmath
