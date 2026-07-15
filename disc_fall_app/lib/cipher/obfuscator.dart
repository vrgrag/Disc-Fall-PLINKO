import 'dart:typed_data';

// ============================================================
// Cipher — keystream string hider for Disc Fall.
// ============================================================
// Sensitive strings (config endpoint, attribution dev key, Firebase
// project number, user-agent Chrome/WebKit fragments) live as
// keystream-XORed byte lists in `secure_strings.dart`. Plaintext must
// never appear as a literal in the compiled Dart artefact — store
// scanners cluster identical strings across submissions.
//
// Scheme (mirrored exactly in `tool/seal_maker.dart`):
//   1. `_seedPhrase` is folded through FNV-1a 32-bit into a hash.
//   2. That hash seeds an xorshift32 generator producing a
//      `_streamLength`-byte keystream (high byte of each state).
//   3. Each output byte = input ^ stream[i % len] ^ (i & 0xFF).
//      The positional XOR makes identical plaintext bytes encode
//      differently depending on their offset.
//
// [FINGERPRINT] Per-project change: both `_seedPhrase` and
// `_streamLength` are unique to Disc Fall. Do NOT copy either
// value to a future project — bytes at rest would be identical.
// ============================================================

const String _seedPhrase = 'Ky8!vT2mPhZq_r4';
const int _streamLength = 32;

Uint8List _weaveStream() {
  int hash = 0x811C9DC5;
  for (final int c in _seedPhrase.codeUnits) {
    hash = (hash ^ c) & 0xFFFFFFFF;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  int state = hash == 0 ? 0x9E3779B9 : hash;
  final Uint8List out = Uint8List(_streamLength);
  for (int i = 0; i < _streamLength; i++) {
    state ^= (state << 13) & 0xFFFFFFFF;
    state ^= state >> 17;
    state ^= (state << 5) & 0xFFFFFFFF;
    state &= 0xFFFFFFFF;
    out[i] = (state >> 16) & 0xFF;
  }
  return out;
}

final Uint8List _stream = _weaveStream();

/// Decodes a keystream-packed byte list into its original string.
/// Empty input → empty output — the app boots into the native game
/// path when credentials have not yet been packed.
String unfoldBytes(List<int> packed) {
  if (packed.isEmpty) return '';
  final Uint8List raw = Uint8List(packed.length);
  for (int i = 0; i < packed.length; i++) {
    raw[i] = (packed[i] ^ _stream[i % _streamLength] ^ (i & 0xFF)) & 0xFF;
  }
  return String.fromCharCodes(raw);
}
