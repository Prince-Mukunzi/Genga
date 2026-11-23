import 'package:drift/drift.dart';
import 'package:genga/core/models/enums.dart';

class Spaces extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  IntColumn get color => integer()();
  TextColumn get iconKey => text()();
  TextColumn get type => text().withDefault(const Constant('personal'))();
  TextColumn get inviteCode => text().withDefault(const Constant(''))();
  BoolColumn get isActive => boolean().withDefault(const Constant(false))();
  TextColumn get remoteId => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class SpaceMembers extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get spaceId => integer().references(Spaces, #id)();
  TextColumn get displayName => text().withLength(min: 1, max: 100)();
  TextColumn get phone => text().withDefault(const Constant(''))();
  TextColumn get role => text().withDefault(const Constant('member'))();
  TextColumn get status => text().withDefault(const Constant('active'))();
  BoolColumn get isCurrentUser =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get joinedAt => dateTime().withDefault(currentDateAndTime)();
}

class SpaceNotifications extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get spaceId => integer().references(Spaces, #id)();
  TextColumn get type => text()();
  TextColumn get title => text()();
  TextColumn get body => text()();
  TextColumn get payload => text().withDefault(const Constant(''))();
  BoolColumn get isRead => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get iconKey => text()();
  IntColumn get color => integer()();
  TextColumn get groupName => text().withDefault(const Constant('Other'))();
  TextColumn get type => text().withDefault(const Constant('expense'))();
  RealColumn get budgetLimit => real().nullable()();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
}

class Accounts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get iconKey => text()();
  IntColumn get color => integer()();
  TextColumn get currency =>
      text().withLength(min: 3, max: 3).withDefault(const Constant('RWF'))();
  TextColumn get accountType => text().withDefault(const Constant('cash'))();
  BoolColumn get isPrimary => boolean().withDefault(const Constant(false))();
  RealColumn get initialBalance => real().withDefault(const Constant(0))();
  IntColumn get spaceId => integer().nullable().references(Spaces, #id)();
  TextColumn get remoteId => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@DataClassName('TransactionEntry')
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  RealColumn get amount => real()();
  IntColumn get type => intEnum<TransactionType>()();
  IntColumn get categoryId =>
      integer().nullable().references(Categories, #id)();
  IntColumn get accountId => integer().references(Accounts, #id)();
  IntColumn get toAccountId => integer().nullable().references(Accounts, #id)();
  DateTimeColumn get date => dateTime()();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get tags => text().withDefault(const Constant(''))();
  TextColumn get recurrence => text().withDefault(const Constant('none'))();
  TextColumn get recipientName => text().withDefault(const Constant(''))();
  TextColumn get recipientPhone => text().withDefault(const Constant(''))();
  RealColumn get momoFee => real().withDefault(const Constant(0))();

  /// [amount] is always RWF so totals add up. These record what was
  /// actually typed when it was entered in another currency.
  TextColumn get currency => text().withDefault(const Constant('RWF'))();
  RealColumn get originalAmount => real().nullable()();
  TextColumn get createdBy => text().withDefault(const Constant(''))();
  TextColumn get updatedBy => text().withDefault(const Constant(''))();
  TextColumn get remoteId => text().nullable()();

  /// How it got in: `manual`, `capture` (from a MoMo message), `recurring`
  /// (a bill marked paid) or `dial` (paid through Genga's USSD).
  TextColumn get source => text().withDefault(const Constant('manual'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Deleted transactions kept for recovery until the retention window ends.
/// The row is stored whole so restoring brings back the same id.
class DeletedTransactions extends Table {
  IntColumn get id => integer()();
  TextColumn get row => text()();
  TextColumn get billPayments => text().withDefault(const Constant('[]'))();
  DateTimeColumn get deletedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class BillPayments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get recurringId => integer()();
  DateTimeColumn get dueDate => dateTime()();
  IntColumn get transactionId => integer().nullable()();
  DateTimeColumn get paidAt => dateTime().withDefault(currentDateAndTime)();
}

class Debts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get personName => text().withLength(min: 1, max: 100)();
  TextColumn get personPhone => text().withDefault(const Constant(''))();
  RealColumn get amount => real()();
  IntColumn get direction => intEnum<DebtDirection>()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get date => dateTime()();
  DateTimeColumn get settledAt => dateTime().nullable()();
  IntColumn get transactionId => integer().nullable()();
  BoolColumn get marked => boolean().withDefault(const Constant(false))();
  IntColumn get markedCategoryId => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class SavingsGroups extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  RealColumn get contribution => real()();
  IntColumn get frequency => intEnum<GroupFrequency>()();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class SavingsGroupMembers extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get groupId => integer()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get phone => text().withDefault(const Constant(''))();
  IntColumn get payoutOrder => integer()();
  BoolColumn get isMe => boolean().withDefault(const Constant(false))();
}

class SavingsGroupPayments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get groupId => integer()();
  IntColumn get memberId => integer()();
  IntColumn get round => integer()();
  DateTimeColumn get paidAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {groupId, memberId, round},
  ];
}

/// A launchpad tile. [code] is a USSD template whose `{amount}`, `{meter}`,
/// `{account}` and `{phone}` placeholders are filled in before dialing.
class Shortcuts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 40)();
  TextColumn get iconKey => text()();
  TextColumn get action => text().withDefault(const Constant('dial'))();
  TextColumn get code => text().withDefault(const Constant(''))();
  TextColumn get amountMode => text().withDefault(const Constant('ask'))();
  RealColumn get fixedAmount => real().nullable()();
  IntColumn get categoryId =>
      integer().nullable().references(Categories, #id)();
  TextColumn get payFrom => text().withDefault(const Constant('momo'))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Each launchpad dial, so a past buy can be repeated with its biller,
/// contact and price already filled in.
class ShortcutUses extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get shortcutId => integer().references(Shortcuts, #id)();
  RealColumn get amount => real().nullable()();
  TextColumn get detail => text().withDefault(const Constant(''))();
  TextColumn get fieldValues => text().withDefault(const Constant('{}'))();
  DateTimeColumn get usedAt => dateTime()();
}

/// Saved meter and utility account numbers, so a bill never needs retyping.
class Billers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get kind => text()();
  TextColumn get name => text().withLength(min: 1, max: 40)();
  TextColumn get number => text()();
}
