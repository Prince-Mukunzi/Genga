import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/family/family_models.dart';
import 'package:genga/core/family/family_providers.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_text_field.dart';
import 'package:genga/shared/widgets/genga_toast.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

Future<void> showJoinFamilySheet(BuildContext context, {String? code}) {
  return showGengaBottomSheet<void>(
    context: context,
    builder: (_) => _JoinSheet(initial: code),
  );
}

String familyErrorMessage(Object e) {
  if (e is FirebaseException && e.code == 'permission-denied') {
    return 'That code didn\'t work. Check it with whoever invited you.';
  }
  return 'Couldn\'t reach Genga. Check your connection and try again.';
}

class _JoinSheet extends ConsumerStatefulWidget {
  final String? initial;

  const _JoinSheet({this.initial});

  @override
  ConsumerState<_JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends ConsumerState<_JoinSheet> {
  late final _code = TextEditingController(text: widget.initial ?? '');
  final _name = TextEditingController();
  final _phone = TextEditingController();
  FamilyCode? _found;
  ({String name, int color, String iconKey, bool team})? _family;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    ref.read(databaseProvider).currentUserName().then((n) {
      if (mounted && _name.text.isEmpty && n != 'Me') _name.text = n;
    });
    if (widget.initial != null) _lookup();
  }

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final scanned = await Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<FamilyCode>(
        fullscreenDialog: true,
        builder: (_) => const _ScanScreen(),
      ),
    );
    if (scanned == null) return;
    _code.text = scanned.display;
    await _lookup();
  }

  Future<void> _lookup() async {
    final code = FamilyCode.parse(_code.text);
    if (code == null) {
      setState(() => _error = 'A code looks like ABCD-EFGH-JKLM.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final family = await ref.read(familyBackendProvider).lookup(code);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _found = family == null ? null : code;
        _family = family;
        _error = family == null ? 'Nothing uses that code.' : null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = familyErrorMessage(e);
        });
      }
    }
  }

  Future<void> _join() async {
    final code = _found;
    final family = _family;
    final name = _name.text.trim();
    if (code == null || family == null) return;
    if (name.isEmpty) {
      setState(() => _error = 'Add your name so they know who is asking.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final db = ref.read(databaseProvider);
    try {
      final existing = await db.getSpaceByRemoteId(code.familyId);
      if (existing == null) {
        await ref
            .read(familyBackendProvider)
            .requestJoin(code: code, myName: name, myPhone: _phone.text.trim());
        final spaceId = await db.insertSpaceFromInvite(
          SpacesCompanion.insert(
            name: family.name,
            color: family.color,
            iconKey: family.iconKey,
            type: Value(family.team ? 'organization' : 'family'),
            remoteId: Value(code.familyId),
          ),
        );
        await db.setUserNameInSpace(spaceId, name);
        await db.setActiveSpace(spaceId);
      } else {
        await db.setActiveSpace(existing.id);
      }
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      Navigator.of(context).pop();
      showGengaToast(
        context,
        existing == null
            ? 'Asked to join ${family.name}'
            : 'You\'re already in ${family.name}',
        icon: AppIcons.checkmarkCircle,
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = familyErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final family = _family;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SheetTitle(family == null ? 'Join with a code' : family.name),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
              child: Text(
                family == null
                    ? 'Scan the QR code on their phone, or type the code they '
                          'sent you.'
                    : family.team
                    ? 'The owner gets a request and decides whether you join '
                          'as a manager or staff.'
                    : 'They\'ll get a request and decide whether you join as '
                          'an adult or a child.',
                style: GengaTypography.footnote,
              ),
            ),
            if (family == null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: GengaTextField(
                  controller: _code,
                  placeholder: 'ABCD-EFGH-JKLM',
                  textCapitalization: TextCapitalization.characters,
                  onSubmitted: (_) => _lookup(),
                ),
              ),
            ] else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: GengaTextField(
                  controller: _name,
                  placeholder: 'Your name',
                  textCapitalization: TextCapitalization.words,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: GengaTextField(
                  controller: _phone,
                  placeholder: 'MoMo number, so they can send you money',
                  keyboardType: TextInputType.phone,
                ),
              ),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                child: Text(
                  _error!,
                  style: GengaTypography.footnote.copyWith(
                    color: GengaColors.warning,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: family == null
                  ? Column(
                      children: [
                        GengaButton(
                          label: 'Continue',
                          loading: _busy,
                          onTap: _busy ? null : _lookup,
                        ),
                        const SizedBox(height: 10),
                        GengaButton.secondary(
                          label: 'Scan QR code',
                          icon: AppIcons.qrCode,
                          onTap: _busy ? null : _scan,
                        ),
                      ],
                    )
                  : GengaButton(
                      label: 'Ask to join',
                      loading: _busy,
                      onTap: _busy ? null : _join,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanScreen extends StatefulWidget {
  const _ScanScreen();

  @override
  State<_ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<_ScanScreen> {
  var _done = false;

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final b in capture.barcodes) {
      final code = FamilyCode.parse(b.rawValue ?? '');
      if (code != null) {
        _done = true;
        HapticFeedback.mediumImpact();
        Navigator.of(context).pop(code);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return CupertinoPageScaffold(
      backgroundColor: GengaColors.black,
      child: Stack(
        children: [
          Positioned.fill(child: MobileScanner(onDetect: _onDetect)),
          Positioned(
            top: top + 12,
            left: 16,
            child: GengaIconButton(
              size: 40,
              iconSize: 20,
              fill: GengaColors.surfaceElevated,
              icon: AppIcons.xmark,
              onTap: () => Navigator.of(context).pop(),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: MediaQuery.paddingOf(context).bottom + 40,
            child: Text(
              'Point at the QR code on the other phone',
              textAlign: TextAlign.center,
              style: GengaTypography.subhead.copyWith(
                color: GengaColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
