import 'package:flutter/material.dart';

import '../../../domain/entities/access_id.dart';
import '../../../domain/entities/account_details.dart';
import '../../../domain/entities/client_app.dart';
import '../../../domain/entities/cloud_notification.dart';
import '../../../domain/entities/device.dart';
import '../../../domain/entities/linked_item.dart';
import '../../../domain/entities/managed_location.dart';
import '../channel_texts.dart';
import '../ui/date_texts.dart';

/// The kinds of related item that have a detail screen.
enum ManageKind { device, location, clientApp, accessId }

/// A related item; without a [kind] (a channel) it is not tappable.
class ManageLink {
  const ManageLink({
    this.kind,
    required this.id,
    required this.icon,
    required this.caption,
  });

  final ManageKind? kind;
  final int id;
  final IconData icon;
  final String caption;
}

typedef ManageRow = ({String label, String value});
typedef ManageSection = ({String title, List<ManageLink> links});

/// What one management view shows of its items.
class ManageView<T> {
  const ManageView({
    required this.title,
    required this.emptyText,
    required this.icon,
    required this.id,
    required this.name,
    required this.status,
    required this.rows,
    required this.sections,
  });

  final String title;
  final String emptyText;
  final IconData icon;
  final int Function(T item) id;
  final String Function(T item) name;

  /// The second line of a list row; null when there is nothing to say.
  final String? Function(T item) status;
  final List<ManageRow> Function(T item) rows;

  /// Only sections that have links.
  final List<ManageSection> Function(T item) sections;
}

const devicesView = ManageView<Device>(
  title: 'Devices',
  emptyText: 'No devices in the account.',
  icon: _deviceIcon,
  id: _deviceId,
  name: _deviceName,
  status: _deviceStatus,
  rows: _deviceRows,
  sections: _deviceSections,
);

const locationsView = ManageView<ManagedLocation>(
  title: 'Locations',
  emptyText: 'No locations in the account.',
  icon: _locationIcon,
  id: _locationId,
  name: _locationName,
  status: _locationStatus,
  rows: _locationRows,
  sections: _locationSections,
);

const clientAppsView = ManageView<ClientApp>(
  title: 'Client apps',
  emptyText: 'No client apps in the account.',
  icon: _clientAppIcon,
  id: _clientAppId,
  name: _clientAppName,
  status: _clientAppStatus,
  rows: _clientAppRows,
  sections: _clientAppSections,
);

const accessIdsView = ManageView<AccessId>(
  title: 'Access identifiers',
  emptyText: 'No access identifiers in the account.',
  icon: _accessIdIcon,
  id: _accessIdId,
  name: _accessIdName,
  status: _accessIdStatus,
  rows: _accessIdRows,
  sections: _accessIdSections,
);

const notificationsView = ManageView<CloudNotification>(
  title: 'Notifications',
  emptyText: 'No notifications in the account.',
  icon: Icons.notifications_outlined,
  id: _notificationId,
  name: _notificationName,
  status: _notificationStatus,
  rows: _notificationRows,
  sections: _notificationSections,
);

/// A list of one, so it has no empty list to describe.
const accountView = ManageView<AccountDetails>(
  title: 'Account',
  emptyText: '',
  icon: Icons.account_circle_outlined,
  id: _accountId,
  name: _accountName,
  status: _accountStatus,
  rows: _accountRows,
  sections: _accountSections,
);

const _deviceIcon = Icons.developer_board;
const _locationIcon = Icons.place_outlined;
const _clientAppIcon = Icons.smartphone;
const _accessIdIcon = Icons.key;

const _off = 'Off in Supla';

/// No row for a missing or blank value.
List<ManageRow> _row(String label, String? value) {
  final text = firstNonBlank(value);
  return [if (text != null) (label: label, value: text)];
}

String? _date(DateTime? date) => date == null ? null : dateTimeText(date);

String? _connection(bool enabled, bool? connected) => !enabled
    ? _off
    : switch (connected) {
        true => 'Connected',
        false => 'Not connected',
        null => null,
      };

List<ManageSection> _section(String title, List<ManageLink> links) => [
  if (links.isNotEmpty) (title: title, links: links),
];

List<ManageLink> _links(
  ManageKind kind,
  IconData icon,
  String unnamed,
  Iterable<LinkedItem?> items,
) => [
  for (final item in items.nonNulls)
    ManageLink(
      kind: kind,
      id: item.id,
      icon: icon,
      caption: firstNonBlank(item.caption) ?? unnamed,
    ),
];

List<ManageLink> _deviceLinks(List<LinkedItem> items) =>
    _links(ManageKind.device, _deviceIcon, _unnamedDevice, items);

List<ManageLink> _locationLinks(List<LinkedItem?> items) =>
    _links(ManageKind.location, _locationIcon, _unnamedLocation, items);

List<ManageLink> _clientAppLinks(List<LinkedItem> items) =>
    _links(ManageKind.clientApp, _clientAppIcon, _unnamedClientApp, items);

List<ManageLink> _accessIdLinks(List<LinkedItem?> items) =>
    _links(ManageKind.accessId, _accessIdIcon, _unnamedAccessId, items);

List<ManageLink> _channelLinks(List<LinkedChannel> channels) => [
  for (final channel in channels)
    ManageLink(
      id: channel.id,
      icon: builtInIcon(channel.function),
      caption: firstNonBlank(channel.caption) ?? 'Unnamed channel',
    ),
];

const _unnamedDevice = 'Unnamed device';
const _unnamedLocation = 'Unnamed location';
const _unnamedClientApp = 'Unnamed client app';
const _unnamedAccessId = 'Unnamed access identifier';

int _deviceId(Device d) => d.id;

String _deviceName(Device d) => d.shownName ?? _unnamedDevice;

String? _deviceStatus(Device d) => _connection(d.enabled, d.connected);

List<ManageRow> _deviceRows(Device d) => [
  ..._row('Status', _deviceStatus(d)),
  ..._row('Device name', d.name),
  ..._row('Software version', d.softwareVersion),
  ..._row('Wi-Fi signal', _wifi(d)),
  ..._row('Last connected', _date(d.lastConnected) ?? 'never'),
  ..._row('IP address', d.lastIp),
  ..._row('Registered', _date(d.registered)),
  ..._row('Registration IP address', d.registrationIp),
];

/// The stored signal of a device that is not connected may be old.
String? _wifi(Device d) {
  if (d.connected != true || d.wifiSignal == null) return null;
  final rssi = d.wifiRssi == null ? '' : ' (${d.wifiRssi} dBm)';
  return '${d.wifiSignal} %$rssi';
}

List<ManageSection> _deviceSections(Device d) => [
  ..._section('Location', _locationLinks([d.location])),
  ..._section('Channels', _channelLinks(d.channels)),
];

int _locationId(ManagedLocation l) => l.id;

String _locationName(ManagedLocation l) => l.shownName ?? _unnamedLocation;

String _locationStatus(ManagedLocation l) => !l.enabled
    ? _off
    : '${_count(l.devices.length, 'device')} · '
          '${_count(l.channels.length, 'channel')}';

String _count(int n, String noun) => '$n $noun${n == 1 ? '' : 's'}';

/// The counts of the status line show as sections here.
List<ManageRow> _locationRows(ManagedLocation l) =>
    _row('Status', l.enabled ? null : _off);

List<ManageSection> _locationSections(ManagedLocation l) => [
  ..._section('Devices', _deviceLinks(l.devices)),
  ..._section('Access identifiers', _accessIdLinks(l.accessIds)),
  ..._section('Channels', _channelLinks(l.channels)),
];

int _clientAppId(ClientApp a) => a.id;

String _clientAppName(ClientApp a) => a.shownName ?? _unnamedClientApp;

String? _clientAppStatus(ClientApp a) => _connection(a.enabled, a.connected);

List<ManageRow> _clientAppRows(ClientApp a) => [
  ..._row('Status', _clientAppStatus(a)),
  ..._row('App name', a.name),
  ..._row('Software version', a.softwareVersion),
  ..._row('Last access', _date(a.lastAccess)),
  ..._row('IP address', a.lastIp),
  ..._row('Registered', _date(a.registered)),
  ..._row('Registration IP address', a.registrationIp),
];

List<ManageSection> _clientAppSections(ClientApp a) =>
    _section('Access identifier', _accessIdLinks([a.accessId]));

int _accessIdId(AccessId a) => a.id;

String _accessIdName(AccessId a) => a.shownName ?? _unnamedAccessId;

String? _accessIdStatus(AccessId a) => !a.enabled
    ? _off
    : switch (a.activeNow) {
        true => 'Active now',
        false => 'Not active now',
        null => null,
      };

List<ManageRow> _accessIdRows(AccessId a) => [
  ..._row('Status', _accessIdStatus(a)),
  ..._row('Active from', _date(a.activeFrom)),
  ..._row('Active until', _date(a.activeTo)),
  ..._row("Active hours (account's time zone)", _week(a.activeHours)),
];

/// One line per weekday that has hours.
String? _week(Map<int, List<int>>? hours) {
  if (hours == null) return null;
  return [
    for (var day = 1; day <= weekdayNames.length; day++)
      if (hours[day]?.isNotEmpty ?? false)
        '${weekdayNames[day - 1]} ${_ranges(hours[day]!)}',
  ].join('\n');
}

/// "08:00-12:00, 14:00-16:00" for the hours 8-11, 14 and 15.
String _ranges(List<int> hours) {
  final ranges = <(int, int)>[];
  for (final hour in hours.toSet().toList()..sort()) {
    if (ranges.isNotEmpty && ranges.last.$2 == hour) {
      ranges.last = (ranges.last.$1, hour + 1);
    } else {
      ranges.add((hour, hour + 1));
    }
  }
  return ranges
      .map((r) => '${clockText(r.$1 * 60)}-${clockText(r.$2 * 60)}')
      .join(', ');
}

List<ManageSection> _accessIdSections(AccessId a) => [
  ..._section('Locations', _locationLinks(a.locations)),
  ..._section('Client apps', _clientAppLinks(a.clientApps)),
];

int _notificationId(CloudNotification n) => n.id;

String _notificationName(CloudNotification n) =>
    n.shownName ?? 'Unnamed notification';

/// Without a title the body is already the name.
String? _notificationStatus(CloudNotification n) =>
    firstNonBlank(n.title) == null ? null : firstNonBlank(n.body);

List<ManageRow> _notificationRows(CloudNotification n) => [
  ..._row('Title', n.title),
  ..._row('Message', n.body),
];

List<ManageSection> _notificationSections(CloudNotification n) =>
    _section('Recipients', _accessIdLinks(n.recipients));

int _accountId(AccountDetails a) => 0;

String _accountName(AccountDetails a) =>
    firstNonBlank(a.email) ?? 'Unnamed account';

String? _accountStatus(AccountDetails a) => null;

List<ManageRow> _accountRows(AccountDetails a) => [
  ..._row('Email', a.email),
  ..._row('Time zone', a.timezone),
  ..._row('Language', a.locale),
  ..._row('Adding devices', _window(a.devicesRegistrationUntil)),
  ..._row('Adding client apps', _window(a.clientAppsRegistrationUntil)),
];

String _window(DateTime? until) =>
    until == null ? 'off' : 'on until ${dateTimeText(until)}';

List<ManageSection> _accountSections(AccountDetails a) => const [];
