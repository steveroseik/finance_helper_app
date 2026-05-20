import 'package:drift/drift.dart';

// Accounts
@DataClassName('AccountEntity')
class Accounts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text()(); // e.g. cash, bank, credit
  TextColumn get currencyCode => text()();
  IntColumn get balanceMinor => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

// Categories
@DataClassName('CategoryEntity')
class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get parentCategoryId => text().nullable()();
  TextColumn get icon => text().nullable()();
  TextColumn get color => text().nullable()();
  IntColumn get budgetLimitMinor => integer().nullable()();
  BoolColumn get isExpense => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

// Merchants
@DataClassName('MerchantEntity')
class Merchants extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get defaultCategoryId => text().nullable().references(Categories, #id)();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

// MerchantAliases (for OCR mapping)
@DataClassName('MerchantAliasEntity')
class MerchantAliases extends Table {
  TextColumn get posName => text()();
  TextColumn get merchantId => text().references(Merchants, #id)();

  @override
  Set<Column> get primaryKey => {posName};
}

// Tags
@DataClassName('TagEntity')
class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  @override
  Set<Column> get primaryKey => {id};
}

// Draft Actions
@DataClassName('DraftActionEntity')
class DraftActions extends Table {
  TextColumn get id => text()();
  TextColumn get sourceType => text()(); // ocr, shortcut, manual
  TextColumn get rawText => text().nullable()();
  TextColumn get normalizedText => text().nullable()();
  TextColumn get rawAttachmentPath => text().nullable()();
  TextColumn get proposedActionType => text()(); // expense, income, transfer
  IntColumn get amountMinor => integer().nullable()();
  TextColumn get currencyCode => text().nullable()();
  TextColumn get merchantOrPerson => text().nullable()();
  DateTimeColumn get transactionDate => dateTime().nullable()();
  TextColumn get accountHint => text().nullable()();
  TextColumn get categoryHint => text().nullable()();
  RealColumn get confidence => real().withDefault(const Constant(1.0))();
  TextColumn get warningsJson => text().nullable()();
  TextColumn get validationErrorsJson => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

// Attachments
@DataClassName('AttachmentEntity')
class Attachments extends Table {
  TextColumn get id => text()();
  TextColumn get localPath => text()();
  TextColumn get mimeType => text()();
  TextColumn get checksum => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

// Ledger Transactions
@DataClassName('LedgerTransactionEntity')
class LedgerTransactions extends Table {
  TextColumn get id => text()();
  TextColumn get type => text()(); // expense, income, transfer, debt_payment
  IntColumn get amountMinor => integer()();
  TextColumn get currencyCode => text()();
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get counterpartyId => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get attachmentGroupId => text().nullable()(); 
  TextColumn get sourceDraftId => text().nullable().references(DraftActions, #id)();
  TextColumn get debtId => text().nullable().references(Debts, #id)();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

// Transaction Tags mapping
@DataClassName('TransactionTagEntity')
class TransactionTags extends Table {
  TextColumn get transactionId => text().references(LedgerTransactions, #id)();
  TextColumn get tagId => text().references(Tags, #id)();

  @override
  Set<Column> get primaryKey => {transactionId, tagId};
}

// Debts
@DataClassName('DebtEntity')
class Debts extends Table {
  TextColumn get id => text()();
  TextColumn get direction => text()(); // owed_to_me, owed_by_me
  TextColumn get personId => text()();
  IntColumn get originalAmountMinor => integer()();
  IntColumn get remainingAmountMinor => integer()();
  TextColumn get currencyCode => text()();
  DateTimeColumn get dueDate => dateTime().nullable()();
  TextColumn get status => text()(); // active, settled
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

// Reminders
@DataClassName('ReminderEntity')
class Reminders extends Table {
  TextColumn get id => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  DateTimeColumn get scheduledFor => dateTime()();
  TextColumn get status => text()();
  TextColumn get notificationPayloadJson => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
