import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:genga/app/theme/colors.dart';

class GengaSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const GengaSwitch({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return CupertinoSwitch(
      value: value,
      activeTrackColor: GengaColors.offWhite,
      thumbColor: value ? GengaColors.onOffWhite : GengaColors.white,
      onChanged: (v) {
        HapticFeedback.selectionClick();
        onChanged(v);
      },
    );
  }
}
