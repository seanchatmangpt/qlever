// src/engine/ingress/IngressDigest.cpp
// EPIC 7: Deterministic Digest Computation
// SHA256-based digest for reproducible JSON-LD processing

#include "IngressDigest.h"

#include <cstring>

namespace qlever::ingress {

namespace {

// SHA-256 constants
constexpr uint32_t K[64] = {
    0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu,
    0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u, 0xd807aa98u, 0x12835b01u,
    0x243185beu, 0x550c7dc3u, 0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u,
    0xc19bf174u, 0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu,
    0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau, 0x983e5152u,
    0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u,
    0x06ca6351u, 0x14292967u, 0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu,
    0x53380d13u, 0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u,
    0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u,
    0xd6990624u, 0xf40e3585u, 0x106aa070u, 0x19a4c116u, 0x1e376c08u,
    0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu,
    0x682e6ff3u, 0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u,
    0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u};

inline uint32_t rotr(uint32_t x, uint32_t n) noexcept {
  return (x >> n) | (x << (32u - n));
}

inline uint32_t ch(uint32_t x, uint32_t y, uint32_t z) noexcept {
  return (x & y) ^ (~x & z);
}

inline uint32_t maj(uint32_t x, uint32_t y, uint32_t z) noexcept {
  return (x & y) ^ (x & z) ^ (y & z);
}

inline uint32_t bigSigma0(uint32_t x) noexcept {
  return rotr(x, 2) ^ rotr(x, 13) ^ rotr(x, 22);
}

inline uint32_t bigSigma1(uint32_t x) noexcept {
  return rotr(x, 6) ^ rotr(x, 11) ^ rotr(x, 25);
}

inline uint32_t smallSigma0(uint32_t x) noexcept {
  return rotr(x, 7) ^ rotr(x, 18) ^ (x >> 3);
}

inline uint32_t smallSigma1(uint32_t x) noexcept {
  return rotr(x, 17) ^ rotr(x, 19) ^ (x >> 10);
}

inline uint32_t load_u32_be(const unsigned char* p) noexcept {
  return (uint32_t(p[0]) << 24) | (uint32_t(p[1]) << 16) |
         (uint32_t(p[2]) << 8) | (uint32_t(p[3]));
}

inline void store_u32_be(unsigned char* p, uint32_t v) noexcept {
  p[0] = static_cast<unsigned char>((v >> 24) & 0xffu);
  p[1] = static_cast<unsigned char>((v >> 16) & 0xffu);
  p[2] = static_cast<unsigned char>((v >> 8) & 0xffu);
  p[3] = static_cast<unsigned char>(v & 0xffu);
}

inline uint8_t hex_val(char c) noexcept {
  if (c >= '0' && c <= '9') return static_cast<uint8_t>(c - '0');
  if (c >= 'a' && c <= 'f') return static_cast<uint8_t>(10 + (c - 'a'));
  if (c >= 'A' && c <= 'F') return static_cast<uint8_t>(10 + (c - 'A'));
  return 0xffu;
}

}  // namespace

void IngressDigest::append_u32_be(std::string& out, uint32_t v) noexcept {
  out.push_back(static_cast<char>((v >> 24) & 0xffu));
  out.push_back(static_cast<char>((v >> 16) & 0xffu));
  out.push_back(static_cast<char>((v >> 8) & 0xffu));
  out.push_back(static_cast<char>(v & 0xffu));
}

std::string IngressDigest::serialize_canonical(
    std::string_view normalized_json, uint32_t validation_mask,
    IngressErrorCode error_code) noexcept {
  std::string out;
  out.reserve(normalized_json.size() + 8);
  out.append(normalized_json.data(), normalized_json.size());
  append_u32_be(out, validation_mask);
  append_u32_be(out, static_cast<uint32_t>(error_code));
  return out;
}

Digest IngressDigest::compute(std::string_view normalized_json,
                              uint32_t validation_mask,
                              IngressErrorCode error_code) noexcept {
  const std::string serialized =
      serialize_canonical(normalized_json, validation_mask, error_code);
  return sha256(reinterpret_cast<const unsigned char*>(serialized.data()),
                serialized.size());
}

std::string IngressDigest::hex_encode(const Digest& d) noexcept {
  static constexpr char HEX[] = "0123456789abcdef";
  std::string out;
  out.resize(64);
  for (size_t i = 0; i < 32; ++i) {
    out[2 * i] = HEX[(d[i] >> 4) & 0x0f];
    out[2 * i + 1] = HEX[d[i] & 0x0f];
  }
  return out;
}

Digest IngressDigest::hex_decode(std::string_view hex_string) noexcept {
  Digest out{};
  out.fill(0);

  if (hex_string.size() != 64) {
    return out;
  }

  for (size_t i = 0; i < 32; ++i) {
    const uint8_t hi = hex_val(hex_string[2 * i]);
    const uint8_t lo = hex_val(hex_string[2 * i + 1]);
    if (hi == 0xffu || lo == 0xffu) {
      out.fill(0);
      return out;
    }
    out[i] = static_cast<unsigned char>((hi << 4) | lo);
  }
  return out;
}

bool IngressDigest::verify_determinism(std::string_view normalized_json,
                                       uint32_t validation_mask,
                                       IngressErrorCode error_code,
                                       int iterations) noexcept {
  if (iterations <= 0) return false;

  const Digest first = compute(normalized_json, validation_mask, error_code);
  for (int i = 1; i < iterations; ++i) {
    const Digest next = compute(normalized_json, validation_mask, error_code);
    if (next != first) return false;
  }
  return true;
}

Digest IngressDigest::sha256(const unsigned char* input,
                             size_t input_len) noexcept {
  // Initial hash values
  uint32_t H[8] = {0x6a09e667u, 0xbb67ae85u, 0x3c6ef372u, 0xa54ff53au,
                   0x510e527fu, 0x9b05688cu, 0x1f83d9abu, 0x5be0cd19u};

  // Process input in 512-bit blocks with standard padding
  // We stream blocks without allocating the full padded message when possible.
  const uint64_t bit_len = static_cast<uint64_t>(input_len) * 8ull;

  auto process_block = [&](const unsigned char block[64]) noexcept {
    uint32_t W[64];
    for (int t = 0; t < 16; ++t) {
      W[t] = load_u32_be(block + 4 * t);
    }
    for (int t = 16; t < 64; ++t) {
      W[t] =
          smallSigma1(W[t - 2]) + W[t - 7] + smallSigma0(W[t - 15]) + W[t - 16];
    }

    uint32_t a = H[0], b = H[1], c = H[2], d = H[3];
    uint32_t e = H[4], f = H[5], g = H[6], h = H[7];

    for (int t = 0; t < 64; ++t) {
      const uint32_t T1 = h + bigSigma1(e) + ch(e, f, g) + K[t] + W[t];
      const uint32_t T2 = bigSigma0(a) + maj(a, b, c);
      h = g;
      g = f;
      f = e;
      e = d + T1;
      d = c;
      c = b;
      b = a;
      a = T1 + T2;
    }

    H[0] += a;
    H[1] += b;
    H[2] += c;
    H[3] += d;
    H[4] += e;
    H[5] += f;
    H[6] += g;
    H[7] += h;
  };

  // Full blocks from input
  size_t offset = 0;
  while (offset + 64 <= input_len) {
    process_block(input + offset);
    offset += 64;
  }

  // Final padding blocks
  unsigned char block[64];
  size_t rem = input_len - offset;
  if (rem > 0) {
    std::memcpy(block, input + offset, rem);
  }
  // append 0x80
  block[rem] = 0x80u;
  // zero the rest
  if (rem + 1 < 64) {
    std::memset(block + rem + 1, 0, 64 - (rem + 1));
  }

  if (rem >= 56) {
    // Not enough room for length, process this block and use another.
    process_block(block);
    std::memset(block, 0, 64);
  }

  // write length in bits (big-endian) into last 8 bytes
  block[56] = static_cast<unsigned char>((bit_len >> 56) & 0xffu);
  block[57] = static_cast<unsigned char>((bit_len >> 48) & 0xffu);
  block[58] = static_cast<unsigned char>((bit_len >> 40) & 0xffu);
  block[59] = static_cast<unsigned char>((bit_len >> 32) & 0xffu);
  block[60] = static_cast<unsigned char>((bit_len >> 24) & 0xffu);
  block[61] = static_cast<unsigned char>((bit_len >> 16) & 0xffu);
  block[62] = static_cast<unsigned char>((bit_len >> 8) & 0xffu);
  block[63] = static_cast<unsigned char>(bit_len & 0xffu);

  process_block(block);

  Digest out{};
  // SHA-256 output is H0..H7 big-endian
  for (int i = 0; i < 8; ++i) {
    store_u32_be(out.data() + 4 * i, H[i]);
  }
  return out;
}

}  // namespace qlever::ingress
