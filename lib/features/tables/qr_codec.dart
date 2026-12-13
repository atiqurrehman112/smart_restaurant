class TableQrCodec {
  const TableQrCodec(this.webBaseUrl, {this.development = false});
  static const configuredBase = String.fromEnvironment('QR_WEB_BASE_URL');
  final String webBaseUrl;
  final bool development;
  static final _reference = RegExp(r'^[A-Za-z0-9_-]{43}$');
  bool get configured {
    try {
      _base();
      return true;
    } catch (_) {
      return false;
    }
  }

  bool get localOnly {
    final uri = _base();
    return uri.scheme == 'http' ||
        ['localhost', '127.0.0.1', '::1'].contains(uri.host);
  }

  Uri _base() {
    final uri = Uri.tryParse(webBaseUrl);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.scheme != 'https' && !(development && uri.scheme == 'http')) ||
        webBaseUrl.length > 512) {
      throw const FormatException(
        'Configure a trusted customer web base URL first.',
      );
    }
    return uri.replace(
      path: uri.path.endsWith('/') ? uri.path : '${uri.path}/',
    );
  }

  static String? fromRoute(String route) {
    final match = RegExp(r'^/table/v1/([A-Za-z0-9_-]{43})$').firstMatch(route);
    return match?.group(1);
  }

  String parse(String raw) {
    if (raw.length > 1024) {
      throw const FormatException('Not a supported table QR link.');
    }
    final base = _base();
    final uri = Uri.tryParse(raw.trim());
    if (uri == null ||
        uri.scheme != base.scheme ||
        uri.host != base.host ||
        uri.port != base.port ||
        uri.path != base.path ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery) {
      throw const FormatException(
        'Use a table QR link from this restaurant application.',
      );
    }
    final ref = fromRoute(uri.fragment);
    if (ref == null) {
      throw const FormatException('Not a supported table QR link.');
    }
    return ref;
  }

  String link(String reference) {
    if (!_reference.hasMatch(reference)) {
      throw const FormatException('Invalid table reference.');
    }
    return _base().replace(fragment: '/table/v1/$reference').toString();
  }

  static bool isReference(String value) => _reference.hasMatch(value);
}
