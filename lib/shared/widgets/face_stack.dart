import 'package:flutter/cupertino.dart';
import 'package:genga/shared/widgets/grouped_list.dart';

/// A few overlapping initials avatars, each ringed in [ring] so the overlap
/// reads against whatever sits behind them.
class FaceStack extends StatelessWidget {
  final List<String> names;
  final Color ring;
  final double size;

  const FaceStack({
    super.key,
    required this.names,
    required this.ring,
    this.size = 30,
  });

  @override
  Widget build(BuildContext context) {
    final step = size * 0.68;
    return SizedBox(
      width: names.isEmpty ? size : size + (names.length - 1) * step,
      height: size,
      child: Stack(
        children: [
          for (var i = 0; i < names.length; i++)
            Positioned(
              left: i * step,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: ring, width: 2),
                ),
                child: InitialsAvatar(names[i], size: size - 4),
              ),
            ),
        ],
      ),
    );
  }
}
