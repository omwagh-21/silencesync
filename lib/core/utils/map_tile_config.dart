/// Shared tile layer configuration for `flutter_map` views across Places.
class MapTileConfig {
  MapTileConfig._();

  static String tileUrl(String style) {
    switch (style) {
      case 'satellite':
        return 'https://mt{s}.google.com/vt/lyrs=y&x={x}&y={y}&z={z}';
      case 'terrain':
        return 'https://mt{s}.google.com/vt/lyrs=p&x={x}&y={y}&z={z}';
      case 'osm':
        return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
      case 'roadmap':
      default:
        return 'https://mt{s}.google.com/vt/lyrs=m&x={x}&y={y}&z={z}';
    }
  }

  static List<String> subdomains(String style) =>
      style == 'osm' ? const [] : const ['0', '1', '2', '3'];
}
