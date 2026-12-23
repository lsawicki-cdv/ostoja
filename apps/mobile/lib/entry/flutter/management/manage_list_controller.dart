import 'package:flutter/foundation.dart';

import '../../../domain/errors/errors.dart';
import '../channel_texts.dart';
import '../poll_controller.dart';

/// State of one management view: every poll loads the whole list. The caller
/// owns it and must dispose it, which disposes the poll.
class ManageListController<T> extends ChangeNotifier {
  ManageListController({
    required this._load,
    required this.onUnauthorized,
    List<T>? initial,
  }) : _items = initial {
    poll = PollController(_refresh)..slow = true;
  }

  final Future<List<T>> Function() _load;

  /// Called with the reason when the cloud rejects the token.
  final void Function(String reason) onUnauthorized;

  late final PollController poll;

  List<T>? _items;
  bool _loaded = false;
  String? _banner;
  bool _disposed = false;

  /// The initial list, if any, until a load succeeds.
  List<T>? get items => _items;

  /// True once a load has succeeded.
  bool get loaded => _loaded;

  /// Banner text for a failed refresh; null when none.
  String? get banner => _banner;

  Future<void> refresh() => poll.refreshNow();

  Future<void> _refresh() async {
    try {
      final items = await _load();
      if (_disposed) return;
      _items = items;
      _loaded = true;
      _banner = null;
    } on DomainError catch (e) {
      if (_disposed) return;
      _handle(e);
      notifyListeners();
      rethrow;
    }
    notifyListeners();
  }

  void _handle(DomainError e) {
    switch (e) {
      case Unauthorized():
        poll.onCovered();
        onUnauthorized(e.message);
      case NotReachable():
        _banner = cannotReachBanner;
      case ServerError():
        _banner = serverErrorBanner;
      case ActionRejected() ||
          Conflict() ||
          LiveRefused() ||
          LiveProtocolError():
        break; // Not raised by a read; the switch must be exhaustive.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    poll.dispose();
    super.dispose();
  }
}
