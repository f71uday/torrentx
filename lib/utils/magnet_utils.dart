/// Utilities for inspecting, extracting info-hashes from, and building magnet URIs.
class MagnetUtils {
  MagnetUtils._();

  static final RegExp _hexHashRegex = RegExp(r'^[0-9a-fA-F]{40}$');
  static final RegExp _base32HashRegex = RegExp(r'^[a-zA-Z2-7]{32}$');
  static final RegExp _xtBtihRegex = RegExp(
    r'urn:btih:([0-9a-zA-Z]{32,40})(?:[^0-9a-zA-Z]|$)',
    caseSensitive: false,
  );

  /// Returns `true` when [uri] looks like a `magnet:?` link.
  static bool isMagnet(String? uri) {
    if (uri == null) return false;
    return uri.trim().toLowerCase().startsWith('magnet:?');
  }

  /// Extracts a lowercase BitTorrent v1 (`btih`) info-hash from a magnet URI
  /// or directly from a raw 40-char hex / 32-char base32 hash string.
  static String? extractInfoHash(String? uri) {
    if (uri == null) return null;
    final trimmed = uri.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.toLowerCase().startsWith('magnet:')) {
      final parsed = Uri.tryParse(trimmed);
      if (parsed != null) {
        for (final entry in parsed.queryParametersAll.entries) {
          if (entry.key.toLowerCase() != 'xt') continue;
          for (final value in entry.value) {
            final lower = value.trim().toLowerCase();
            if (!lower.startsWith('urn:btih:')) continue;
            final candidate = value.trim().substring('urn:btih:'.length);
            if (_isValidInfoHash(candidate)) {
              return candidate.toLowerCase();
            }
          }
        }
      }

      final match = _xtBtihRegex.firstMatch(trimmed);
      if (match != null) {
        final candidate = match.group(1);
        if (candidate != null && _isValidInfoHash(candidate)) {
          return candidate.toLowerCase();
        }
      }
      return null;
    }

    if (_isValidInfoHash(trimmed)) {
      return trimmed.toLowerCase();
    }
    return null;
  }

  /// Builds a canonical magnet URI from a valid 40-char hex or 32-char base32
  /// info-hash (or another magnet URI containing one).
  static String? buildMagnetFromHash(String infoHash, {String? name}) {
    final hash = extractInfoHash(infoHash);
    if (hash == null) return null;
    final base = 'magnet:?xt=urn:btih:$hash';
    final trimmedName = name?.trim() ?? '';
    if (trimmedName.isEmpty) return base;
    return '$base&dn=${Uri.encodeQueryComponent(trimmedName)}';
  }

  static bool _isValidInfoHash(String value) =>
      _hexHashRegex.hasMatch(value) || _base32HashRegex.hasMatch(value);
}
