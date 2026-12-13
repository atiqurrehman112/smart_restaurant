abstract class PendingQrStore {
  String? read();
  void write(String reference);
  void clear();
}

class MemoryPendingQrStore implements PendingQrStore {
  String? _value;
  @override
  String? read() => _value;
  @override
  void write(String reference) {
    _value = reference;
  }

  @override
  void clear() {
    _value = null;
  }
}

PendingQrStore createPendingQrStore() => MemoryPendingQrStore();
