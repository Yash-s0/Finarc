import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'cards_providers.dart';

enum NfcStatus { unsupported, disabled, ready }

/// What a tapped card shares with the form. The full number and expiry are
/// dropped in the Android code and never get this far.
class TappedCard {
  const TappedCard({
    required this.first6,
    required this.last4,
    this.network,
    this.isDebit = false,
  });

  final String first6;
  final String last4;

  /// One of [CardNetwork.values], or null when the card's isn't one of them.
  final String? network;
  final bool isDebit;
}

enum CardTapFailure {
  /// The card was moved away before it could be read.
  moved,

  /// Not a payment card, or one that doesn't share its number.
  unreadable,

  /// NFC was switched off, or can't be used right now.
  unavailable,
}

class CardTapException implements Exception {
  const CardTapException(this.failure);

  final CardTapFailure failure;

  @override
  String toString() => 'CardTapException(${failure.name})';
}

/// Reads a contactless card held to the phone (Android only).
class NfcCardService {
  const NfcCardService();

  static const channel = MethodChannel('finarc/nfc_card');

  Future<NfcStatus> status() async {
    try {
      final value = await channel.invokeMethod<String>('status');
      return NfcStatus.values.asNameMap()[value] ?? NfcStatus.unsupported;
    } on MissingPluginException {
      return NfcStatus.unsupported;
    } on PlatformException {
      return NfcStatus.unsupported;
    }
  }

  /// Waits for a card. Returns null if [cancel] was called first.
  Future<TappedCard?> scan() async {
    final Map<String, Object?>? data;
    try {
      data = await channel.invokeMapMethod<String, Object?>('startScan');
    } on PlatformException catch (e) {
      throw CardTapException(
        CardTapFailure.values.asNameMap()[e.code] ?? CardTapFailure.unreadable,
      );
    } on MissingPluginException {
      throw const CardTapException(CardTapFailure.unavailable);
    }
    if (data == null) return null;
    final first6 = data['first6'];
    final last4 = data['last4'];
    if (first6 is! String || last4 is! String) {
      throw const CardTapException(CardTapFailure.unreadable);
    }
    final network = data['network'];
    return TappedCard(
      first6: first6,
      last4: last4,
      network: CardNetwork.values.contains(network) ? network as String : null,
      isDebit: data['isDebit'] == true,
    );
  }

  Future<void> cancel() => _ignoringErrors('stopScan');

  Future<void> openSettings() => _ignoringErrors('openSettings');

  Future<void> _ignoringErrors(String method) async {
    try {
      await channel.invokeMethod<void>(method);
    } on PlatformException {
      // Nothing useful to do: the user can still type the details.
    } on MissingPluginException {
      // Not running on Android.
    }
  }
}

final nfcCardServiceProvider = Provider<NfcCardService>(
  (ref) => const NfcCardService(),
);

final nfcStatusProvider = FutureProvider.autoDispose<NfcStatus>(
  (ref) => ref.watch(nfcCardServiceProvider).status(),
);
