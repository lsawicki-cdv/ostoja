import 'dart:io';

const _types = {
  'html': 'text/html; charset=utf-8',
  'js': 'text/javascript',
  'mjs': 'text/javascript',
  'wasm': 'application/wasm',
  'json': 'application/json',
  'css': 'text/css',
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'svg': 'image/svg+xml',
  'ico': 'image/x-icon',
  'ttf': 'font/ttf',
  'otf': 'font/otf',
  'woff2': 'font/woff2',
  'txt': 'text/plain; charset=utf-8',
};

/// Files of the web build, served only from inside [webDir] (design 5.4).
class StaticFiles {
  StaticFiles(this.webDir);

  final String? webDir;

  /// The file at [relativePath], or null when it is missing, is not a file
  /// or its real path lies outside the web directory.
  Future<File?> find(String relativePath) async {
    final dir = webDir;
    if (dir == null) return null;
    try {
      final root = await Directory(dir).resolveSymbolicLinks();
      final real = await File('$root/$relativePath').resolveSymbolicLinks();
      if (!real.startsWith('$root/')) return null;
      final file = File(real);
      return await file.exists() ? file : null;
    } on FileSystemException {
      return null;
    }
  }

  static String contentType(String path) {
    final name = path.split('/').last;
    final dot = name.lastIndexOf('.');
    final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    return _types[ext] ?? 'application/octet-stream';
  }
}
