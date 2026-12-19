// Plain Dart (no Flutter code): rules for the editable dropdown lists.

/// True when [value] is already in [items], ignoring capital letters.
/// [old] is the item being edited, so it may keep its own name.
bool choiceTaken(List<String> items, String value, {String old = ''}) {
  final wanted = value.trim().toLowerCase();
  return items.any((i) => i != old && i.toLowerCase() == wanted);
}

/// A new list in A to Z order, ignoring capital letters.
List<String> sortedChoices(Iterable<String> items) {
  final list = List<String>.of(items);
  list.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return list;
}

/// CREATE: the list with [value] added.
List<String> addChoice(List<String> items, String value) =>
    sortedChoices([...items, value.trim()]);

/// UPDATE: the list with [old] renamed to [value].
List<String> editChoice(List<String> items, String old, String value) =>
    sortedChoices([for (final i in items) i == old ? value.trim() : i]);

/// DELETE: the list without [value].
List<String> deleteChoice(List<String> items, String value) =>
    sortedChoices(items.where((i) => i != value));
