import 'package:flutter/cupertino.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';

/// The frame every shared-space screen uses: a back button, a large title
/// and an optional action beside it.
class SpacePage extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final List<Widget> children;

  const SpacePage({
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
          MediaQuery.paddingOf(context).bottom + 32,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 0, 18),
            child: Row(
              children: [
                if (Navigator.of(context).canPop()) ...[
                  GengaIconButton(
                    size: 40,
                    iconSize: 20,
                    fill: GengaColors.surfaceElevated,
                    icon: AppIcons.back,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 12),
                ],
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
