class Favorit {
  const Favorit({required this.id, required this.userId, required this.kosId});
  final int id;
  final int userId;
  final int kosId;

  factory Favorit.fromMap(Map<String, Object?> m) =>
      Favorit(id: m['id'] as int, userId: m['user_id'] as int, kosId: m['kos_id'] as int);
}
