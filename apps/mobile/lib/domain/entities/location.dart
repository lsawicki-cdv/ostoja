class Location {
  const Location({required this.id, required this.caption});

  final int id;
  final String caption;

  @override
  bool operator ==(Object other) =>
      other is Location && other.id == id && other.caption == caption;

  @override
  int get hashCode => Object.hash(id, caption);
}
