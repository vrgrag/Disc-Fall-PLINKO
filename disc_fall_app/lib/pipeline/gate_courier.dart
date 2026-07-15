import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core_types/gate_verdict.dart';
import '../setup/disc_core.dart';
import 'pref_box.dart';
import 'spoof_client.dart';

// ============================================================
// GateCourier — POSTs the merged body, parses the verdict.
// ============================================================
// Sends the assembled attribution + device body to the gate endpoint
// with a 15 s timeout. On an "approved" reply the portal URL + expiry
// are cached in `PrefBox` so returning launches can fall back to
// them if the network later fails. A missing endpoint or any error
// yields a rejected verdict which routes the user to the native game.
// ============================================================

class GateCourier {
  GateCourier(this._box);

  final PrefBox _box;

  Future<GateVerdict> ask(Map<String, dynamic> body) async {
    final String endpoint = DiscCore.gatewayEndpoint;
    if (endpoint.isEmpty) {
      return GateVerdict.rejected('no-endpoint');
    }

    try {
      final dynamic response = await discNet
          .post(
            Uri.parse(endpoint),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      if (kDebugMode) {
        debugPrint('[GateCourier] response: ${response.statusCode} '
            '${response.body}');
      }

      if (response.statusCode != 200) {
        return GateVerdict.rejected('http-${response.statusCode}');
      }

      final Map<String, dynamic> map =
          jsonDecode(response.body) as Map<String, dynamic>;
      final GateVerdict verdict = GateVerdict.fromMap(map);

      if (verdict.approved && verdict.hasPortalUrl) {
        await _box.writePortalUrl(verdict.portalUrl!);
        if (verdict.validUntil != null) {
          await _box.writeLinkExpires(verdict.validUntil!);
        }
      }
      return verdict;
    } catch (e) {
      return GateVerdict.rejected(e.toString());
    }
  }

  Future<String?> cachedPortalUrl() => _box.readPortalUrl();
}
