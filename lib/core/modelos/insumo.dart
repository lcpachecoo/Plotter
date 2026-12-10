import 'package:plotter/core/modelos/registro.dart';

/// Insumo do catálogo (tabela `insumos` do servidor), usado nas sugestões do
/// campo "Insumo aplicado". Para os defensivos, o [nome] é o princípio ativo
/// (ex.: "Azoxistrobina").
class Insumo {
  final String nome;
  final TipoInsumo tipo;

  const Insumo({required this.nome, required this.tipo});

  factory Insumo.fromJson(Map<String, Object?> json) => Insumo(
    nome: json['nome'] as String,
    tipo: TipoInsumo.doCodigo(json['tipo'] as String),
  );

  /// Linha da tabela `insumos` do SQLite (cópia local do catálogo).
  Map<String, Object?> toMap() => {'nome': nome, 'tipo': tipo.codigo};

  factory Insumo.fromMap(Map<String, Object?> map) => Insumo.fromJson(map);
}
