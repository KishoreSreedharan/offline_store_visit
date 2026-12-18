import 'package:flutter/services.dart';

abstract interface class NetworkStatus {
  Future<bool> online();
  Stream<bool> get changes;
}

class AndroidNetworkStatus implements NetworkStatus {
  const AndroidNetworkStatus();
  static const _network = MethodChannel('field_visits/network');
  static const _events = EventChannel('field_visits/network_changes');

  @override
  Future<bool> online() async =>
      await _network.invokeMethod<bool>('online') ?? false;

  @override
  Stream<bool> get changes =>
      _events.receiveBroadcastStream().cast<bool>().distinct();
}
