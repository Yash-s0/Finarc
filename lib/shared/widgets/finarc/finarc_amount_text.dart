import 'package:flutter/material.dart';

/// A money amount on one line. When space is tight it gets smaller; plain
/// [Text] would break the number in the middle or cut digits off.
class FinarcAmountText extends StatelessWidget {
  const FinarcAmountText(
    this.amount, {
    super.key,
    this.style,
    this.alignment = AlignmentDirectional.centerStart,
  });

  final String amount;
  final TextStyle? style;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(amount, maxLines: 1, style: style),
    );
  }
}
