import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

// ============================================================
// NetProbe — connectivity helper (adapter + real DNS lookup).
// ============================================================
// `pingOnline()` performs a REAL DNS probe because captive portals
// and limited networks report an adapter connection while blocking
// upstream. Timeout is 7 seconds per .cursor/rules/gray_part_pitfalls.md
// §3 — real "no internet" cases throw `SocketException` instantly,
// so the wider timeout is essentially free.
//
// VPN is treated as a valid interface (also per §3) — many users
// keep an always-on VPN and the shell must NOT surface the No-Wi-Fi
// screen while a VPN tunnel is up.
// ============================================================

const Set<ConnectivityResult> _activeInterfaces = <ConnectivityResult>{
  ConnectivityResult.wifi,
  ConnectivityResult.mobile,
  ConnectivityResult.ethernet,
  ConnectivityResult.vpn,
  ConnectivityResult.bluetooth,
  ConnectivityResult.other,
};

class NetProbe {
  NetProbe({Connectivity? connectivity})
      : _plugin = connectivity ?? Connectivity();

  final Connectivity _plugin;

  Future<bool> pingOnline() async {
    final List<ConnectivityResult> states = await _plugin.checkConnectivity();
    if (!states.any(_activeInterfaces.contains)) return false;

    try {
      final List<InternetAddress> answer = await InternetAddress.lookup(
        'cloudflare.com',
      ).timeout(const Duration(seconds: 7));
      return answer.isNotEmpty && answer.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Stream<List<ConnectivityResult>> get stream => _plugin.onConnectivityChanged;
}
