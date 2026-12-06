// src/engine/ingress/SimdJsonIngressWrapper.h
// EPIC 7: SIMD-Accelerated JSON-LD Ingress Wrapper
// Copyright 2026, University of Freiburg
// Chair of Algorithms and Data Structures

#ifndef QLEVER_ENGINE_INGRESS_SIMDJSON_INGRESS_WRAPPER_H
#define QLEVER_ENGINE_INGRESS_SIMDJSON_INGRESS_WRAPPER_H

#include <cstdint>
#include <string>
#include <string_view>

#include "IngressDigest.h"
#include "IngressResult.h"

namespace qlever::ingress {

// Thin, deterministic SIMD JSON wrapper:
// - validates JSON syntax (simdjson)
// - rejects obvious non-JSON formats (turtle/rdfxml/ntriples heuristics)
// - canonicalizes JSON (sorted object keys, stable string escaping, minified)
// - computes deterministic SHA256 digest via IngressDigest
class SimdJsonIngressWrapper {
 public:
  // Full pipeline: validate + canonicalize + digest.
  static IngressResult parseJsonLd(std::string_view json_input) noexcept;

  // Only structural validation (fast). No canonicalization.
  static IngressResult validateStructure(std::string_view json_input) noexcept;

  // Canonical JSON normalization:
  // - object keys sorted lexicographically (byte order)
  // - arrays preserved order
  // - strings escaped deterministically
  // - numbers formatted deterministically (no locale, stable)
  // - whitespace removed
  static IngressResult normalizeJsonLd(std::string_view json_input,
                                      std::string& normalized_output) noexcept;

  // Compute deterministic digest (hex string) for a normalized JSON string.
  static std::string compute_digest(std::string_view normalized_json,
                                   uint32_t validation_mask,
                                   IngressErrorCode error_code) noexcept;

  // Compatibility hook: historically used for a slower parser fallback.
  // In this implementation it is *implemented* and simply calls parseJsonLd.
  static IngressResult fallback_parse(std::string_view json_input) noexcept;

 private:
  struct DialectDetection {
    bool is_json = false;
    bool is_turtle = false;
    bool is_rdfxml = false;
    bool is_ntriples = false;
    IngressErrorCode error = IngressErrorCode::OK;
  };

  static DialectDetection detectDialect(std::string_view input) noexcept;

  static void appendEscapedJsonString(std::string& out,
                                     std::string_view s) noexcept;
};

}  // namespace qlever::ingress

#endif  // QLEVER_ENGINE_INGRESS_SIMDJSON_INGRESS_WRAPPER_H
