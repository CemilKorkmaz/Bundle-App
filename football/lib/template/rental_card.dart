import 'package:flutter/material.dart';
import 'car_rental_theme.dart';

/// Adapted from CarComponetWidget: the original 12px card, 16px shadow,
/// 4px vertical offset and 12px inset are retained for football content.
class RentalCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  const RentalCard({super.key, required this.child, this.onTap});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      color: FlutterFlowTheme.of(context).primaryBackground,
      boxShadow: const [BoxShadow(blurRadius: 16, color: Color(0x16000000), offset: Offset(0, 4))],
      borderRadius: BorderRadius.circular(12),
    ),
    child: Material(color: Colors.transparent, borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.all(12), child: child))),
  );
}

/// Car Rental HomeWidget's tinted header and 24px lower corner treatment.
class RentalHeader extends StatelessWidget {
  final Widget child;
  const RentalHeader({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF352429) : FlutterFlowTheme.of(context).home,
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24))),
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20), child: child,
  );
}
