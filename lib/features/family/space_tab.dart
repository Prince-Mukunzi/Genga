import 'package:flutter/cupertino.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';

/// The frame every shared-space tab uses: a large title, an optional action
/// beside it, and room at the bottom for the nav pill.
class SpaceTab extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final List<Widget> children;

  const SpaceTab({
    super.key,
    required this.title,
    this.trailing,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return GengaScaffold(
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          MediaQuery.paddingOf(context).top + 20,
          16,
          140,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 0, 18),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GengaTypography.title1,
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}
