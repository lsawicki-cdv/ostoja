/// A sorted copy: by name ignoring case, then by id; nameless items last.
List<T> sortByShownName<T>(
  List<T> items,
  String? Function(T item) shownName,
  int Function(T item) id,
) => [...items]
  ..sort((a, b) {
    final first = shownName(a)?.toLowerCase();
    final second = shownName(b)?.toLowerCase();
    if ((first == null) != (second == null)) return first == null ? 1 : -1;
    final byName = first == null ? 0 : first.compareTo(second!);
    return byName != 0 ? byName : id(a).compareTo(id(b));
  });
