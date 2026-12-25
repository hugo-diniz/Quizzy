/// Sur le web, un navigateur ne peut pas héberger de partie.
const canHostLocally = false;

class LocalHost {
  String get url => throw UnsupportedError('web');
  static Future<LocalHost> start() => throw UnsupportedError('web');
  Future<void> stop() async {}
}
