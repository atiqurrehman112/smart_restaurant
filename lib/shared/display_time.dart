/// Device-local time, with seconds for rapid service changes but no raw fractions.
String displayTime(DateTime? time) {
  if (time == null) return 'Waiting for server timestamp';
  final local = time.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}  '
      '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
}
