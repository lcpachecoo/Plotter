import 'dart:convert';

/// Lê a data de expiração (campo `exp`) de um token JWT.
///
/// Um JWT tem três partes separadas por ponto: cabeçalho, conteúdo e
/// assinatura. O conteúdo é só codificado em Base64 (não é criptografado),
/// por isso o app consegue lê-lo. A assinatura, porém, só o servidor confere,
/// porque só ele conhece o segredo. O app usa a data apenas para não tentar
/// usar um token vencido; quem decide se o token vale é sempre o servidor.
///
/// Devolve `null` se o token estiver malformado ou não tiver `exp`.
DateTime? expiracaoDoJwt(String token) {
  final partes = token.split('.');
  if (partes.length != 3) return null;
  try {
    final conteudo = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(partes[1]))),
    );
    final exp = conteudo is Map<String, Object?> ? conteudo['exp'] : null;
    if (exp is! int) return null;
    return DateTime.fromMillisecondsSinceEpoch(exp * 1000, isUtc: true);
  } on FormatException {
    return null;
  }
}
