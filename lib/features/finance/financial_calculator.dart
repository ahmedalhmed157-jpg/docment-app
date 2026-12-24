/// Where a value came from inside a receipt.
enum FinancialEntryType { item, subtotal, total, tax, discount, change }

class FinancialEntry {
  final String label;
  final String? expression;
  final double value;
  final FinancialEntryType type;

  const FinancialEntry({
    required this.label,
    required this.value,
    required this.type,
    this.expression,
  });
}

/// Result of reading a receipt's numbers. Totals are computed locally; no
/// network request and no `eval` are used.
class FinancialReport {
  final List<FinancialEntry> entries;
  final double itemTotal;
  final double subtotal;
  final double? declaredTotal;
  final double tax;
  final double discount;
  final double? change;
  final String? currency;
  final bool isFinancial;

  const FinancialReport({
    required this.entries,
    required this.itemTotal,
    required this.subtotal,
    required this.declaredTotal,
    required this.tax,
    required this.discount,
    required this.change,
    required this.currency,
    required this.isFinancial,
  });

  static const FinancialReport empty = FinancialReport(
    entries: <FinancialEntry>[],
    itemTotal: 0,
    subtotal: 0,
    declaredTotal: null,
    tax: 0,
    discount: 0,
    change: null,
    currency: null,
    isFinancial: false,
  );

  bool get hasValues =>
      isFinancial && (entries.isNotEmpty || declaredTotal != null);

  double get computedTotal =>
      (itemTotal > 0 ? itemTotal : subtotal) + tax - discount;

  double get total => declaredTotal ?? computedTotal;

  bool get hasDeclaration => declaredTotal != null;

  /// True when the total printed on the receipt matches the arithmetic result.
  bool get matchesDeclaration {
    if (declaredTotal == null) return true;
    if (itemTotal == 0 && subtotal == 0 && tax == 0 && discount == 0) {
      return true;
    }
    return (declaredTotal! - computedTotal).abs() < 0.05;
  }

  double get difference =>
      declaredTotal == null ? 0 : declaredTotal! - computedTotal;
}

/// Reads Arabic and English receipts and applies the four basic operations:
/// addition, subtraction, multiplication and division.
///
/// Supported examples:
/// * `2 × 500` and `3 x 1,500` become multiplication.
/// * `120 + 80` and `500 - 50` are evaluated directly.
/// * `100 / 4` is evaluated with a safe recursive-descent parser.
/// * Arabic-Indic digits (`٢٥٠٠`) and Arabic decimal separators are normalised.
class FinancialCalculator {
  FinancialCalculator._();

  static const List<String> _currencyTokens = <String>[
    'د.ع',
    'دينار',
    'IQD',
    'USD',
    'SAR',
    'AED',
    r'$',
    '€',
    '£',
    'ر.س',
    'ريال',
    'درهم',
  ];

  static final RegExp _datePattern = RegExp(
    r'\d{1,4}[./-]\d{1,2}[./-]\d{1,4}|\d{1,2}:\d{2}',
  );
  // Metadata lines must never be mistaken for item prices. In particular,
  // `رقم الوصل: 1025` used to be counted as an item amount and inflated the
  // computed total by the receipt number itself.
  static final RegExp _ignoredLinePattern = RegExp(
    r'(phone|mobile|tel|invoice|date|time|'
    r'receipt\s*(?:no\.?|number|#)|document\s*(?:no\.?|number|#)|'
    r'(?:no\.?|number)\s*(?:of\s*)?(?:receipt|invoice)|'
    r'هاتف|موبايل|جوال|'
    r'رقم\s*(?:الفاتورة|الفاتوره|فاتورة|الوصل|وصل|الإيصال|إيصال|'
    r'الايصال|ايصال|السند|سند|المستند)|'
    r'(?:الفاتورة|الفاتوره|فاتورة|الوصل|وصل|الإيصال|إيصال|الايصال|'
    r'ايصال|السند|سند|المستند)\s*(?:رقم|no\.?|number|#)|'
    r'تاريخ|الوقت|باركود|barcode)',
    caseSensitive: false,
  );
  static final RegExp _mathCandidate = RegExp(
    r'[-+]?\(?\s*\d[\d.,\s]*(?:(?:\*|/|\+|-)\s*\(?\s*\d[\d.,\s]*)+\)?',
  );
  static final RegExp _quantityPricePattern = RegExp(
    r'(?:الكمية|العدد|qty|quantity)\s*:?\s*(\d+(?:[.,]\d+)?)\s*(?:.*?)(?:السعر|سعر|price|unit)\s*:?\s*(\d+(?:[.,]\d+)?)',
    caseSensitive: false,
  );
  static final RegExp _quantityKeyword = RegExp(
    r'(الكمية|العدد|عدد|القطع|قطع|حبات|حبة|علب|علبة|كراتين|كرتون|qty|quantity|pcs|pieces|pc|units)',
    caseSensitive: false,
  );
  static final RegExp _priceKeyword = RegExp(
    r'(السعر|سعر|price|unit\s*price|price\s*/\s*unit|each|للقطعة|للحبة|للوحدة|@)',
    caseSensitive: false,
  );
  static final RegExp _summaryKeyword = RegExp(
    r'(grand\s*total|total|amount\s*due|sub\s*total|subtotal|tax|vat|discount|change|الإجمالي|الاجمالي|المجموع|مجموع|المبلغ\s*المطلوب|المطلوب|الصافي|الفرعي|ضريبة|ضريبه|ض\.ق\.م|خصم|تخفيض|حسم|الباقي|المتبقي|المتبقّي)',
    caseSensitive: false,
  );
  static final RegExp _multiplicationPattern = RegExp(
    r'(\d+(?:[.,]\d+)?)\s*(?:\*|x|×|✕|✖)\s*(\d+(?:[.,]\d+)?)',
    caseSensitive: false,
  );

  static final RegExp _totalPattern = RegExp(
    r'(grand\s*total|total|amount\s*due|الإجمالي|الاجمالي|المجموع|مجموع|المبلغ\s*المطلوب|المطلوب|الصافي|net\s*amount)',
    caseSensitive: false,
  );
  static final RegExp _subtotalPattern = RegExp(
    r'(sub\s*total|subtotal|المجموع\s*الفرعي)',
    caseSensitive: false,
  );
  static final RegExp _taxPattern = RegExp(
    r'(tax|vat|ضريبة|ضريبه|ض\.ق\.م)',
    caseSensitive: false,
  );
  static final RegExp _discountPattern = RegExp(
    r'(discount|خصم|تخفيض|حسم)',
    caseSensitive: false,
  );
  static final RegExp _changePattern = RegExp(
    r'(change|الباقي|المتبقي|المتبقّي|الباقي\s*له)',
    caseSensitive: false,
  );

  /// Normalises Arabic-Indic digits, decimal separators and maths symbols.
  static String normalize(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        buffer.writeCharCode(0x30 + rune - 0x0660);
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        buffer.writeCharCode(0x30 + rune - 0x06F0);
      } else {
        buffer.writeCharCode(rune);
      }
    }
    var value = buffer.toString().replaceAll('٫', '.').replaceAll('٬', ',');
    value = value
        .replaceAll('−', '-')
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('÷', '/');
    // Turn x/× between digits into a multiplication sign without swallowing
    // the following digit (so 2 x 3 x 4 keeps working).
    value = value.replaceAllMapped(
      RegExp(r'(\d)(\s*[xX×✕✖]\s*)(?=\d)'),
      (match) => '${match[1]}*',
    );
    return value;
  }

  /// Evaluates a pure arithmetic expression such as `2*(500+20)/4`.
  /// Returns null when the expression is malformed or divides by zero.
  static double? evaluate(String expression) {
    final normalised = normalize(expression)
        .replaceAll(RegExp(r'[^0-9.,()+\-*/]'), '');
    if (normalised.trim().isEmpty) return null;
    final parser = _ExpressionParser(normalised);
    final value = parser.parse();
    if (parser.hasError || value.isNaN || value.isInfinite) return null;
    return value;
  }

  static FinancialReport analyze(String text) {
    final normalised = normalize(text);
    if (normalised.trim().isEmpty) return FinancialReport.empty;

    final entries = <FinancialEntry>[];
    final currency = detectCurrency(normalised);
    var itemTotal = 0.0;
    var subtotal = 0.0;
    var tax = 0.0;
    var discount = 0.0;
    double? change;
    double? declaredTotal;
    var hasKeyword = false;

    // Some receipts print the quantity and the unit price on separate lines.
    // Joining a quantity-only line with the next line lets the calculator
    // multiply them instead of adding the price alone.
    final rawLines = normalised
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
    final lines = <String>[];
    for (var index = 0; index < rawLines.length; index++) {
      var line = rawLines[index];
      if (_isQuantityOnlyLine(line) &&
          index + 1 < rawLines.length &&
          !_summaryKeyword.hasMatch(rawLines[index + 1])) {
        line = '$line ${rawLines[index + 1]}';
        index++;
      }
      lines.add(line);
    }

    for (final line in lines) {
      final isSubtotal = _subtotalPattern.hasMatch(line);
      final isTotal = !isSubtotal && _totalPattern.hasMatch(line);
      final isTax = _taxPattern.hasMatch(line);
      final isDiscount = _discountPattern.hasMatch(line);
      final isChange = _changePattern.hasMatch(line);
      final ignoresAmount = _ignoredLinePattern.hasMatch(line);
      final isAmountLine =
          isSubtotal || isTotal || isTax || isDiscount || isChange;

      if (isAmountLine) {
        hasKeyword = true;
      }

      final value = ignoresAmount
          ? null
          : _readValue(line, allowQuantity: !isAmountLine);
      if (value == null) continue;

      final entryType = switch (true) {
        _ when isSubtotal => FinancialEntryType.subtotal,
        _ when isTotal => FinancialEntryType.total,
        _ when isTax => FinancialEntryType.tax,
        _ when isDiscount => FinancialEntryType.discount,
        _ when isChange => FinancialEntryType.change,
        _ when value < 0 => FinancialEntryType.discount,
        _ => FinancialEntryType.item,
      };

      final expression = _expressionFor(line, allowQuantity: !isAmountLine);
      entries.add(
        FinancialEntry(
          label: _labelFor(line),
          value: value.abs(),
          type: entryType,
          expression: expression,
        ),
      );

      switch (entryType) {
        case FinancialEntryType.item:
          itemTotal += value;
          break;
        case FinancialEntryType.subtotal:
          subtotal += value.abs();
          break;
        case FinancialEntryType.total:
          declaredTotal = value.abs();
          break;
        case FinancialEntryType.tax:
          tax += value.abs();
          break;
        case FinancialEntryType.discount:
          discount += value.abs();
          break;
        case FinancialEntryType.change:
          change = value.abs();
          break;
      }
    }

    // Two stray numbers are not enough to call a document a receipt. Require a
    // finance keyword, a currency, or a longer run of independent line items.
    final isFinancial =
        hasKeyword ||
        (currency != null && entries.isNotEmpty) ||
        entries.length >= 3;

    return FinancialReport(
      entries: List<FinancialEntry>.unmodifiable(entries),
      itemTotal: itemTotal,
      subtotal: subtotal,
      declaredTotal: declaredTotal,
      tax: tax,
      discount: discount,
      change: change,
      currency: currency,
      isFinancial: isFinancial,
    );
  }

  static String? detectCurrency(String text) {
    for (final token in _currencyTokens) {
      if (token == r'$') {
        if (text.contains(r'$')) return r'$';
        continue;
      }
      if (token.length <= 2) {
        if (text.contains(token)) return token;
        continue;
      }
      final pattern = RegExp(
        r'(^|[^\w])' + RegExp.escape(token) + r'($|[^\w])',
        caseSensitive: false,
      );
      if (pattern.hasMatch(text)) return token;
    }
    return null;
  }

  static bool _isQuantityOnlyLine(String line) {
    if (!_quantityKeyword.hasMatch(line)) return false;
    if (_priceKeyword.hasMatch(line)) return false;
    if (_summaryKeyword.hasMatch(line)) return false;
    if (!RegExp(r'\d').hasMatch(line)) return false;
    if (RegExp(r'[+*/=]').hasMatch(line)) return false;
    return true;
  }

  static double? _readValue(String line, {bool allowQuantity = true}) {
    if (_datePattern.hasMatch(line)) {
      // Still allow a real total on a line that also mentions a date.
      if (!_totalPattern.hasMatch(line) &&
          !_subtotalPattern.hasMatch(line) &&
          !_taxPattern.hasMatch(line) &&
          !_discountPattern.hasMatch(line)) {
        return null;
      }
    }

    final quantityPrice = _quantityPricePattern.firstMatch(line);
    if (quantityPrice != null) {
      final quantity = _parseNumber(quantityPrice.group(1)!);
      final price = _parseNumber(quantityPrice.group(2)!);
      if (quantity != null && price != null) return quantity * price;
    }

    final equalsIndex = line.indexOf('=');
    if (equalsIndex > 0) {
      final left = evaluate(line.substring(0, equalsIndex));
      if (left != null) return left;
      final right = _parseNumber(line.substring(equalsIndex + 1));
      if (right != null) return right;
    }

    final candidate = _mathCandidate.firstMatch(line);
    if (candidate != null) {
      final evaluated = evaluate(candidate.group(0)!);
      if (evaluated != null) return evaluated;
    }

    final multiplication = _multiplicationPattern.firstMatch(line);
    if (multiplication != null) {
      final left = _parseNumber(multiplication.group(1)!);
      final right = _parseNumber(multiplication.group(2)!);
      if (left != null && right != null) return left * right;
    }

    if (allowQuantity) {
      final product = _quantityProduct(line);
      if (product != null) return product.value;
    }

    final matches = RegExp(r'-?\d[\d.,]*').allMatches(line).toList();
    if (matches.isEmpty) return null;

    for (final match in matches.reversed) {
      final token = match.group(0)!;
      final digits = token.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.length > 9) continue;
      final value = _parseNumber(token);
      if (value != null) return value;
    }
    return null;
  }

  /// Detects `quantity × unit price` even when the receipt does not print an
  /// explicit multiplication sign.
  ///
  /// Examples: `قلم 3 250`, `2 pcs 500`, `العدد 2 السعر 500`,
  /// `قلم 3 250 750` (quantity, unit price, line total).
  static ({double value, String expression})? _quantityProduct(String line) {
    final tokens = _numberTokens(line);
    if (tokens.length < 2) return null;

    final hasMathOperator = RegExp(r'[+*/]').hasMatch(line);
    final quantityMatch = _quantityKeyword.firstMatch(line);
    final priceMatch = _priceKeyword.firstMatch(line);

    if (quantityMatch != null && !hasMathOperator) {
      final quantityToken = _nearestQuantity(tokens, quantityMatch);
      if (quantityToken == null) return null;

      _NumberToken? priceToken;
      if (priceMatch != null) {
        priceToken = _nearestPrice(tokens, priceMatch, quantityToken);
      }
      priceToken ??= _lastOtherToken(tokens, quantityToken);
      if (priceToken == null) return null;

      final quantity = quantityToken.value;
      final price = priceToken.value;
      if (quantity <= 0 || price <= 0) return null;
      return _product(quantity, price);
    }

    if (hasMathOperator) return null;

    // `qty price total` on a single line: trust the printed total when the
    // arithmetic confirms it.
    if (tokens.length >= 3) {
      final triple = _tripleProduct(tokens);
      if (triple != null) return triple;
    }

    // `[item code] qty price`: the last two numbers are the quantity and the
    // unit price. Limit the quantity to a realistic range so price/total pairs
    // such as `500 250` are not multiplied by mistake.
    final quantityToken = tokens[tokens.length - 2];
    final priceToken = tokens[tokens.length - 1];
    if (_looksLikeQuantity(quantityToken) && priceToken.value > 0) {
      return _product(quantityToken.value, priceToken.value);
    }

    return null;
  }

  static ({double value, String expression})? _tripleProduct(
    List<_NumberToken> tokens,
  ) {
    final first = tokens[tokens.length - 3];
    final second = tokens[tokens.length - 2];
    final third = tokens[tokens.length - 1];
    if (first.value <= 0 || second.value <= 0) return null;
    if (!_looksLikeQuantity(first, max: 999)) return null;
    if (!_approximately(first.value * second.value, third.value)) return null;
    return _product(first.value, second.value, printedTotal: third.value);
  }

  static ({double value, String expression}) _product(
    double quantity,
    double price, {
    double? printedTotal,
  }) {
    final low = quantity <= price ? quantity : price;
    final high = quantity <= price ? price : quantity;
    return (
      value: printedTotal ?? quantity * price,
      expression: '${formatMoney(low)} × ${formatMoney(high)}',
    );
  }

  static bool _approximately(double a, double b) {
    final difference = (a - b).abs();
    if (difference < 0.05) return true;
    final largest = a.abs() > b.abs() ? a.abs() : b.abs();
    return largest > 0 && difference / largest < 0.001;
  }

  static List<_NumberToken> _numberTokens(String line) {
    return RegExp(r'-?\d[\d.,]*')
        .allMatches(line)
        .map((match) {
          final value = _parseNumber(match.group(0)!);
          if (value == null) return null;
          return _NumberToken(
            value: value,
            start: match.start,
            end: match.end,
            isInteger: !match.group(0)!.contains('.'),
          );
        })
        .whereType<_NumberToken>()
        .toList(growable: false);
  }

  static bool _looksLikeQuantity(_NumberToken token, {int max = 99}) {
    return token.isInteger &&
        token.value >= 1 &&
        token.value <= max &&
        token.value == token.value.roundToDouble();
  }

  static _NumberToken? _nearestQuantity(
    List<_NumberToken> tokens,
    RegExpMatch keyword,
  ) {
    _NumberToken? best;
    var bestDistance = 1 << 30;
    for (final token in tokens) {
      if (!_looksLikeQuantity(token, max: 999)) continue;
      final distance = _distanceToKeyword(token, keyword);
      if (distance < bestDistance) {
        best = token;
        bestDistance = distance;
      }
    }
    if (best != null) return best;
    return _nearestToken(tokens, keyword);
  }

  static _NumberToken? _nearestPrice(
    List<_NumberToken> tokens,
    RegExpMatch keyword,
    _NumberToken quantity,
  ) {
    _NumberToken? best;
    var bestDistance = 1 << 30;
    for (final token in tokens) {
      if (token.start == quantity.start) continue;
      if (token.value <= 0) continue;
      final distance = _distanceToKeyword(token, keyword);
      if (distance < bestDistance) {
        best = token;
        bestDistance = distance;
      }
    }
    return best ?? _lastOtherToken(tokens, quantity);
  }

  static _NumberToken? _nearestToken(
    List<_NumberToken> tokens,
    RegExpMatch keyword,
  ) {
    _NumberToken? best;
    var bestDistance = 1 << 30;
    for (final token in tokens) {
      final distance = _distanceToKeyword(token, keyword);
      if (distance < bestDistance) {
        best = token;
        bestDistance = distance;
      }
    }
    return best;
  }

  static int _distanceToKeyword(_NumberToken token, RegExpMatch keyword) {
    if (token.end <= keyword.start) return keyword.start - token.end;
    if (token.start >= keyword.end) return token.start - keyword.end;
    return 0;
  }

  static _NumberToken? _lastOtherToken(
    List<_NumberToken> tokens,
    _NumberToken excluded,
  ) {
    for (final token in tokens.reversed) {
      if (token.start != excluded.start && token.value > 0) return token;
    }
    return null;
  }

  static String? _expressionFor(String line, {bool allowQuantity = true}) {
    if (allowQuantity) {
      final quantityProduct = _quantityProduct(line);
      if (quantityProduct != null) return quantityProduct.expression;
    }

    final equalsIndex = line.indexOf('=');
    if (equalsIndex > 0) {
      final left = line.substring(0, equalsIndex).trim();
      final hasOperator = RegExp(r'[+\-*/]').hasMatch(left);
      if (hasOperator) return _prettyExpression(left);
    }
    final candidate = _mathCandidate.firstMatch(line);
    if (candidate != null) {
      final expression = candidate.group(0)!.trim();
      if (RegExp(r'[+\-*/]').hasMatch(expression)) {
        return _prettyExpression(expression);
      }
    }
    final multiplication = _multiplicationPattern.firstMatch(line);
    if (multiplication != null) {
      return '${multiplication.group(1)} × ${multiplication.group(2)}';
    }
    return null;
  }

  static String _prettyExpression(String expression) {
    return expression
        .replaceAll('*', ' × ')
        .replaceAll('/', ' ÷ ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _labelFor(String line) {
    final firstDigit = line.indexOf(RegExp(r'\d'));
    var label = firstDigit > 0 ? line.substring(0, firstDigit) : line;
    label = label
        .replaceAll(RegExp(r'[=:=\-+*/×✕✖$€£]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (label.length > 48) label = '${label.substring(0, 48)}…';
    return label.isEmpty ? line.trim() : label;
  }

  /// Parses a numeric value coming from the model's structured JSON. Accepts
  /// native JSON numbers as well as human strings such as `1,250.50`, `١٢٥٠`
  /// or `500 د.ع`. Anything else is treated as missing rather than guessed.
  static double? parseAmount(Object? value) {
    if (value == null) return null;
    if (value is num) {
      final parsed = value.toDouble();
      return parsed.isFinite ? parsed : null;
    }
    if (value is String) return _parseNumber(value);
    return null;
  }

  static double? _parseNumber(String raw) {
    var value = normalize(raw).replaceAll(RegExp(r'[^0-9.,\-]'), '').trim();
    if (value.isEmpty) return null;
    final negative = value.startsWith('-');
    value = value.replaceAll('-', '');
    if (value.isEmpty) return null;

    if (value.contains('.') && value.contains(',')) {
      value = value.replaceAll(',', '');
    } else if (value.contains(',')) {
      final parts = value.split(',');
      if (parts.length == 2 && parts[1].isNotEmpty && parts[1].length <= 2) {
        value = '${parts[0]}.${parts[1]}';
      } else {
        value = value.replaceAll(',', '');
      }
    }

    final parsed = double.tryParse(value);
    if (parsed == null) return null;
    return negative ? -parsed : parsed;
  }
}

class _NumberToken {
  final double value;
  final int start;
  final int end;
  final bool isInteger;

  const _NumberToken({
    required this.value,
    required this.start,
    required this.end,
    required this.isInteger,
  });
}

class _ExpressionParser {
  _ExpressionParser(this.source);

  final String source;
  int _index = 0;
  bool hasError = false;

  double parse() {
    final value = _expression();
    _skipSpaces();
    if (_index < source.length) hasError = true;
    return value;
  }

  double _expression() {
    var value = _term();
    while (true) {
      _skipSpaces();
      if (_match('+')) {
        value += _term();
      } else if (_match('-')) {
        value -= _term();
      } else {
        break;
      }
    }
    return value;
  }

  double _term() {
    var value = _factor();
    while (true) {
      _skipSpaces();
      if (_match('*')) {
        value *= _factor();
      } else if (_match('/')) {
        final divisor = _factor();
        if (divisor == 0) {
          hasError = true;
          return 0;
        }
        value /= divisor;
      } else {
        break;
      }
    }
    return value;
  }

  double _factor() {
    _skipSpaces();
    if (_match('+')) return _factor();
    if (_match('-')) return -_factor();
    if (_match('(')) {
      final value = _expression();
      _skipSpaces();
      if (!_match(')')) hasError = true;
      return value;
    }
    return _number();
  }

  double _number() {
    _skipSpaces();
    final start = _index;
    while (_index < source.length) {
      final char = source[_index];
      if (RegExp(r'[0-9.,]').hasMatch(char)) {
        _index++;
      } else {
        break;
      }
    }
    if (start == _index) {
      hasError = true;
      return 0;
    }
    final token = source.substring(start, _index);
    final value = FinancialCalculator._parseNumber(token);
    if (value == null) {
      hasError = true;
      return 0;
    }
    return value;
  }

  void _skipSpaces() {
    while (_index < source.length && source[_index].trim().isEmpty) {
      _index++;
    }
  }

  bool _match(String char) {
    if (_index < source.length && source[_index] == char) {
      _index++;
      return true;
    }
    return false;
  }
}

/// Convenience helper used by the UI to keep totals readable (2 decimals max).
String formatMoney(double value) {
  if ((value - value.roundToDouble()).abs() < 0.005) {
    return value.round().toString();
  }
  return value.toStringAsFixed(2);
}
