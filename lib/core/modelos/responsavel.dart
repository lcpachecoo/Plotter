/// Pessoa que pode ser escolhida como responsável por uma aplicação
/// (tabela `responsaveis`).
class Responsavel {
  final int? id;
  final String nome;

  const Responsavel({this.id, required this.nome});

  factory Responsavel.fromJson(Map<String, Object?> json) =>
      Responsavel(id: json['id'] as int?, nome: json['nome'] as String);

  /// Linha da tabela `responsaveis` do SQLite.
  Map<String, Object?> toMap() => {'id': id, 'nome': nome};

  factory Responsavel.fromMap(Map<String, Object?> map) =>
      Responsavel.fromJson(map);
}
