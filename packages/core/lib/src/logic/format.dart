/// "PKR 5,200"
String formatPkr(num amount) => 'PKR ${formatThousands(amount)}';

/// 5200 → "5,200"
String formatThousands(num value) {
  final digits = value.round().abs().toString();
  final buf = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return buf.toString();
}
