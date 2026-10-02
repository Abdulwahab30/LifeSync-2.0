/// Plain data models. Amounts are stored as integer minor units (paisa/cents)
/// so totals never accumulate floating point error.
library;

enum PaymentMethod {
  cash('Cash'),
  debitCard('Debit card'),
  creditCard('Credit card'),
  bankTransfer('Bank transfer'),
  mobileWallet('Mobile wallet'),
  other('Other');

  const PaymentMethod(this.label);
  final String label;

  static PaymentMethod? fromName(String? name) =>
      PaymentMethod.values.where((m) => m.name == name).firstOrNull;
}

class Expense {
  const Expense({
    required this.id,
    required this.amount,
    required this.title,
    required this.categoryId,
    required this.occurredAt,
    required this.hasTime,
    required this.createdAt,
    required this.updatedAt,
    this.notes,
    this.paymentMethod,
    this.recurring = false,
  });

  final String id;

  /// Minor units, always positive.
  final int amount;
  final String title;
  final String categoryId;

  /// Local date (and time when [hasTime]) the money was spent.
  final DateTime occurredAt;
  final bool hasTime;
  final String? notes;
  final PaymentMethod? paymentMethod;
  final bool recurring;
  final DateTime createdAt;
  final DateTime updatedAt;

  Expense copyWith({
    int? amount,
    String? title,
    String? categoryId,
    DateTime? occurredAt,
    bool? hasTime,
    String? Function()? notes,
    PaymentMethod? Function()? paymentMethod,
    bool? recurring,
    DateTime? updatedAt,
  }) =>
      Expense(
        id: id,
        amount: amount ?? this.amount,
        title: title ?? this.title,
        categoryId: categoryId ?? this.categoryId,
        occurredAt: occurredAt ?? this.occurredAt,
        hasTime: hasTime ?? this.hasTime,
        notes: notes != null ? notes() : this.notes,
        paymentMethod: paymentMethod != null ? paymentMethod() : this.paymentMethod,
        recurring: recurring ?? this.recurring,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'amount': amount,
        'title': title,
        'category_id': categoryId,
        'occurred_at': occurredAt.millisecondsSinceEpoch,
        'has_time': hasTime ? 1 : 0,
        'notes': notes,
        'payment_method': paymentMethod?.name,
        'recurring': recurring ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory Expense.fromMap(Map<String, Object?> m) => Expense(
        id: m['id'] as String,
        amount: m['amount'] as int,
        title: m['title'] as String,
        categoryId: m['category_id'] as String,
        occurredAt: DateTime.fromMillisecondsSinceEpoch(m['occurred_at'] as int),
        hasTime: (m['has_time'] as int) == 1,
        notes: m['notes'] as String?,
        paymentMethod: PaymentMethod.fromName(m['payment_method'] as String?),
        recurring: (m['recurring'] as int) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(m['updated_at'] as int),
      );
}

class Category {
  const Category({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    this.position = 0,
  });

  final String id;
  final String name;

  /// Key into the curated icon set in `ui/category_style.dart`.
  final String icon;

  /// ARGB value from the restrained category palette.
  final int color;
  final int position;

  static const otherId = 'other';

  Category copyWith({String? name, String? icon, int? color}) => Category(
        id: id,
        name: name ?? this.name,
        icon: icon ?? this.icon,
        color: color ?? this.color,
        position: position,
      );

  Map<String, Object?> toMap() =>
      {'id': id, 'name': name, 'icon': icon, 'color': color, 'position': position};

  factory Category.fromMap(Map<String, Object?> m) => Category(
        id: m['id'] as String,
        name: m['name'] as String,
        icon: m['icon'] as String,
        color: m['color'] as int,
        position: m['position'] as int? ?? 0,
      );
}

/// Muted, low-chroma palette so categories read as a family, not a rainbow.
const categoryPalette = <int>[
  0xFFD0B47C, // sand
  0xFF8EA3C2, // slate
  0xFFAD95BF, // mauve
  0xFF6FB0AA, // teal
  0xFFC98E9C, // rose
  0xFF8DB596, // sage
  0xFFB3C27A, // olive
  0xFFCB8A74, // clay
  0xFF9C9C92, // stone
];

const defaultCategories = <Category>[
  Category(id: 'food', name: 'Food', icon: 'food', color: 0xFFD0B47C, position: 0),
  Category(id: 'transport', name: 'Transport', icon: 'transport', color: 0xFF8EA3C2, position: 1),
  Category(id: 'shopping', name: 'Shopping', icon: 'shopping', color: 0xFFAD95BF, position: 2),
  Category(id: 'bills', name: 'Bills', icon: 'bills', color: 0xFF6FB0AA, position: 3),
  Category(id: 'entertainment', name: 'Entertainment', icon: 'entertainment', color: 0xFFC98E9C, position: 4),
  Category(id: 'health', name: 'Health', icon: 'health', color: 0xFF8DB596, position: 5),
  Category(id: 'education', name: 'Education', icon: 'education', color: 0xFFB3C27A, position: 6),
  Category(id: 'travel', name: 'Travel', icon: 'travel', color: 0xFFCB8A74, position: 7),
  Category(id: Category.otherId, name: 'Other', icon: 'other', color: 0xFF9C9C92, position: 99),
];

class Currency {
  const Currency(this.code, this.symbol, this.name);
  final String code;
  final String symbol;
  final String name;
}

const currencies = <Currency>[
  Currency('PKR', 'Rs.', 'Pakistani Rupee'),
  Currency('USD', r'$', 'US Dollar'),
  Currency('GBP', '£', 'British Pound'),
  Currency('EUR', '€', 'Euro'),
  Currency('AED', 'AED', 'UAE Dirham'),
  Currency('SAR', 'SAR', 'Saudi Riyal'),
  Currency('INR', '₹', 'Indian Rupee'),
];

Currency currencyFor(String code) =>
    currencies.firstWhere((c) => c.code == code, orElse: () => currencies.first);

enum AppThemeMode { system, light, dark }

const reminderMessages = <String>[
  "Have you recorded today's expenses?",
  'A minute to log today’s spending?',
  'Close the day: add any expenses you missed.',
];

class Settings {
  const Settings({
    this.onboarded = false,
    this.currencyCode = 'PKR',
    this.themeMode = AppThemeMode.dark,
    this.reminderEnabled = true,
    this.reminderHour = 22,
    this.reminderMinute = 0,
    this.reminderDays = const {1, 2, 3, 4, 5, 6, 7},
    this.reminderMessage = "Have you recorded today's expenses?",
  });

  final bool onboarded;
  final String currencyCode;
  final AppThemeMode themeMode;
  final bool reminderEnabled;
  final int reminderHour;
  final int reminderMinute;

  /// ISO weekdays, 1 = Monday … 7 = Sunday (matches [DateTime.weekday]).
  final Set<int> reminderDays;
  final String reminderMessage;

  Currency get currency => currencyFor(currencyCode);

  Settings copyWith({
    bool? onboarded,
    String? currencyCode,
    AppThemeMode? themeMode,
    bool? reminderEnabled,
    int? reminderHour,
    int? reminderMinute,
    Set<int>? reminderDays,
    String? reminderMessage,
  }) =>
      Settings(
        onboarded: onboarded ?? this.onboarded,
        currencyCode: currencyCode ?? this.currencyCode,
        themeMode: themeMode ?? this.themeMode,
        reminderEnabled: reminderEnabled ?? this.reminderEnabled,
        reminderHour: reminderHour ?? this.reminderHour,
        reminderMinute: reminderMinute ?? this.reminderMinute,
        reminderDays: reminderDays ?? this.reminderDays,
        reminderMessage: reminderMessage ?? this.reminderMessage,
      );
}
