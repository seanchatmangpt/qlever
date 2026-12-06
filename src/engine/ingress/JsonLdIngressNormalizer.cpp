// EPIC 10.1: JSON-LD-Only Ingress Normalizer (Implementation)
// Copyright 2026, University of Freiburg
// Chair of Algorithms and Data Structures

#include "JsonLdIngressNormalizer.h"

#include <algorithm>
#include <cctype>
#include <string>
#include <string_view>

#include "DivergenceAbort.h"
#include "IngressDigest.h"
#include "SimdJsonIngressWrapper.h"
#include "global/Epoch.h"

namespace qlever::ingress {

// ========================================================================
// DIALECT DETECTION: Reject non-JSON-LD at ingress
// ========================================================================

DialectDetectionResult JsonLdIngressNormalizer::detectDialect(
    std::string_view input) noexcept {
  DialectDetectionResult result;

  if (input.empty()) {
    result.error = IngressErrorCode::PARSE_ERROR_EMPTY_INPUT;
    result.detection_info = "Empty input";
    return result;
  }

  // Skip leading whitespace
  size_t start = 0;
  while (start < input.size() &&
         std::isspace(static_cast<unsigned char>(input[start]))) {
    ++start;
  }

  if (start >= input.size()) {
    result.error = IngressErrorCode::PARSE_ERROR_EMPTY_INPUT;
    result.detection_info = "Only whitespace";
    return result;
  }

  std::string_view trimmed = input.substr(start);

  // REJECTION: Turtle format detection
  if (trimmed.starts_with("@prefix") || trimmed.starts_with("@base")) {
    result.is_turtle = true;
    result.error = IngressErrorCode::UNSUPPORTED_FORMAT;
    result.detection_info = "Turtle format detected (@prefix/@base)";
    return result;
  }

  // REJECTION: RDF/XML format detection
  if (trimmed.starts_with("<?xml") || trimmed.starts_with("<rdf:RDF") ||
      trimmed.starts_with("<RDF")) {
    result.is_rdfxml = true;
    result.error = IngressErrorCode::UNSUPPORTED_FORMAT;
    result.detection_info = "RDF/XML format detected";
    return result;
  }

  // REJECTION: N-Triples format detection
  if (trimmed.starts_with("<") &&
      trimmed.find("> <") != std::string_view::npos) {
    size_t first_close = trimmed.find('>');
    if (first_close != std::string_view::npos &&
        first_close + 2 < trimmed.size() && trimmed[first_close + 1] == ' ' &&
        trimmed[first_close + 2] == '<') {
      result.is_ntriples = true;
      result.error = IngressErrorCode::UNSUPPORTED_FORMAT;
      result.detection_info = "N-Triples format detected";
      return result;
    }
  }

  // ACCEPTANCE: JSON-LD (valid JSON must start with { or [)
  if (trimmed.starts_with("{") || trimmed.starts_with("[")) {
    result.is_json_ld = true;
    result.error = IngressErrorCode::OK;
    result.detection_info = "JSON-LD format detected";
    return result;
  }

  result.error = IngressErrorCode::UNSUPPORTED_FORMAT;
  result.detection_info =
      "Unknown format (not JSON-LD, Turtle, N-Triples, or RDF/XML)";
  return result;
}

// ========================================================================
// PRIMARY NORMALIZATION API
// ========================================================================

IngressResult JsonLdIngressNormalizer::normalizeForDialect(
    std::string_view json_ld_input, RuleLanguageDialect dialect,
    const ad_utility::EpochManager::IngressCapabilityToken& token,
    const IngressGuardConfig& guards, std::string& normalized_output) noexcept {
  IngressResult result;

  // STEP 1: Detect dialect and reject non-JSON-LD at ingress
  auto detection = detectDialect(json_ld_input);
  if (detection.error != IngressErrorCode::OK) {
    result.error = detection.error;
    return result;
  }

  if (!detection.is_json_ld) {
    result.error = IngressErrorCode::UNSUPPORTED_FORMAT;
    return result;
  }

  // STEP 2: Enforce guard: max input size
  if (json_ld_input.size() > guards.max_input_size_bytes) {
    DIVERGENCE_ABORT_GUARD_BREACH(
        "Input size exceeds guard limit - potential resource exhaustion");
  }

  // STEP 3: Parse + canonicalize via the single source of truth wrapper
  SimdJsonIngressWrapper wrapper;
  auto norm = wrapper.normalizeJsonLd(json_ld_input, normalized_output);
  if (norm.error != IngressErrorCode::OK) {
    result.error = norm.error;
    return result;
  }

  // STEP 4: Validate dialect-specific structure (coarse gates; deep checks
  // later)
  IngressErrorCode validation_error = IngressErrorCode::OK;
  switch (dialect) {
    case RuleLanguageDialect::SHACL:
      validation_error = validateShaclJsonLd(normalized_output);
      break;
    case RuleLanguageDialect::SHEX:
      validation_error = validateShExJsonLd(normalized_output);
      break;
    case RuleLanguageDialect::N3:
      validation_error = validateN3JsonLd(normalized_output);
      break;
    case RuleLanguageDialect::DATALOG:
      validation_error = validateDatalogJsonLd(normalized_output);
      break;
  }

  if (validation_error != IngressErrorCode::OK) {
    result.error = validation_error;
    return result;
  }

  // STEP 5: Compute epoch-bound digest
  uint32_t validation_mask =
      (norm.simd_validation_mask != 0) ? norm.simd_validation_mask : 0x1F;

  result.digest_sha256 =
      computeEpochBoundDigest(normalized_output, token.getEpochId(),
                              guards.guard_identity_hash, validation_mask);

  result.error = IngressErrorCode::OK;
  result.bytes_parsed = json_ld_input.size();
  result.document_count = 1;
  result.simd_validation_mask = validation_mask;

  return result;
}

// ========================================================================
// INTERNAL PARSING: JSON-LD with guards
// (Kept for API/compatibility, delegates structural validation to wrapper.)
// ========================================================================

IngressErrorCode JsonLdIngressNormalizer::parseJsonLdWithGuards(
    std::string_view json_ld_input, const IngressGuardConfig& guards,
    std::string& parsed_output) noexcept {
  if (json_ld_input.size() > guards.max_input_size_bytes) {
    DIVERGENCE_ABORT_GUARD_BREACH(
        "Input size exceeds guard limit - potential resource exhaustion");
  }

  SimdJsonIngressWrapper wrapper;
  auto v = wrapper.validateStructure(json_ld_input);
  if (v.error != IngressErrorCode::OK) {
    return v.error;
  }

  // Parsing is validated; canonicalization happens in canonicalizeJson().
  parsed_output.assign(json_ld_input.begin(), json_ld_input.end());
  return IngressErrorCode::OK;
}

// ========================================================================
// CANONICAL NORMALIZATION
// (Delegates to wrapper to avoid duplicated canonicalization logic.)
// ========================================================================

IngressErrorCode JsonLdIngressNormalizer::canonicalizeJson(
    std::string_view parsed_json, std::string& canonical_output) noexcept {
  SimdJsonIngressWrapper wrapper;
  auto n = wrapper.normalizeJsonLd(parsed_json, canonical_output);
  return n.error;
}

// ========================================================================
// EPOCH-BOUND DIGEST COMPUTATION
// ========================================================================

std::string JsonLdIngressNormalizer::computeEpochBoundDigest(
    std::string_view canonical_json, ad_utility::EpochId epoch_id,
    uint64_t guard_identity_hash, uint32_t validation_mask) noexcept {
  // canonical_json || epoch_id (8 bytes) || guard_hash (8 bytes) || mask (4
  // bytes)
  std::string serialized;
  serialized.reserve(canonical_json.size() + 20);
  serialized.append(canonical_json);

  // Append epoch_id (8 bytes, big-endian)
  for (int i = 7; i >= 0; --i) {
    serialized.push_back(static_cast<char>((epoch_id >> (i * 8)) & 0xFF));
  }

  // Append guard_identity_hash (8 bytes, big-endian)
  for (int i = 7; i >= 0; --i) {
    serialized.push_back(
        static_cast<char>((guard_identity_hash >> (i * 8)) & 0xFF));
  }

  // Append validation_mask (4 bytes, big-endian)
  for (int i = 3; i >= 0; --i) {
    serialized.push_back(
        static_cast<char>((validation_mask >> (i * 8)) & 0xFF));
  }

  auto digest =
      IngressDigest::compute(serialized, validation_mask, IngressErrorCode::OK);
  return IngressDigest::hex_encode(digest);
}

// ========================================================================
// DIALECT-SPECIFIC VALIDATION
// ========================================================================

IngressErrorCode JsonLdIngressNormalizer::validateShaclJsonLd(
    std::string_view normalized_json_ld) noexcept {
  if (normalized_json_ld.find("http://www.w3.org/ns/shacl") ==
          std::string_view::npos &&
      normalized_json_ld.find("\"sh:") == std::string_view::npos) {
    return IngressErrorCode::JSONLD_MISSING_CONTEXT;
  }

  if (normalized_json_ld.find("sh:NodeShape") == std::string_view::npos &&
      normalized_json_ld.find("sh:PropertyShape") == std::string_view::npos) {
    return IngressErrorCode::VALIDATION_SHAPE_VIOLATION;
  }

  return IngressErrorCode::OK;
}

IngressErrorCode JsonLdIngressNormalizer::validateShExJsonLd(
    std::string_view normalized_json_ld) noexcept {
  if (normalized_json_ld.find("http://www.w3.org/ns/shex") ==
          std::string_view::npos &&
      normalized_json_ld.find("\"shex:") == std::string_view::npos) {
    return IngressErrorCode::JSONLD_MISSING_CONTEXT;
  }

  if (normalized_json_ld.find("\"shapes\"") == std::string_view::npos &&
      normalized_json_ld.find("\"type\":\"Shape\"") == std::string_view::npos) {
    return IngressErrorCode::VALIDATION_FAILED;
  }

  return IngressErrorCode::OK;
}

IngressErrorCode JsonLdIngressNormalizer::validateN3JsonLd(
    std::string_view normalized_json_ld) noexcept {
  if (normalized_json_ld.find("http://www.w3.org/2000/10/swap") ==
          std::string_view::npos &&
      normalized_json_ld.find("\"log:") == std::string_view::npos &&
      normalized_json_ld.find("\"n3:") == std::string_view::npos) {
    return IngressErrorCode::JSONLD_MISSING_CONTEXT;
  }

  if (normalized_json_ld.find("\"log:implies\"") == std::string_view::npos &&
      normalized_json_ld.find("\"rules\"") == std::string_view::npos) {
    return IngressErrorCode::VALIDATION_FAILED;
  }

  return IngressErrorCode::OK;
}

IngressErrorCode JsonLdIngressNormalizer::validateDatalogJsonLd(
    std::string_view normalized_json_ld) noexcept {
  if (normalized_json_ld.find("\"rules\"") == std::string_view::npos) {
    return IngressErrorCode::VALIDATION_FAILED;
  }

  if (normalized_json_ld.find("\"head\"") == std::string_view::npos ||
      normalized_json_ld.find("\"body\"") == std::string_view::npos) {
    return IngressErrorCode::VALIDATION_FAILED;
  }

  return IngressErrorCode::OK;
}

// ========================================================================
// DETERMINISM VERIFICATION (Test suite support)
// ========================================================================

bool JsonLdIngressNormalizer::verifyDeterminism(
    std::string_view json_ld_input, RuleLanguageDialect dialect,
    const ad_utility::EpochManager::IngressCapabilityToken& token,
    const IngressGuardConfig& guards, int iterations) noexcept {
  if (iterations <= 0) return false;

  std::string first_digest;
  std::string normalized_output;

  JsonLdIngressNormalizer normalizer;
  auto result = normalizer.normalizeForDialect(json_ld_input, dialect, token,
                                               guards, normalized_output);
  if (result.error != IngressErrorCode::OK) {
    return false;
  }
  first_digest = result.digest_sha256;

  for (int i = 1; i < iterations; ++i) {
    normalized_output.clear();
    result = normalizer.normalizeForDialect(json_ld_input, dialect, token,
                                            guards, normalized_output);
    if (result.error != IngressErrorCode::OK) {
      return false;
    }
    if (result.digest_sha256 != first_digest) {
      return false;
    }
  }

  return true;
}

}  // namespace qlever::ingress
