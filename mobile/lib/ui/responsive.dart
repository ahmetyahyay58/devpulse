import 'package:flutter/material.dart';

/// Geniş ekran (web sunumu, tablet yatay): en az 900 px. Telefonda düzen değişmez.
bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= 900;

/// Sekme içeriğinin en geniş hali: telefonda dar şerit (420), geniş ekranda iki sütuna yer.
double contentMaxWidth(BuildContext context, {double narrow = 420}) => isWide(context) ? 1100 : narrow;

/// Geniş ekranda çocukları iki sütuna dağıtır (sırayla sol, sağ, sol...); telefonda tek sütun.
/// Sabit yükseklikli ızgara değil: her kart kendi yüksekliğinde kalır, kırpılmaz.
class TwoColumns extends StatelessWidget {
  const TwoColumns({super.key, required this.children, this.gap = 12});
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    if (!isWide(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap), children[i]],
        ],
      );
    }
    Widget column(int start) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = start; i < children.length; i += 2) ...[if (i > start) SizedBox(height: gap), children[i]],
        ],
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [column(0), SizedBox(width: gap + 6), column(1)],
    );
  }
}
