import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/finarc/finarc_widgets.dart';
import '../data/nfc_card_service.dart';

/// Asks the user to hold a contactless card to the phone. Resolves to the
/// card, or null if they closed the sheet.
Future<TappedCard?> showTapCardSheet(
  BuildContext context,
  NfcCardService service,
) {
  return FinarcBottomSheet.show<TappedCard>(
    context,
    isScrollControlled: true,
    child: _TapCardSheet(service: service),
  );
}

enum _Step { waiting, moved, unreadable, nfcOff }

class _TapCardSheet extends StatefulWidget {
  const _TapCardSheet({required this.service});

  final NfcCardService service;

  @override
  State<_TapCardSheet> createState() => _TapCardSheetState();
}

class _TapCardSheetState extends State<_TapCardSheet>
    with WidgetsBindingObserver {
  _Step _step = _Step.waiting;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(widget.service.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from NFC settings.
    if (state == AppLifecycleState.resumed && _step == _Step.nfcOff) _start();
  }

  Future<void> _start() async {
    final status = await widget.service.status();
    if (!mounted) return;
    if (status != NfcStatus.ready) {
      setState(() => _step = _Step.nfcOff);
      return;
    }
    if (_step == _Step.nfcOff || _step == _Step.unreadable) {
      setState(() => _step = _Step.waiting);
    }

    while (mounted) {
      try {
        final card = await widget.service.scan();
        // Null means this scan was cancelled or replaced by a newer one.
        if (card != null && mounted) Navigator.of(context).pop(card);
        return;
      } on CardTapException catch (e) {
        if (!mounted) return;
        switch (e.failure) {
          case CardTapFailure.moved:
            // Keep listening: the user is most likely still holding the card.
            setState(() => _step = _Step.moved);
          case CardTapFailure.unreadable:
            setState(() => _step = _Step.unreadable);
            return;
          case CardTapFailure.unavailable:
            setState(() => _step = _Step.nfcOff);
            return;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, title, message) = switch (_step) {
      _Step.waiting => (
        Icons.contactless_outlined,
        'Hold your card to the phone',
        'Place it flat against the back, near the top, and keep it still '
            'for a second or two.',
      ),
      _Step.moved => (
        Icons.contactless_outlined,
        'Almost. Hold it still',
        'The card moved before it could be read. Hold it against the back '
            'of the phone again.',
      ),
      _Step.unreadable => (
        Icons.credit_card_off_outlined,
        "Couldn't read this card",
        'It may not be a contactless card. Remove any thick case and try '
            'again, or type the details in.',
      ),
      _Step.nfcOff => (
        Icons.nfc_outlined,
        'NFC is off',
        'Turn on NFC in your phone settings, then come back here.',
      ),
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: theme.colorScheme.primary),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            style: theme.textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            message,
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Use the physical card. Google Pay and other phone wallets show a '
            'different number. No payment is made.',
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          if (_step == _Step.unreadable) ...[
            FinarcPrimaryButton(
              onPressed: _start,
              icon: Icons.refresh_rounded,
              label: 'Try Again',
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          if (_step == _Step.nfcOff) ...[
            FinarcPrimaryButton(
              onPressed: widget.service.openSettings,
              icon: Icons.settings_outlined,
              label: 'Open NFC Settings',
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          FinarcSecondaryButton(
            onPressed: () => Navigator.of(context).pop(),
            label: 'Type It Instead',
          ),
        ],
      ),
    );
  }
}
