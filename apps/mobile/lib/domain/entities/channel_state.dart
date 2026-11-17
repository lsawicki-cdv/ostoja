/// Null fields mean the cloud reported no value: `on` null is "unknown",
/// `targetTemperature` null is "no target set".
class ChannelState {
  const ChannelState({
    this.on,
    this.shutPercent,
    this.temperature,
    this.humidity,
    this.targetTemperature,
  });

  final bool? on;
  final int? shutPercent;
  final double? temperature;
  final double? humidity;
  final double? targetTemperature;

  @override
  bool operator ==(Object other) =>
      other is ChannelState &&
      other.on == on &&
      other.shutPercent == shutPercent &&
      other.temperature == temperature &&
      other.humidity == humidity &&
      other.targetTemperature == targetTemperature;

  @override
  int get hashCode =>
      Object.hash(on, shutPercent, temperature, humidity, targetTemperature);
}
