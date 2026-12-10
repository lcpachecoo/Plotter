import 'package:flutter/material.dart';
import 'package:plotter/app/app_routes.dart';
import 'package:plotter/core/api/plotter_api.dart';
import 'package:plotter/core/ui/app_feedback.dart';
import 'package:plotter/core/ui/app_text_field.dart';
import 'package:plotter/core/ui/app_theme.dart';
import 'package:plotter/core/ui/primary_button.dart';
import 'package:plotter/features/autenticacao/sessao.dart';

/// Criação de conta: nome, e-mail e senha (com confirmação). A conta é criada
/// no servidor (`POST /auth/cadastro`) e já entra, como no login.
class CadastroScreen extends StatefulWidget {
  const CadastroScreen({super.key});

  /// Mesmo mínimo exigido pelo servidor.
  static const int senhaMinima = 8;

  @override
  State<CadastroScreen> createState() => _CadastroScreenState();
}

class _CadastroScreenState extends State<CadastroScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nomeController = TextEditingController();
  final _emailController = TextEditingController();
  final _senhaController = TextEditingController();
  final _confirmacaoController = TextEditingController();
  final _emailFocus = FocusNode();
  final _senhaFocus = FocusNode();
  final _confirmacaoFocus = FocusNode();

  bool _criando = false;
  bool _senhaVisivel = false;

  /// Motivos devolvidos pelo servidor para cada campo (ex.: e-mail repetido).
  Map<String, String> _errosDoServidor = const {};

  @override
  void dispose() {
    _nomeController.dispose();
    _emailController.dispose();
    _senhaController.dispose();
    _confirmacaoController.dispose();
    _emailFocus.dispose();
    _senhaFocus.dispose();
    _confirmacaoFocus.dispose();
    super.dispose();
  }

  Future<void> _criarConta() async {
    if (_criando) return;
    setState(() => _errosDoServidor = const {});
    if (!(_formKey.currentState?.validate() ?? false)) {
      AppFeedback.erro(context, 'Revise os campos destacados para continuar.');
      return;
    }

    setState(() => _criando = true);
    try {
      await SessaoScope.read(context).cadastrar(
        _nomeController.text,
        _emailController.text,
        _senhaController.text,
      );
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _criando = false;
        if (erro is ApiException) _errosDoServidor = erro.campos;
      });
      // Mostra o motivo no campo certo (ex.: "Já existe uma conta...").
      _formKey.currentState?.validate();
      AppFeedback.erro(
        context,
        mensagemDeErro(
          erro,
          'Não foi possível criar a conta. Tente novamente.',
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _criando = false);

    AppFeedback.anunciar(context, 'Conta criada. Abrindo o painel de talhões.');
    // Limpa a pilha: voltar não deve levar de novo ao login nem ao cadastro.
    await Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final isWide = AppBreakpoints.isWide(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Criar conta')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isWide ? 420 : double.infinity,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Preencha seus dados para acessar o Plotter.',
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 24),
                    AppTextField(
                      label: 'Nome',
                      icon: Icons.person_outline,
                      controller: _nomeController,
                      obrigatorio: true,
                      autofillHints: const [AutofillHints.name],
                      onSubmitted: (_) => _emailFocus.requestFocus(),
                      validator: (valor) =>
                          (valor == null || valor.trim().isEmpty)
                          ? 'Informe o seu nome'
                          : _errosDoServidor['nome'],
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'E-mail',
                      icon: Icons.mail_outline,
                      keyboardType: TextInputType.emailAddress,
                      controller: _emailController,
                      focusNode: _emailFocus,
                      obrigatorio: true,
                      autofillHints: const [AutofillHints.email],
                      onSubmitted: (_) => _senhaFocus.requestFocus(),
                      validator: (valor) {
                        if (valor == null || valor.trim().isEmpty) {
                          return 'Informe o seu e-mail';
                        }
                        if (!valor.contains('@')) {
                          return 'E-mail inválido: falta o "@"';
                        }
                        return _errosDoServidor['email'];
                      },
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Senha',
                      ajuda:
                          'Mínimo de ${CadastroScreen.senhaMinima} caracteres',
                      icon: Icons.lock_outline,
                      obscureText: !_senhaVisivel,
                      controller: _senhaController,
                      focusNode: _senhaFocus,
                      obrigatorio: true,
                      autofillHints: const [AutofillHints.newPassword],
                      onSubmitted: (_) => _confirmacaoFocus.requestFocus(),
                      suffix: IconButton(
                        tooltip: _senhaVisivel
                            ? 'Ocultar senha'
                            : 'Mostrar senha',
                        onPressed: () =>
                            setState(() => _senhaVisivel = !_senhaVisivel),
                        icon: Icon(
                          _senhaVisivel
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                      validator: (valor) {
                        if (valor == null || valor.isEmpty) {
                          return 'Crie uma senha';
                        }
                        if (valor.length < CadastroScreen.senhaMinima) {
                          return 'A senha precisa ter pelo menos '
                              '${CadastroScreen.senhaMinima} caracteres';
                        }
                        return _errosDoServidor['senha'];
                      },
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Confirmar senha',
                      icon: Icons.lock_outline,
                      obscureText: !_senhaVisivel,
                      controller: _confirmacaoController,
                      focusNode: _confirmacaoFocus,
                      obrigatorio: true,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _criarConta(),
                      validator: (valor) => valor != _senhaController.text
                          ? 'As senhas não são iguais'
                          : null,
                    ),
                    const SizedBox(height: 28),
                    PrimaryButton(
                      label: 'Criar conta',
                      icon: Icons.person_add_alt_1_outlined,
                      loading: _criando,
                      onPressed: _criarConta,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
