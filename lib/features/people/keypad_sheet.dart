import 'package:flutter/cupertino.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/features/transactions/widgets/calculator_keypad.dart';
import 'package:genga/features/transactions/widgets/transaction_form_widgets.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/animated_amount.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/pressable.dart';

double parseKeypadAmount(String raw) => double.tryParse(raw) ?? 0;

/// The add-transaction layout for money shared with people: the typed
/// amount, who it involves, the keypad, then one button.
class KeypadSheet extends StatelessWidget {
  final Widget? top;
  final String amount;
  final String caption;
  final VoidCallback? onCaptionTap;
  final Widget middle;
  final ValueChanged<String> onAmountChanged;
  final String buttonLabel;
  final VoidCallback onButton;

  const KeypadSheet({
    super.key,
    this.top,
    required this.amount,
    required this.caption,
    this.onCaptionTap,
    required this.middle,
    required this.onAmountChanged,
    required this.buttonLabel,
    required this.onButton,
  });

  @override
  Widget build(BuildContext context) {
    final captionText = Text(
      caption,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GengaTypography.subhead,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?top,
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: AnimatedAmount(
              displayText: formatAmountDisplay(amount),
              style: GengaTypography.amountFeature,
            ),
          ),
          if (onCaptionTap == null)
            captionText
          else
            Pressable(scale: 0.97, onTap: onCaptionTap!, child: captionText),
          const SizedBox(height: 22),
          middle,
          const SizedBox(height: 18),
          CalculatorKeypad(
            onKeyPressed: (key) =>
                onAmountChanged(handleAmountKey(amount, key)),
          ),
          const SizedBox(height: 10),
          GengaButton(label: buttonLabel, onTap: onButton),
        ],
      ),
    );
  }
}

/// A person under the amount: their face, then a line beneath it.
class PersonFace extends StatelessWidget {
  final String name;
  final String line;
  final Color? lineColor;
  final bool me;
  final bool faded;
  final VoidCallback onTap;

  const PersonFace({
    super.key,
    required this.name,
    required this.line,
    required this.onTap,
    this.lineColor,
    this.me = false,
    this.faded = false,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.92,
      haptic: true,
      onTap: onTap,
      child: SizedBox(
        width: 64,
        child: Opacity(
          opacity: faded ? 0.4 : 1,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InitialsAvatar(me ? 'You' : name, size: 48, highlight: me),
              const SizedBox(height: 6),
              Text(
                me ? 'You' : name.trim().split(RegExp(r'\s+')).first,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GengaTypography.caption1.copyWith(
                  color: GengaColors.textPrimary,
                ),
              ),
              Text(
                line,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GengaTypography.caption1.copyWith(
                  color: lineColor ?? GengaColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The empty circle that adds someone.
class AddFace extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const AddFace({super.key, required this.onTap, this.label = 'Add'});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.92,
      haptic: true,
      onTap: onTap,
      child: SizedBox(
        width: 64,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: GengaColors.surfaceElevated,
              ),
              child: const Center(
                child: AppIcon(
                  AppIcons.add,
                  size: 20,
                  color: GengaColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GengaTypography.caption1,
            ),
          ],
        ),
      ),
    );
  }
}

/// Faces in a centered row that scrolls once it outgrows the sheet.
class FaceRow extends StatelessWidget {
  final List<Widget> children;

  const FaceRow({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}
