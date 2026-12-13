int? parsePaisa(String value) {
  final text = value.trim();
  if (!RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(text)) return null;
  final parts = text.split('.');
  return int.parse(parts[0]) * 100 +
      (parts.length == 1 ? 0 : int.parse(parts[1].padRight(2, '0')));
}

String editMoney(int paisa) =>
    '${paisa ~/ 100}.${(paisa % 100).toString().padLeft(2, '0')}';
