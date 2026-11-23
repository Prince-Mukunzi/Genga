import 'package:drift/drift.dart' hide Column;
import 'package:flutter/cupertino.dart';
import 'package:genga/features/transactions/delete_with_undo.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';

import 'package:genga/shared/widgets/genga_button.dart';
import 'package:intl/intl.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/models/transaction_with_category.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/momo_setup_provider.dart';
import 'package:genga/core/providers/preferences_provider.dart';
import 'package:genga/core/providers/space_provider.dart';
import 'package:genga/core/providers/transactions_provider.dart';
import 'package:genga/core/services/currency_service.dart';
import 'package:genga/core/services/dialed_payments.dart';
import 'package:genga/core/services/analytics_service.dart';
import 'package:genga/core/services/widget_data_service.dart';
import 'package:genga/features/pay/contact_picker.dart';
import 'package:genga/shared/animations/entrance_animation.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/widgets/animated_amount.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_toast.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/core/services/mtn_fee_service.dart';
import 'package:genga/core/services/sms_source.dart';
import 'package:genga/features/people/people_entry_screen.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:genga/shared/brands/account_brand.dart';

import 'widgets/account_picker.dart';
import 'widgets/amount_header.dart';
import 'widgets/category_chips.dart';

import 'package:genga/shared/widgets/amount_text.dart';
import 'package:genga/shared/widgets/morph_card.dart';

import 'widgets/details_card.dart';
import 'widgets/note_sheet.dart';
import 'calc_expression.dart';
import 'widgets/calculator_keypad.dart';
import 'widgets/category_picker.dart';
import 'widgets/recurrence_picker.dart';
import 'widgets/transaction_form_widgets.dart';
import 'widgets/type_switcher.dart';

class AddTransactionScreen extends ConsumerStatefulWidget {
  const AddTransactionScreen({
    super.key,
    this.initialType,
    this.initialAmount,
    this.initialNote,
    this.initialDate,
    this.smsBalance,
    this.smsFee,
    this.smsSource,
    this.editing,
  });

  final TransactionType? initialType;
  final double? initialAmount;
  final String? initialNote;
  final DateTime? initialDate;
  final double? smsBalance;
  final double? smsFee;
  final SmsSource? smsSource;
  final TransactionWithCategory? editing;

  @override
  ConsumerState<AddTransactionScreen> createState() =>
      _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  String get _source => widget.smsSource != null ? 'capture' : 'manual';
  late TransactionType _type;
  String _amountStr = '0';
  Category? _category;
  DateTime _date = DateTime.now();
  String _note = '';
  Recurrence _recurrence = Recurrence.none;
  bool _saving = false;
  bool _calcMode = false;
  final _moreKey = GlobalKey();
  String _expr = '';
  Account? _selectedAccount;
  Account? _toAccount;
  double? _smsBalance;
  double? _smsFee;
  bool _checkingCapture = false;

  double get _amount => double.tryParse(_amountStr) ?? 0;

  /// The currency the amount is typed in, and how many of it make one RWF.
  /// Everything is stored in RWF, so entries are divided by this on save.
  String _entryCurrency = 'RWF';
  double _entryRate = 1;

  double get _amountRwf => _entryRate == 1 ? _amount : _amount / _entryRate;

  bool get _foreign => _entryCurrency != 'RWF';

  String _display(double rwf) => AmountText.plain(
    _foreign ? double.parse((rwf * _entryRate).toStringAsFixed(2)) : rwf,
  );

  // Opened from a genga://add link, this screen is the only route, so
  // popping it would leave a blank app.
  void _close() {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      context.go('/');
    }
  }

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      final txn = e.transaction;
      _type = txn.type;
      final original = txn.originalAmount;
      final typed = txn.currency != 'RWF' && original != null && txn.amount > 0
          ? original
          : txn.amount;
      if (typed != txn.amount) {
        _entryCurrency = txn.currency;
        _entryRate = typed / txn.amount;
      }
      _amountStr = typed == typed.roundToDouble()
          ? typed.toInt().toString()
          : typed.toString();
      _category = e.category;
      _date = txn.date;
      _note = txn.note;
      _selectedAccount = e.account;
      _recurrence = Recurrence.values.firstWhere(
        (r) => r.name == txn.recurrence,
        orElse: () => Recurrence.none,
      );
    } else {
      _type = widget.initialType ?? TransactionType.expense;
      final prefs = ref.read(preferencesProvider);
      if (widget.smsSource == null &&
          prefs.currency != 'RWF' &&
          prefs.currencyRate > 0) {
        _entryCurrency = prefs.currency;
        _entryRate = prefs.currencyRate;
      }
      final amount = widget.initialAmount;
      if (amount != null && amount > 0) {
        _amountStr = amount == amount.roundToDouble()
            ? amount.toInt().toString()
            : amount.toString();
      }
      _note = widget.initialNote ?? '';
      _smsBalance = widget.smsBalance;
      _smsFee = widget.smsFee;
      _date = widget.initialDate ?? _date;
      if (widget.smsSource == SmsSource.momo) {
        ref.read(momoSetupProvider.notifier).markCaptured();
        if ((amount ?? 0) > 0) {
          _checkingCapture = true;
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _skipIfDialed(amount!),
          );
        }
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final toId = widget.editing?.transaction.toAccountId;
    if (toId != null && _toAccount == null) {
      final accounts = ref.read(accountsProvider).valueOrNull ?? [];
      final match = accounts.where((a) => a.id == toId).firstOrNull;
      if (match != null) _toAccount = match;
    }
  }

  @override
  void didUpdateWidget(covariant AddTransactionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialType != null &&
        widget.initialType != oldWidget.initialType) {
      setState(() {
        _type = widget.initialType!;
      });
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(currencyRatesProvider);
    if (_checkingCapture) {
      return const GengaScaffold(child: SizedBox.shrink());
    }
    final accounts = ref.watch(accountsProvider);
    final allAccounts = accounts.valueOrNull ?? [];

    if (widget.smsSource != null && _selectedAccount == null) {
      _selectedAccount = allAccounts.where(_isSmsAccount).firstOrNull;
    }

    final account =
        _selectedAccount ??
        allAccounts.where((a) => a.isPrimary).firstOrNull ??
        allAccounts.firstOrNull;
    final accountBalance = account != null
        ? ref.watch(accountBalanceProvider(account.id))
        : 0.0;
    final toAccountBalance = _toAccount != null
        ? ref.watch(accountBalanceProvider(_toAccount!.id))
        : 0.0;
    final isTransfer = _type == TransactionType.transfer;
    final currency = _entryCurrency;
    final formattedAmount = '$currency ${formatAmountDisplay(_amountStr)}';

    final typeGlow = switch (_type) {
      TransactionType.expense => GengaColors.expense,
      TransactionType.income => GengaColors.income,
      TransactionType.transfer => GengaColors.transfer,
    };

    return GengaScaffold(
      glow: typeGlow,
      intensity: 0.2,
      child: SafeArea(
        child: Column(
          children: [
            // ── Top bar ── (stagger index 0)
            EntranceAnimation.stagger(
              index: 0,
              slideOffset: 12,
              from: EntranceFrom.top,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Row(
                  children: [
                    GengaIconButton(
                      icon: AppIcons.xmark,
                      iconSize: 16,
                      onTap: _close,
                    ),
                    const Spacer(),
                    TypeSwitcher(
                      selected: _type,
                      onChanged: (t) => setState(() {
                        _type = t;
                        _category = null;
                      }),
                      showTransfer: allAccounts.length >= 2,
                    ),
                    const Spacer(),
                    KeyedSubtree(
                      key: _moreKey,
                      child: GengaIconButton(
                        icon: AppIcons.ellipsis,
                        active:
                            _calcMode ||
                            _note.isNotEmpty ||
                            _recurrence != Recurrence.none,
                        onTap: _showDetails,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── Body: transfer vs expense/income ──
            if (isTransfer) ...[
              const SizedBox(height: 12),
              Expanded(
                child: EntranceAnimation.stagger(
                  index: 1,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: _TransferBody(
                      fromAccount: account,
                      toAccount: _toAccount,
                      fromBalance: accountBalance,
                      toBalance: toAccountBalance,
                      amountDisplay: formattedAmount,
                      onFromTap: () => _pickAccount(isTo: false),
                      onToTap: () => _pickAccount(isTo: true),
                    ),
                  ),
                ),
              ),
            ] else ...[
              Expanded(
                child: EntranceAnimation.stagger(
                  index: 1,
                  initialScale: 0.94,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedAmount(
                            displayText: formatAmountDisplay(_amountStr),
                            style: GengaTypography.amountEntry,
                          ),
                          Text(currency, style: GengaTypography.subhead),
                          AnimatedOpacity(
                            duration: GengaSprings.quick,
                            opacity: _amount > 0 ? 1 : 0,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                '${_display(_type == TransactionType.income ? accountBalance + _amountRwf : accountBalance - _amountRwf)} left in ${account?.name ?? 'account'}',
                                style: GengaTypography.footnote,
                              ),
                            ),
                          ),
                          ?_budgetLine(),
                          AnimatedSize(
                            duration: GengaSprings.medium,
                            curve: GengaSprings.smooth,
                            child: _calcMode && _expr.isNotEmpty
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(
                                      spaceExpression(_expr),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GengaTypography.body.copyWith(
                                        color: GengaColors.textSecondary,
                                      ),
                                    ),
                                  )
                                : const SizedBox(width: double.infinity),
                          ),
                          DetailsSummary(
                            date: _date,
                            recurrence: _recurrence,
                            note: _note,
                            tint: typeGlow,
                            onTap: _showDetails,
                          ),
                          if (widget.smsSource != null &&
                              widget.editing == null &&
                              _amount > 0)
                            Pressable(
                              onTap: _saveAsLoan,
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Text(
                                  _type == TransactionType.income
                                      ? 'Borrowed from someone?'
                                      : 'Lent to someone?',
                                  style: GengaTypography.footnote.copyWith(
                                    color: GengaColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              EntranceAnimation.stagger(
                index: 2,
                slideOffset: 10,
                child: QuickCategoryChips(
                  type: _type == TransactionType.income ? 'income' : 'expense',
                  selected: _category,
                  tint: typeGlow,
                  onSelect: (c) => setState(() => _category = c),
                  onMore: _pickCategory,
                ),
              ),
            ],

            // ── Keypad ── hidden when note field is open (keyboard takes its place)
            ...[
              const SizedBox(height: 8),
              EntranceAnimation.stagger(
                index: 4,
                slideOffset: 20,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: CalculatorKeypad(
                    onKeyPressed: _handleKey,
                    calcMode: _calcMode,
                  ),
                ),
              ),
            ],

            // ── Bottom action ── (stagger index 5)
            EntranceAnimation.stagger(
              index: 5,
              slideOffset: 16,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  8,
                  16,
                  8 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: _BottomBar(
                  type: _type,
                  canSave: _amount > 0 && !_saving,
                  saving: _saving,
                  accountName: account?.name ?? 'account',
                  editing: widget.editing != null,
                  onSave: _save,
                  onPay: _handlePay,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _resetForm() {
    setState(() {
      _amountStr = '0';
      _expr = '';
      _category = null;
      _date = DateTime.now();
      _note = '';
      _recurrence = Recurrence.none;
      _toAccount = null;
    });
  }

  void _handleKey(String key) {
    if (!_calcMode) {
      setState(() => _amountStr = handleAmountKey(_amountStr, key));
      return;
    }
    setState(() {
      if (key == '⌫') {
        if (_expr.isNotEmpty) _expr = _expr.substring(0, _expr.length - 1);
      } else if (isCalcOperator(key)) {
        if (_expr.isEmpty) return;
        _expr = isCalcOperator(_expr[_expr.length - 1])
            ? _expr.substring(0, _expr.length - 1) + key
            : _expr + key;
      } else if (key == '.') {
        final segment = _expr.split(RegExp('[+−×÷]')).last;
        if (!segment.contains('.')) {
          _expr = segment.isEmpty ? '${_expr}0.' : '$_expr.';
        }
      } else if (_expr.length < 24) {
        _expr += key;
      }
      final result = evaluateExpression(_expr);
      _amountStr = result == null || result < 0
          ? '0'
          : formatCalcResult(result);
    });
  }

  Future<void> _confirmDelete() async {
    final editing = widget.editing;
    if (editing == null) return;
    final navigator = Navigator.of(context);
    await deleteTransactionWithUndo(context, ref, editing.transaction.id);
    navigator.pop(true);
  }

  void _showDetails() {
    HapticFeedback.selectionClick();
    showMorphCard(
      context: context,
      anchor: _moreKey,
      width: 300,
      height: widget.editing != null ? 328 : 276,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final accounts = ref.read(accountsProvider).valueOrNull ?? [];
          final account =
              _selectedAccount ??
              accounts.where((a) => a.isPrimary).firstOrNull ??
              accounts.firstOrNull;
          final balance = account != null
              ? ref.read(accountBalanceProvider(account.id))
              : 0.0;
          final now = DateTime.now();
          final isToday =
              _date.year == now.year &&
              _date.month == now.month &&
              _date.day == now.day;
          return DetailsCard(
            account: account,
            balanceLabel:
                '${_display(balance)} $_entryCurrency',
            dateLabel: isToday ? 'Today' : DateFormat.MMMd().format(_date),
            repeatLabel: _recurrence.label,
            noteLabel: _note.isEmpty ? 'Add' : _note,
            calcOn: _calcMode,
            onAccount: () async {
              await _pickAccount(isTo: false);
              setSheet(() {});
            },
            onDate: () async {
              await _pickDate();
              setSheet(() {});
            },
            onRepeat: () async {
              await _pickRecurrence();
              setSheet(() {});
            },
            onNote: () async {
              await _toggleNote();
              setSheet(() {});
            },
            onCalc: (v) {
              if (v != _calcMode) _toggleCalc();
              setSheet(() {});
            },
            onDelete:
                widget.editing != null &&
                    (!ref.read(isSharedSpaceProvider) ||
                        ref.read(isSpaceAdminProvider))
                ? () {
                    Navigator.of(ctx).pop();
                    _confirmDelete();
                  }
                : null,
          );
        },
      ),
    );
  }

  void _toggleCalc() {
    HapticFeedback.selectionClick();
    setState(() {
      _calcMode = !_calcMode;
      _expr = _calcMode && _amountStr != '0' ? _amountStr : '';
    });
  }

  Future<void> _pickDate() async {
    await showGengaBottomSheet<void>(
      context: context,
      maxHeightFraction: 0.45,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
            child: Row(
              children: [
                const Spacer(),
                Text(
                  'Date',
                  style: GengaTypography.headline.copyWith(
                    color: GengaColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  child: Text(
                    'Done',
                    style: GengaTypography.callout.copyWith(
                      color: GengaColors.dynamicAccent(context),
                    ),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 200,
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.date,
              initialDateTime: _date,
              maximumDate: DateTime.now(),
              onDateTimeChanged: (d) => setState(() => _date = d),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleNote() async {
    final result = await showNoteSheet(context: context, initial: _note);
    if (result != null && mounted) setState(() => _note = result);
  }

  Future<void> _pickAccount({required bool isTo}) async {
    final accounts = ref.read(accountsProvider).valueOrNull ?? [];
    final current = isTo
        ? _toAccount
        : (_selectedAccount ?? accounts.firstOrNull);
    final exclude = isTo
        ? (_selectedAccount ?? accounts.firstOrNull)?.id
        : null;

    final picked = await showAccountPicker(
      context: context,
      selectedId: current?.id,
      excludeId: exclude,
      title: isTo ? 'Transfer To' : 'Account',
    );
    if (picked != null) {
      setState(() {
        if (isTo) {
          _toAccount = picked;
        } else {
          _selectedAccount = picked;
        }
      });
    }
  }

  Future<void> _pickCategory() async {
    final picked = await showCategoryPicker(
      context: context,
      selectedId: _category?.id,
      transactionType: _type == TransactionType.income ? 'income' : 'expense',
    );
    if (picked != null) setState(() => _category = picked);
  }

  Future<void> _pickRecurrence() async {
    final picked = await showRecurrencePicker(
      context: context,
      current: _recurrence,
    );
    if (picked != null) setState(() => _recurrence = picked);
  }

  String _cleanPhone(String phone) {
    var cleaned = phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (cleaned.startsWith('+250')) {
      cleaned = '0${cleaned.substring(4)}';
    } else if (cleaned.startsWith('250') && cleaned.length == 12) {
      cleaned = '0${cleaned.substring(3)}';
    }
    return cleaned;
  }

  String _generateUssd(PickedRecipient recipient, double amount) {
    final phone = _cleanPhone(recipient.phone);
    final amountStr = amount.toStringAsFixed(0);
    if (recipient.kind == RecipientKind.phone) {
      return '*182*1*1*$phone*$amountStr#';
    } else {
      return '*182*8*1*$phone*$amountStr#';
    }
  }

  Future<void> _dialUssd(String ussd) async {
    final encoded = Uri.encodeComponent(ussd);
    final uri = Uri.parse('tel:$encoded');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _handlePay() async {
    final amount = _amountRwf.roundToDouble();
    if (amount <= 0) return;

    final recipient = await showContactPicker(context);
    if (recipient == null || !mounted) return;

    setState(() => _saving = true);
    HapticFeedback.heavyImpact();

    final allAccounts0 = ref.read(accountsProvider).valueOrNull ?? [];
    final payAccount =
        _selectedAccount ??
        allAccounts0.where((a) => a.isPrimary).firstOrNull ??
        allAccounts0.firstOrNull;
    final brand = brandFor(payAccount?.accountType ?? 'cash');
    final usesMomoCodes = brand.automatedMomoPay || brand.ussdMenu == null;

    final fee = usesMomoCodes && isPhoneRecipient(recipient)
        ? getMtnFee(amount)
        : null;
    final feeAmount = fee?.onNet.toDouble() ?? 0;
    final ussd = usesMomoCodes
        ? _generateUssd(recipient, amount)
        : brand.ussdMenu!;

    try {
      final db = ref.read(databaseProvider);
      final allAccounts = ref.read(accountsProvider).valueOrNull ?? [];
      final account =
          _selectedAccount ??
          allAccounts.where((a) => a.isPrimary).firstOrNull ??
          (allAccounts.isNotEmpty ? allAccounts.first : null);

      if (account != null) {
        final createdBy = ref.read(currentUserNameProvider);
        final entry = TransactionsCompanion.insert(
          amount: amount,
          type: _type,
          categoryId: Value(_category?.id),
          accountId: account.id,
          toAccountId: Value(_toAccount?.id),
          date: _date,
          note: Value(_note.isNotEmpty ? _note : 'Sent to ${recipient.name}'),
          recurrence: Value(_recurrence.name),
          recipientName: Value(recipient.name),
          recipientPhone: Value(recipient.phone),
          momoFee: Value(feeAmount),
          createdBy: Value(createdBy),
          currency: Value(_entryCurrency),
          originalAmount: Value(_foreign ? _amount : null),
          source: Value(_source),
        );

        final id = await db.insertTransaction(entry);
        if (usesMomoCodes) {
          await DialedPayments.remember(
            DialedPayment(
              transactionId: id,
              accountId: account.id,
              amount: amount,
              fee: feeAmount,
              at: DateTime.now(),
            ),
          );
        }
        ref.read(widgetDataServiceProvider).updateWidgetData();
      }
    } catch (_) {
      // DB write may fail; still proceed to dial.
    }

    final analytics = ref.read(analyticsServiceProvider);
    final feeTier = amount < 5000
        ? 'low'
        : amount < 50000
        ? 'medium'
        : 'high';
    analytics.trackEvent('momo_pay_initiated', {'fee_tier': feeTier});
    analytics.incrementTransactionCount();

    await _dialUssd(ussd);

    if (mounted) {
      showGengaToast(
        context,
        usesMomoCodes
            ? 'Payment recorded'
            : 'Recorded. Finish the transfer in the ${brand.name} menu',
        icon: AppIcons.checkmarkCircle,
      );
      _resetForm();
    }

    if (mounted) setState(() => _saving = false);
  }

  /// Shows a native iOS alert asking whether to apply MoMo charges.
  /// Returns the fee amount (0 if user declines or fee is N/A).
  Future<double> _askMomoFee(double amount) async {
    final fee = getMtnFee(amount);
    if (fee == null) return 0;

    final apply = await showGengaConfirm(
      context,
      title: 'Apply MoMo charges?',
      message:
          'Include the MTN MoMo fee of RWF ${fee.onNet} for this transaction?',
      confirmLabel: 'Yes, apply',
      cancelLabel: 'No',
    );

    return apply ? fee.onNet.toDouble() : 0;
  }

  Future<void> _save() async {
    final amount = _amountRwf;
    if (amount <= 0) return;

    // For expenses, ask if MoMo charges should be applied
    double feeAmount = 0;
    if (_type == TransactionType.expense) {
      feeAmount = _smsFee ?? await _askMomoFee(amount);
      if (!mounted) return;
    }
    _smsFee = null;

    setState(() => _saving = true);

    try {
      final db = ref.read(databaseProvider);
      final allAccounts = ref.read(accountsProvider).valueOrNull ?? [];
      if (allAccounts.isEmpty) return;

      final editing = widget.editing;
      if (editing != null) {
        final old = editing.transaction;
        final target =
            _selectedAccount ??
            allAccounts.where((a) => a.id == old.accountId).firstOrNull ??
            allAccounts.first;
        await db.updateTransaction(
          old.copyWith(
            amount: amount,
            type: _type,
            categoryId: Value(_category?.id),
            accountId: target.id,
            toAccountId: Value(_toAccount?.id),
            date: _date,
            note: _note,
            recurrence: _recurrence.name,
            momoFee: feeAmount,
            updatedBy: ref.read(currentUserNameProvider),
            currency: _entryCurrency,
            originalAmount: Value(_foreign ? _amount : null),
          ),
        );
        HapticFeedback.mediumImpact();
        ref.read(widgetDataServiceProvider).updateWidgetData();
        ref.read(analyticsServiceProvider).trackEvent('transaction_edited', {
          'type': _type.name,
        });
        if (mounted) {
          final widgets = ref.read(widgetDataServiceProvider);
          showGengaUndoToast(
            context,
            'Transaction updated',
            onUndo: () async {
              await db.updateTransaction(old);
              widgets.updateWidgetData();
            },
          );
          Navigator.of(context).pop(true);
        }
        return;
      }

      final account =
          _selectedAccount ??
          allAccounts.where((a) => a.isPrimary).firstOrNull ??
          allAccounts.first;

      final balanceBefore = ref.read(accountBalanceProvider(account.id));
      final createdBy = ref.read(currentUserNameProvider);
      final entry = TransactionsCompanion.insert(
        amount: amount,
        type: _type,
        categoryId: Value(_category?.id),
        accountId: account.id,
        toAccountId: Value(_toAccount?.id),
        date: _date,
        note: Value(_note),
        recurrence: Value(_recurrence.name),
        momoFee: Value(feeAmount),
        createdBy: Value(createdBy),
        currency: Value(_entryCurrency),
        originalAmount: Value(_foreign ? _amount : null),
        source: Value(_source),
      );

      final budgetLeft = _budgetLeftAfter(amount);
      final budgetName = _category?.name;
      await db.insertTransaction(entry);
      HapticFeedback.heavyImpact();
      ref.read(widgetDataServiceProvider).updateWidgetData();

      final analytics = ref.read(analyticsServiceProvider);
      analytics.trackEvent('transaction_created', {
        'type': _type.name,
        'category_name': _category?.isDefault == true
            ? _category?.name ?? 'uncategorized'
            : 'custom',
        'has_note': _note.isNotEmpty,
        'recurrence': _recurrence.name,
        'has_momo_fee': feeAmount > 0,
        'account_type': account.accountType,
        'hour_of_day': DateTime.now().hour,
      });
      analytics.incrementTransactionCount();

      if (mounted) {
        showGengaToast(
          context,
          budgetLeft != null && budgetLeft < 0
              ? 'Saved. ${_display(-budgetLeft)} over the $budgetName budget'
              : 'Transaction saved',
          icon: budgetLeft != null && budgetLeft < 0
              ? AppIcons.alertCircle
              : AppIcons.checkmarkCircle,
        );
        _resetForm();
      }

      final change = _type == TransactionType.income
          ? amount
          : -(amount + feeAmount);
      await _checkSmsBalance(
        account,
        balanceBefore + change,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Money from an SMS that went to or came from a friend is a loan, not
  /// spending or income, so it is saved as an IOU instead.
  Future<void> _saveAsLoan() async {
    final saved = await showPeopleEntry(
      context,
      _type == TransactionType.income ? PeopleEntry.borrow : PeopleEntry.lend,
      amount: _amountRwf,
      note: _note,
      accountId: _selectedAccount?.id,
    );
    if (saved != true || !mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  /// A pack bought from the launchpad left its category and note waiting
  /// for this SMS, which is the only place its price shows up.
  Future<void> _fillFromPendingPack(double amount) async {
    final pack = await PendingPacks.claim();
    if (pack == null) return;
    await ref.read(databaseProvider).setShortcutUseAmount(pack.useId, amount);
    final categories = await ref.read(categoriesProvider.future);
    if (!mounted) return;
    _category =
        categories.where((c) => c.id == pack.categoryId).firstOrNull ??
        _category;
    _note = pack.note;
  }

  /// The MoMo SMS shortcut fires for payments Genga dialed too. Those are
  /// already recorded, so only the balance check is worth doing.
  Future<void> _skipIfDialed(double amount) async {
    await PendingPacks.markCaptureSeen();
    final dialed = await DialedPayments.claim(amount);
    if (!mounted) return;
    if (dialed == null) {
      await _fillFromPendingPack(amount);
      if (mounted) setState(() => _checkingCapture = false);
      return;
    }
    final accounts = await ref.read(accountsProvider.future);
    if (!mounted) return;
    final account = accounts.where((a) => a.id == dialed.accountId).firstOrNull;
    if (account != null) {
      await _checkSmsBalance(
        account,
        ref.read(accountBalanceProvider(account.id)),
      );
    }
    if (!mounted) return;
    showGengaToast(
      context,
      'Already recorded when you paid in Genga',
      icon: AppIcons.checkmarkCircle,
    );
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  /// What is left of the chosen category's monthly budget after this amount.
  /// Null when there is no budget to show.
  double? _budgetLeftAfter(double amount) {
    final limit = _category?.budgetLimit ?? 0;
    final id = _category?.id;
    if (_type != TransactionType.expense || limit <= 0 || id == null) {
      return null;
    }
    final spent = ref.read(categorySpentThisMonthProvider)[id] ?? 0;
    return limit - spent - amount;
  }

  Widget? _budgetLine() {
    ref.watch(categorySpentThisMonthProvider);
    final left = _budgetLeftAfter(_amountRwf);
    if (left == null) return null;
    final name = _category!.name;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        left < 0
            ? '${_display(-left)} over the $name budget'
            : '${_display(left)} left in the $name budget',
        style: GengaTypography.footnote.copyWith(
          color: left < 0 ? GengaColors.warning : null,
        ),
      ),
    );
  }

  bool _isSmsAccount(Account a) =>
      brandFor(a.accountType).id == widget.smsSource?.brandId;

  Future<void> _checkSmsBalance(
    Account account,
    double expected,
  ) async {
    final momo = _smsBalance;
    final source = widget.smsSource;
    _smsBalance = null;
    if (momo == null || source == null || !_isSmsAccount(account)) return;
    if (!mounted) return;
    if ((momo - expected).abs() < 1) return;

    final useMomo = await showGengaConfirm(
      context,
      title: "Balance doesn't match",
      message:
          '${source.label} says your balance is '
          '${AmountText.withSymbol(momo, 'RWF')}, '
          'but Genga shows ${AmountText.withSymbol(expected, 'RWF')} for '
          '${account.name}.',
      confirmLabel: 'Use ${source.label} balance',
      cancelLabel: "Keep Genga's",
    );
    if (!useMomo) return;

    final id = await ref
        .read(databaseProvider)
        .logBalanceDifference(
          accountId: account.id,
          difference: momo - expected,
          note: 'Synced with ${source.label}',
        );
    if (id != null && mounted) {
      final db = ref.read(databaseProvider);
      showGengaUndoToast(
        context,
        'Balance synced with ${source.label}',
        onUndo: () => db.deleteTransaction(id),
      );
    }
    ref.read(widgetDataServiceProvider).updateWidgetData();
    HapticFeedback.mediumImpact();
  }
}

/// Two vertically-stacked account cards with a divider arrow in between.
/// Used exclusively in transfer mode.
class _TransferBody extends StatelessWidget {
  final Account? fromAccount;
  final Account? toAccount;
  final double fromBalance;
  final double toBalance;
  final String amountDisplay;
  final VoidCallback onFromTap;
  final VoidCallback onToTap;

  const _TransferBody({
    required this.fromAccount,
    required this.toAccount,
    required this.fromBalance,
    required this.toBalance,
    required this.amountDisplay,
    required this.onFromTap,
    required this.onToTap,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // The two cards in a column
        Column(
          children: [
            Expanded(
              child: TransferAccountCard(
                account: fromAccount,
                balance: fromBalance,
                amountDisplay: amountDisplay,
                fallbackLabel: 'From',
                onAccountTap: onFromTap,
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: TransferAccountCard(
                account: toAccount,
                balance: toBalance,
                amountDisplay: amountDisplay,
                fallbackLabel: 'To',
                dimAmount: true,
                onAccountTap: onToTap,
              ),
            ),
          ],
        ),

        // Floating divider arrow centered on the gap
        const Positioned(
          right: 16,
          top: 0,
          bottom: 0,
          child: Center(child: TransferDividerArrow()),
        ),
      ],
    );
  }
}

class _BottomBar extends StatelessWidget {
  final TransactionType type;
  final bool canSave;
  final bool saving;
  final String accountName;
  final bool editing;
  final VoidCallback onSave;
  final VoidCallback onPay;

  const _BottomBar({
    required this.type,
    required this.canSave,
    required this.saving,
    required this.accountName,
    required this.editing,
    required this.onSave,
    required this.onPay,
  });

  @override
  Widget build(BuildContext context) {
    final isExpense = type == TransactionType.expense && !editing;
    final label = saving
        ? 'Saving...'
        : editing
        ? 'Save changes'
        : 'Save to $accountName';
    if (!isExpense) {
      return GengaButton(label: label, onTap: canSave ? onSave : null);
    }
    final save = Pressable(
      haptic: true,
      onTap: canSave ? onSave : null,
      child: AnimatedOpacity(
        opacity: canSave ? 1 : 0.45,
        duration: GengaSprings.releaseDuration,
        child: SizedBox(
          height: 44,
          width: double.infinity,
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GengaTypography.callout.copyWith(
                color: GengaColors.textPrimary,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
                decorationColor: GengaColors.textSecondary,
                decorationThickness: 1,
              ),
            ),
          ),
        ),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GengaButton(
          label: saving ? 'Processing...' : 'Pay now',
          onTap: canSave ? onPay : null,
        ),
        const SizedBox(height: 2),
        save,
      ],
    );
  }
}
