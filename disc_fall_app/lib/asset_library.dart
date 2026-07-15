// ============================================================
// AssetLibrary — single source of asset paths for Disc Fall.
// ============================================================
// Any `Image.asset(...)` in this app funnels through here so that
// the addon-folder segment (`_shellPack`) can be renamed in one place
// on every new project. Two apps sharing the same asset-folder
// segment in the compiled APK is a cross-submission fingerprint —
// see `.cursor/rules/custom_screens.md` → [FINGERPRINT] block.
// ============================================================

class AssetLibrary {
  const AssetLibrary._();

  // Shell (gray) addon pack — orientation-aware backgrounds.
  static const String _shellPack = 'assets/disc_fall_shell_pack';

  // Game (native/organic) art lives at the assets/ root because
  // this project inherited its game module from the earlier
  // prototype. Only the shell pack is diversified.
  static const String _root = 'assets';

  // Shell screens
  static const String verticalLoad = '$_shellPack/Vertical_Loading_Screen.webp';
  static const String horizontalLoad =
      '$_shellPack/Horizontal_Loading_Screen.webp';
  static const String verticalNoLink =
      '$_shellPack/Vertical_Nowifi_Screen.webp';
  static const String horizontalNoLink =
      '$_shellPack/Horizontal_Nowifi_Screen.webp';
  static const String verticalPermit =
      '$_shellPack/Vertical_Notifications_Screen.webp';
  static const String horizontalPermit =
      '$_shellPack/Horizontal_Notifications_Screen.webp';

  // Game art
  static const String bgOne = '$_root/bg1_asset.webp';
  static const String bgTwo = '$_root/bg2_asset.webp';
  static const String bgThree = '$_root/bg3_asset.webp';
  static const String hub = '$_root/circular_hub_asset.webp';
  static const String puzzleDisc = '$_root/circular_puzzle_disc_asset.webp';
  static const String collectionSphere = '$_root/collection_sphere_asset.webp';
  static const String colorDisk = '$_root/color_disk_asset.webp';
  static const String emptyPuzzle = '$_root/empty_circular_puzzle_asset.webp';
  static const String gameName = '$_root/Game_Name.webp';
  static const String socket = '$_root/socket_asset.webp';
  static const String targetMarker = '$_root/target_marker_asset.webp';
  static const String iconArt = '$_root/Icon2.webp';

  /// Every image that must be resident in memory before the game
  /// screen paints its first frame.
  static const List<String> gameArt = <String>[
    bgOne,
    bgTwo,
    bgThree,
    hub,
    puzzleDisc,
    collectionSphere,
    colorDisk,
    emptyPuzzle,
    gameName,
    socket,
    targetMarker,
  ];
}
