/// Which experience the shell locked onto for the current install.
///
/// - [portal] — returning user previously routed to the WebView.
/// - [native] — returning user previously routed to the native game.
/// - [unset]  — first launch, gate has not yet decided.
enum RunLane {
  portal,
  native,
  unset;

  static RunLane parse(String? raw) {
    switch (raw) {
      case 'portal':
        return RunLane.portal;
      case 'native':
        return RunLane.native;
      default:
        return RunLane.unset;
    }
  }

  String serialise() => name;
}
