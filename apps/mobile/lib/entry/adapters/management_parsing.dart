import '../../domain/entities/access_id.dart';
import '../../domain/entities/account_details.dart';
import '../../domain/entities/channel_function.dart';
import '../../domain/entities/client_app.dart';
import '../../domain/entities/cloud_notification.dart';
import '../../domain/entities/device.dart';
import '../../domain/entities/linked_item.dart';
import '../../domain/entities/managed_location.dart';

// The cloud's answers are free-form: a wrongly typed field reads as missing,
// and an entry without an integer id gives null and is dropped.

/// An int 0-100, else null.
int? percentOf(Object? v) => v is int && v >= 0 && v <= 100 ? v : null;

/// A channel's Wi-Fi signal, else that of its radio link to a bridge.
int? signalOf(Object? extendedState) => extendedState is Map
    ? percentOf(extendedState['wifiSignalStrength']) ??
          percentOf(extendedState['bridgeNodeSignalStrength'])
    : null;

Device? deviceFrom(Object? raw) {
  if (raw case {'id': final int id}) {
    final wifi = _wifiOf(raw['channels']);
    return Device(
      id: id,
      name: _string(raw['name']),
      comment: _nonBlank(raw['comment']),
      enabled: _bool(raw['enabled']) ?? false,
      connected: _bool(raw['connected']),
      softwareVersion: _string(raw['softwareVersion']),
      lastConnected: _date(raw['lastConnected']),
      lastIp: _ip(raw['lastIpv4']),
      registered: _date(raw['regDate']),
      registrationIp: _ip(raw['regIpv4']),
      location: _linked(raw['location']),
      channels: _listOf(raw['channels'], _channel),
      wifiSignal: wifi?.signal,
      wifiRssi: wifi?.rssi,
    );
  }
  return null;
}

/// The channels of a `GET channels` answer, by the location that applies.
Map<int, List<LinkedChannel>> channelsByLocation(List<Object?> list) {
  final byLocation = <int, List<LinkedChannel>>{};
  for (final raw in list) {
    final channel = _channel(raw);
    if (channel == null) continue;
    if (raw case {'locationId': final int locationId}) {
      (byLocation[locationId] ??= []).add(channel);
    }
  }
  return byLocation;
}

/// [channels] come from [channelsByLocation]: a location's own `channels`
/// lacks those that inherit it from their device.
ManagedLocation? locationFrom(
  Object? raw,
  Map<int, List<LinkedChannel>> channels,
) {
  if (raw case {'id': final int id}) {
    return ManagedLocation(
      id: id,
      caption: _nonBlank(raw['caption']),
      enabled: _bool(raw['enabled']) ?? false,
      devices: _listOf(raw['ioDevices'], _linkedDevice),
      accessIds: _listOf(raw['accessIds'], _linked),
      channels: channels[id] ?? const [],
    );
  }
  return null;
}

ClientApp? clientAppFrom(Object? raw) {
  if (raw case {'id': final int id}) {
    return ClientApp(
      id: id,
      name: _string(raw['name']),
      caption: _nonBlank(raw['caption']),
      enabled: _bool(raw['enabled']) ?? false,
      connected: _bool(raw['connected']),
      softwareVersion: _string(raw['softwareVersion']),
      lastAccess: _date(raw['lastAccessDate']),
      lastIp: _ip(raw['lastAccessIpv4']),
      registered: _date(raw['regDate']),
      registrationIp: _ip(raw['regIpv4']),
      accessId: _linked(raw['accessId']),
    );
  }
  return null;
}

AccessId? accessIdFrom(Object? raw) {
  if (raw case {'id': final int id}) {
    return AccessId(
      id: id,
      caption: _nonBlank(raw['caption']),
      enabled: _bool(raw['enabled']) ?? false,
      activeNow: _bool(raw['activeNow']),
      activeFrom: _date(raw['activeFrom']),
      activeTo: _date(raw['activeTo']),
      activeHours: _activeHours(raw['activeHours']),
      locations: _listOf(raw['locations'], _linked),
      clientApps: _listOf(raw['clientApps'], _linkedClientApp),
    );
  }
  return null;
}

CloudNotification? notificationFrom(Object? raw) {
  if (raw case {'id': final int id}) {
    return CloudNotification(
      id: id,
      title: _string(raw['title']),
      body: _string(raw['body']),
      recipients: _listOf(raw['accessIds'], _linked),
    );
  }
  return null;
}

/// Throws when [json] is not an object with a string `email`.
AccountDetails accountFrom(Object? json) {
  final account = json as Map;
  return AccountDetails(
    email: account['email'] as String,
    timezone: _string(account['timezone']),
    locale: _string(account['locale']),
    devicesRegistrationUntil: _date(account['ioDevicesRegistrationEnabled']),
    clientAppsRegistrationUntil: _date(account['clientsRegistrationEnabled']),
  );
}

String? _string(Object? v) => v is String ? v : null;

String? _nonBlank(Object? v) => firstNonBlank(_string(v));

bool? _bool(Object? v) => v is bool ? v : null;

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// Only a dotted IPv4 address, so nothing else can appear as one.
String? _ip(Object? v) {
  if (v is! String) return null;
  try {
    Uri.parseIPv4Address(v);
  } on FormatException {
    return null;
  }
  return v;
}

List<T> _listOf<T extends Object>(Object? raw, T? Function(Object?) parse) => [
  if (raw is List)
    for (final item in raw) ?parse(item),
];

LinkedItem? _linked(Object? raw) => raw is Map && raw['id'] is int
    ? LinkedItem(id: raw['id'] as int, caption: _nonBlank(raw['caption']))
    : null;

LinkedItem? _linkedDevice(Object? raw) => raw is Map && raw['id'] is int
    ? LinkedItem(
        id: raw['id'] as int,
        caption: firstNonBlank(_string(raw['comment']), _string(raw['name'])),
      )
    : null;

LinkedItem? _linkedClientApp(Object? raw) => raw is Map && raw['id'] is int
    ? LinkedItem(
        id: raw['id'] as int,
        caption: firstNonBlank(_string(raw['caption']), _string(raw['name'])),
      )
    : null;

LinkedChannel? _channel(Object? raw) {
  if (raw case {'id': final int id}) {
    final function = raw['functionId'];
    return LinkedChannel(
      id: id,
      caption: _nonBlank(raw['caption']),
      function: ChannelFunction.fromId(function is int ? function : -1),
    );
  }
  return null;
}

/// Of the first channel with a usable Wi-Fi signal.
({int signal, int? rssi})? _wifiOf(Object? channels) {
  if (channels is! List) return null;
  for (final channel in channels) {
    if (channel case {'state': {'extendedState': final Map extended}}) {
      final signal = percentOf(extended['wifiSignalStrength']);
      if (signal == null) continue;
      final rssi = extended['wifiRSSI'];
      return (signal: signal, rssi: rssi is int ? rssi : null);
    }
  }
  return null;
}

Map<int, List<int>>? _activeHours(Object? raw) {
  if (raw is! Map) return null;
  final week = <int, List<int>>{};
  for (final MapEntry(:key, :value) in raw.entries) {
    final day = key is String ? int.tryParse(key) : null;
    if (day == null || day < 1 || day > 7 || value is! List) continue;
    week[day] = [
      for (final hour in value)
        if (hour is int && hour >= 0 && hour <= 23) hour,
    ];
  }
  return week;
}
