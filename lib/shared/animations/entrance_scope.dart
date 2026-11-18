import 'package:flutter/widgets.dart';

/// Lets every [EntranceAnimation] under a screen play only the first time
/// that screen is shown. Tab screens are rebuilt on every switch, so without
/// this their entrance staggers would replay and make switching feel slow.
class EntranceScope extends StatefulWidget {
  final String id;
  final Widget child;

  const EntranceScope({super.key, required this.id, required this.child});

  static final _played = <String>{};

  static bool shouldSkip(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_EntranceScopeData>()?.skip ??
      false;

  @override
  State<EntranceScope> createState() => _EntranceScopeState();
}

class _EntranceScopeState extends State<EntranceScope> {
  late final bool _skip = !EntranceScope._played.add(widget.id);

  @override
  Widget build(BuildContext context) =>
      _EntranceScopeData(skip: _skip, child: widget.child);
}

class _EntranceScopeData extends InheritedWidget {
  final bool skip;

  const _EntranceScopeData({required this.skip, required super.child});

  @override
  bool updateShouldNotify(_EntranceScopeData oldWidget) =>
      skip != oldWidget.skip;
}
