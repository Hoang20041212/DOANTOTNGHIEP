String formatSocialCount(int value) {
  if (value < 1000) return '$value';
  if (value < 1000000) return _format(value / 1000, 'K');
  return _format(value / 1000000, 'M');
}

String _format(double value, String suffix) {
  final text = value >= 100 || value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1).replaceAll('.', ',');
  return '$text$suffix';
}
