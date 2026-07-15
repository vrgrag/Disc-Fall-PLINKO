/// Parsed reply from the gate (config) endpoint.
///
/// Wire format from the backend is `{ ok, url, expires, message }`.
/// The Dart field names are renamed here but the JSON keys are mapped
/// verbatim — the backend contract is preserved.
class GateVerdict {
  const GateVerdict({
    required this.approved,
    this.portalUrl,
    this.note,
    this.validUntil,
  });

  /// Backend `ok` — true means show the WebView with [portalUrl].
  final bool approved;

  /// Backend `url` — content URL to load into the WebView.
  final String? portalUrl;

  /// Backend `message` — diagnostic note (e.g. "organic").
  final String? note;

  /// Backend `expires` — unix seconds after which [portalUrl] must be
  /// refreshed against the gate again.
  final int? validUntil;

  factory GateVerdict.fromMap(Map<String, dynamic> map) {
    return GateVerdict(
      approved: map['ok'] as bool? ?? false,
      portalUrl: map['url'] as String?,
      note: map['message'] as String?,
      validUntil: map['expires'] as int?,
    );
  }

  factory GateVerdict.rejected(String reason) =>
      GateVerdict(approved: false, note: reason);

  bool get hasPortalUrl => portalUrl != null && portalUrl!.isNotEmpty;
}
