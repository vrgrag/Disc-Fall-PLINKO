// ignore_for_file: avoid_print
// ============================================================
// seal_maker.dart — encodes plaintext secrets for Disc Fall.
// ============================================================
// Run:  dart run tool/seal_maker.dart
// Paste the printed byte arrays into lib/setup/secure_strings.dart.
//
// ⚠️ Always run via `dart run` (native 64-bit ints). Never port this
// to PowerShell — its integer type overflows at 32 bits and corrupts
// the output.
//
// Keep `seed` + `streamLen` IDENTICAL to lib/cipher/obfuscator.dart.
// ============================================================

const String seed = 'Ky8!vT2mPhZq_r4';
const int streamLen = 32;

List<int> _weave() {
  int hash = 0x811C9DC5;
  for (final int c in seed.codeUnits) {
    hash = (hash ^ c) & 0xFFFFFFFF;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  int state = hash == 0 ? 0x9E3779B9 : hash;
  final List<int> out = List<int>.filled(streamLen, 0);
  for (int i = 0; i < streamLen; i++) {
    state ^= (state << 13) & 0xFFFFFFFF;
    state ^= state >> 17;
    state ^= (state << 5) & 0xFFFFFFFF;
    state &= 0xFFFFFFFF;
    out[i] = (state >> 16) & 0xFF;
  }
  return out;
}

final List<int> _stream = _weave();

List<int> _fold(String plain) {
  final List<int> bytes = plain.codeUnits;
  final List<int> out = List<int>.filled(bytes.length, 0);
  for (int i = 0; i < bytes.length; i++) {
    out[i] = (bytes[i] ^ _stream[i % streamLen] ^ (i & 0xFF)) & 0xFF;
  }
  return out;
}

void _emit(String label, String plain) {
  if (plain.isEmpty) {
    print('// $label — (empty, fill in later)');
    print('const <int>[];\n');
    return;
  }
  final List<int> packed = _fold(plain);
  print('// $label  <=  "$plain"');
  print('const <int>[${packed.join(', ')}];\n');
}

void main() {
  // ── Disc Fall plaintext values ─────────────────────────────
  const String gatewayUrl = 'https://discfall.com/config.php';
  const String gcdBase = 'https://gcdsdk.appsflyer.com/install_data/v4.0/';
  const String chromeStamp = '149.0.7823.117';
  const String wkStamp = '537.36';

  const String afDevKey = 'BfimLXbtr5P3eczsQZVqzP';
  const String fbProject = '849971635192';

  print('=== Disc Fall — seal_maker output ===\n');
  _emit('gatewayUrl', gatewayUrl);
  _emit('gcdBase', gcdBase);
  _emit('chromeStamp', chromeStamp);
  _emit('wkStamp', wkStamp);
  _emit('afDevKey', afDevKey);
  _emit('fbProject', fbProject);
}
