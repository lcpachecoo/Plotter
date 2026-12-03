/// Usuário autenticado (Etapa 8), devolvido pela API no login.
///
/// A senha nunca chega ao app depois do login: ela só viaja uma vez, dentro
/// do HTTPS, até a rota `POST /auth/login`.
class Usuario {
  final int id;
  final String nome;
  final String email;

  const Usuario({required this.id, required this.nome, required this.email});

  factory Usuario.fromJson(Map<String, Object?> json) => Usuario(
    id: json['id'] as int,
    nome: json['nome'] as String,
    email: json['email'] as String,
  );

  Map<String, Object?> toJson() => {'id': id, 'nome': nome, 'email': email};
}
