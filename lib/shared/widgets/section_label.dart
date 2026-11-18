import 'package:flutter/cupertino.dart';
import 'package:genga/app/theme/typography.dart';

/// Small caption above a grouped list or card.
class SectionLabel extends StatelessWidget {
  final String title;
  final EdgeInsetsGeometry padding;

  const SectionLabel(
    this.title, {
    super.key,
    this.padding = const EdgeInsets.fromLTRB(8, 0, 8, 8),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Text(title, style: GengaTypography.footnote),
    );
  }
}
