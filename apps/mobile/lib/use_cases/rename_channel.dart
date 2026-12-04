import '../domain/repositories/channel_repository.dart';

/// The caption is empty or longer than 100 characters.
class InvalidCaption implements Exception {
  const InvalidCaption();

  @override
  String toString() => 'InvalidCaption';
}

class RenameChannel {
  const RenameChannel(this._repository);

  static const maxLength = 100;

  final ChannelRepository _repository;

  /// Trims [caption]; length is counted in Unicode code points.
  Future<void> call(int channelId, String caption) async {
    final trimmed = caption.trim();
    if (trimmed.isEmpty || trimmed.runes.length > maxLength) {
      throw const InvalidCaption();
    }
    await _repository.rename(channelId, trimmed);
  }
}
