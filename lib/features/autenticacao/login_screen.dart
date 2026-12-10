import 'package:flutter/material.dart';
import 'package:plotter/app/app_routes.dart';
import 'package:plotter/core/api/plotter_api.dart';
import 'package:plotter/core/ui/app_feedback.dart';
import 'package:plotter/core/ui/app_text_field.dart';
import 'package:plotter/core/ui/app_theme.dart';
import 'package:plotter/core/ui/primary_button.dart';
import 'package:plotter/features/autenticacao/sessao.dart';

/// Tela inicial da aplicação: autenticação do usuário (produtor, gerente
/// ou operador de campo).
///
/// Etapa 8: o login é real. E-mail e senha vão para a [Sessao], que os envia
/// ao servidor (`POST /auth/login`) e guarda o token recebido no cofre seguro
/// do aparelho. Os campos começam vazios: nenhuma credencial fica escrita no
/// código. A senha não é guardada em lugar nenhum depois do login.
///
/// Ao entrar, a tela de login é substituída pela casca principal
/// (`pushReplacementNamed`), de modo que o botão "voltar" não retorne a ela.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _senhaController = TextEditingController();
  final _senhaFocus = FocusNode();

  bool _entrando = false;
  bool _senhaVisivel = false;

  /// Motivo de ter voltado ao login (ex.: sessão expirada), se houver.
  String? _aviso;

  @override
  void initState() {
    super.initState();
    _aviso = SessaoScope.read(context).consumirAviso();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _senhaController.dispose();
    _senhaFocus.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    // O "Enter" do teclado não pode enviar um segundo login enquanto o
    // primeiro ainda está em andamento.
    if (_entrando) return;

    // Validação com mensagem clara em cada campo; se algo falhar, o usuário
    // recebe também um aviso global (visual e por leitor de tela).
    if (!(_formKey.currentState?.validate() ?? false)) {
      AppFeedback.erro(context, 'Revise os campos destacados para continuar.');
      return;
    }

    // Estado de carregamento: o botão vira "Aguarde…" e fica desabilitado,
    // deixando evidente que a ação foi registrada.
    setState(() {
      _entrando = true;
      _aviso = null;
    });
    try {
      await SessaoScope.read(context)
          .entrar(_emailController.text, _senhaController.text);
    } catch (erro) {
      if (!mounted) return;
      setState(() => _entrando = false);
      // A senha digitada é descartada; o e-mail fica para corrigir.
      _senhaController.clear();
      AppFeedback.erro(
        context,
        mensagemDeErro(erro, 'Não foi possível entrar. Tente novamente.'),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _entrando = false);

    // A confirmação do login é anunciada ao leitor de tela; visualmente,
    // a própria chegada ao painel já é o retorno da ação — uma mensagem
    // flutuante aqui encobriria o botão de ação do Dashboard.
    AppFeedback.anunciar(
      context,
      'Acesso liberado. Abrindo o painel de talhões.',
    );
    Navigator.of(context).pushReplacementNamed(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final isWide = AppBreakpoints.isWide(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              // Em telas largas (tablet/desktop) o formulário fica centralizado
              // e limitado em largura para não esticar demais.
              constraints: BoxConstraints(
                maxWidth: isWide ? 420 : double.infinity,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Logo decorativa: sem valor informativo, fica fora da
                    // leitura do leitor de tela.
                    const ExcludeSemantics(
                      child: Icon(
                        Icons.grass_rounded,
                        size: 64,
                        color: AppTheme.primaryGreen,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Semantics(
                      header: true,
                      child: Text(
                        'Plotter',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Gestão de lavoura por talhões',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 32),
                    if (_aviso != null) ...[
                      _AvisoDeSessao(mensagem: _aviso!),
                      const SizedBox(height: 16),
                    ],
                    AppTextField(
                      label: 'E-mail',
                      icon: Icons.mail_outline,
                      keyboardType: TextInputType.emailAddress,
                      controller: _emailController,
                      obrigatorio: true,
                      autofillHints: const [AutofillHints.username],
                      onSubmitted: (_) => _senhaFocus.requestFocus(),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Informe o e-mail cadastrado';
                        }
                        if (!value.contains('@')) {
                          return 'E-mail inválido: falta o "@"';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Senha',
                      icon: Icons.lock_outline,
                      obscureText: !_senhaVisivel,
                      controller: _senhaController,
                      focusNode: _senhaFocus,
                      obrigatorio: true,
                      autofillHints: const [AutofillHints.password],
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _entrar(),
                      // Alternar a visibilidade da senha ajuda quem digita
                      // com luvas ou sob sol forte a conferir o que escreveu.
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
                      // No login a senha só precisa estar preenchida: quem
                      // confere se está certa é o servidor.
                      validator: (value) => (value == null || value.isEmpty)
                          ? 'Informe a senha'
                          : null,
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => AppFeedback.informacao(
                          context,
                          'Peça ao gerente da fazenda para redefinir a sua senha.',
                        ),
                        child: const Text('Esqueci minha senha'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    PrimaryButton(
                      label: 'Entrar',
                      icon: Icons.login,
                      loading: _entrando,
                      dica: 'Acessa o painel de talhões da fazenda',
                      onPressed: _entrar,
                    ),
                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 12),
                    Text(
                      'Ainda não tem conta?',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 8),
                    PrimaryButton(
                      label: 'Criar conta',
                      icon: Icons.person_add_alt_1_outlined,
                      outlined: true,
                      onPressed: _entrando
                          ? null
                          : () =>
                                Navigator.of(context)
                                    .pushNamed(AppRoutes.cadastro),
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

/// Explica por que o usuário voltou ao login (ex.: sessão expirada). Cor,
/// ícone e texto juntos, e anunciado pelo leitor de tela.
class _AvisoDeSessao extends StatelessWidget {
  final String mensagem;

  const _AvisoDeSessao({required this.mensagem});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.pendingOrange.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.lock_clock_outlined,
              color: AppTheme.pendingOrange,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(mensagem)),
          ],
        ),
      ),
    );
  }
}
