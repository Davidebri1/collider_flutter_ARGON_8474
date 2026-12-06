// Where a file in the build is played from. Made by mavis (2026-12-06).
//
// A file in the build has one key, and that key is its address everywhere except the web: the
// web build serves the build's own assets folder in front of the keys, so the address there is
// the key under that folder. A file that comes from the network keeps its own address.
library;

/// The address a bundled or remote clip or song is played from.
///
/// [path] is either the address of a remote file or the key of a file in the build.
String bundledMediaUrl(String path, {required bool web}) {
  if (path.startsWith('http://') || path.startsWith('https://')) return path;
  final key = path.startsWith('assets/') ? path : 'assets/$path';
  return web ? 'assets/$key' : key;
}
