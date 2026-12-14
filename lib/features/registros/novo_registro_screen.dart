import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:plotter/core/api/plotter_api.dart';
import 'package:plotter/core/dados/plotter_crud.dart';
import 'package:plotter/core/modelos/registro.dart';
import 'package:plotter/core/modelos/talhao.dart';
import 'package:plotter/core/texto.dart';
import 'package:plotter/core/ui/app_feedback.dart';
import 'package:plotter/core/ui/app_text_field.dart';
import 'package:plotter/core/ui/app_theme.dart';
import 'package:plotter/core/ui/primary_button.dart';
import 'package:plotter/features/clima/clima_repositorio.dart';
import 'package:plotter/features/clima/previsao_tempo_card.dart';
import 'package:plotter/features/registros/adicionar_responsavel_dialog.dart';

/// Formulário para lançar (ou editar) uma aplicação de insumo em um talhão.
///
/// - Com [talhao], o registro já nasce vinculado a ele (aberto pelo detalhe
///   do talhão).
/// - Com [registro], o formulário é pré-preenchido e salvar atualiza o
///   registro existente.
/// - Sem nenhum dos dois (aberto pelo Histórico), o usuário escolhe o talhão.
///
/// O campo "Insumo aplicado" sugere, enquanto o usuário digita, os insumos do
/// catálogo do tipo escolhido. A dose aceita só números e vírgula e é
/// sempre em mL/ha. O responsável é escolhido entre as pessoas
/// cadastradas, com a opção "Adicionar pessoa" no fim da lista.
///
/// Para datas de hoje em diante, mostra a previsão do tempo do dia escolhido
/// (Etapa 6) no local onde o usuário está.
///
/// Ao salvar, o registro é gravado e a tela devolve `true` para a tela
/// anterior, que exibe a confirmação.
class NovoRegistroScreen extends StatefulWidget {
  final Talhao? talhao;
  final Registro? registro;

  const NovoRegistroScreen({super.key, this.talhao, this.registro});

  /// Única unidade da dose.
  static const String unidadeDose = 'mL/ha';

  @override
  State<NovoRegistroScreen> createState() => _NovoRegistroScreenState();
}

/// Valor especial da lista de responsáveis que abre "Adicionar pessoa".
const _adicionarPessoa = '__adicionar_pessoa__';

class _NovoRegistroScreenState extends State<NovoRegistroScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _insumoController = TextEditingController(
    text: widget.registro?.insumo ?? '',
  );
  late final _doseController = TextEditingController(
    text: doseEmMl(widget.registro?.quantidade ?? '') ?? '',
  );
  late final _observacoesController = TextEditingController(
    text: widget.registro?.observacoes ?? '',
  );

  final _insumoFocus = FocusNode();
  final _doseFocus = FocusNode();
  final _observacoesFocus = FocusNode();

  late TipoInsumo? _tipo = widget.registro?.tipo;

  late String? _responsavel = (widget.registro?.responsavel ?? '').isEmpty
      ? null
      : widget.registro!.responsavel;
  late DateTime? _data = widget.registro?.data;
  late int? _talhaoId = widget.talhao?.id ?? widget.registro?.talhaoId;
  bool _salvando = false;
  bool _alterado = false;

  /// Conta as vezes que "Adicionar pessoa" foi aberto. Faz parte da chave
  /// da lista de responsáveis: ao cancelar a janela, a lista é refeita e
  /// volta a mostrar quem estava escolhido.
  int _aberturasAdicionarPessoa = 0;

  bool get _isEdicao => widget.registro != null;

  /// Dose antiga em unidade desconhecida (ex.: "2 sc/ha"), que não dá para
  /// converter em mL/ha: aparece como referência para o usuário redigitar.
  late final String? _doseAnterior = () {
    final quantidade = widget.registro?.quantidade ?? '';
    return quantidade.isNotEmpty && doseEmMl(quantidade) == null
        ? quantidade
        : null;
  }();

  /// A previsão do tempo só interessa para aplicações de hoje em diante.
  bool get _mostrarPrevisao {
    final data = _data;
    return data != null &&
        !DateUtils.dateOnly(data).isBefore(DateUtils.dateOnly(DateTime.now()));
  }

  @override
  void dispose() {
    _insumoController.dispose();
    _doseController.dispose();
    _observacoesController.dispose();
    _insumoFocus.dispose();
    _doseFocus.dispose();
    _observacoesFocus.dispose();
    super.dispose();
  }

  void _marcarAlterado([Object? _]) {
    if (!_alterado) setState(() => _alterado = true);
  }

  /// Sugestões do campo "Insumo aplicado": os insumos do tipo escolhido que
  /// contêm o texto digitado (sem diferenciar maiúsculas nem acentos).
  Iterable<String> _sugestoes(String digitado) {
    final tipo = _tipo;
    if (tipo == null) return const [];
    return filtrarOpcoes(
      PlotterCrudScope.read(context).insumosDoTipo(tipo).map((i) => i.nome),
      digitado,
    );
  }

  Future<void> _escolherResponsavel(String? valor) async {
    if (valor == null) return;
    if (valor != _adicionarPessoa) {
      setState(() {
        _responsavel = valor;
        _alterado = true;
      });
      return;
    }
    final nome = await AdicionarResponsavelDialog.abrir(context);
    if (!mounted) return;
    // Cancelou: a lista volta a mostrar quem estava escolhido antes.
    setState(() {
      if (nome != null) _responsavel = nome;
      _aberturasAdicionarPessoa++;
      _alterado = true;
    });
    if (nome != null) AppFeedback.sucesso(context, '$nome cadastrado(a).');
  }

  Future<void> _salvar() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      AppFeedback.erro(context, 'Preencha os campos obrigatórios destacados.');
      return;
    }

    final crud = PlotterCrudScope.read(context);
    final registro = Registro(
      id: widget.registro?.id,
      talhaoId: _talhaoId!,
      insumo: _insumoController.text.trim(),
      tipo: _tipo!,
      data: _data!,
      quantidade: '${_doseController.text} ${NovoRegistroScreen.unidadeDose}',
      responsavel: _responsavel!,
      observacoes: _observacoesController.text.trim(),
    );

    setState(() => _salvando = true);
    try {
      if (_isEdicao) {
        await crud.atualizarRegistro(registro);
      } else {
        await crud.inserirRegistro(registro);
      }
    } catch (erro) {
      if (!mounted) return;
      setState(() => _salvando = false);
      AppFeedback.erro(
        context,
        mensagemDeErro(
          erro,
          'Não foi possível salvar o registro. Tente novamente.',
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _salvando = false);

    Navigator.of(context).pop(true);
  }

  Future<void> _aoTentarVoltar(bool didPop, Object? resultado) async {
    if (didPop) return;

    final descartar = await AppFeedback.confirmar(
      context,
      titulo: _isEdicao ? 'Descartar alterações?' : 'Descartar registro?',
      mensagem: _isEdicao
          ? 'As alterações feitas neste registro não serão salvas.'
          : 'A aplicação que você começou a lançar não será salva.',
      confirmarLabel: 'Descartar',
      cancelarLabel: 'Continuar editando',
      destrutivo: true,
    );

    if (!mounted || !descartar) return;
    Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final isWide = AppBreakpoints.isWide(context);
    final crud = PlotterCrudScope.of(context);
    final talhoes = crud.talhoes;

    // Pessoas da lista. Um nome antigo, de antes do cadastro de pessoas,
    // continua aparecendo para não sumir ao editar o registro.
    final nomes = crud.responsaveis.map((p) => p.nome).toList();
    final responsavel = _responsavel;
    if (responsavel != null && !nomes.contains(responsavel)) {
      nomes.add(responsavel);
    }

    return PopScope(
      canPop: !_alterado && !_salvando,
      onPopInvokedWithResult: _aoTentarVoltar,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEdicao ? 'Editar Registro' : 'Novo Registro'),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isWide ? 560 : double.infinity,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.talhao != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Card(
                            color: AppTheme.lightGreen.withValues(alpha: 0.18),
                            child: ListTile(
                              leading: const Icon(Icons.crop_square),
                              title: Text(widget.talhao!.nome),
                              subtitle: Text(
                                '${widget.talhao!.cultura} · '
                                '${widget.talhao!.areaHa.toStringAsFixed(1)} ha',
                              ),
                            ),
                          ),
                        )
                      else ...[
                        // Aberto pelo Histórico (ou em uma edição), o
                        // registro precisa de um talhão escolhido aqui.
                        DropdownButtonFormField<int>(
                          initialValue: talhoes.any((t) => t.id == _talhaoId)
                              ? _talhaoId
                              : null,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Talhão *',
                            prefixIcon: Icon(Icons.crop_square),
                          ),
                          itemHeight: 56,
                          items: talhoes
                              .map(
                                (t) => DropdownMenuItem(
                                  value: t.id,
                                  child: Text(
                                    t.nome,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          validator: (v) => v == null
                              ? (talhoes.isEmpty
                                    ? 'Cadastre um talhão antes de lançar registros'
                                    : 'Escolha o talhão da aplicação')
                              : null,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() {
                              _talhaoId = value;
                              _alterado = true;
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                      ],
                      DropdownButtonFormField<TipoInsumo>(
                        initialValue: _tipo,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Tipo de insumo *',
                          prefixIcon: Icon(Icons.category_outlined),
                        ),
                        // Itens altos facilitam a seleção com o dedo.
                        itemHeight: 56,
                        menuMaxHeight: 420,
                        items: TipoInsumo.values
                            .map(
                              (t) => DropdownMenuItem(
                                value: t,
                                child: Text(t.label),
                              ),
                            )
                            .toList(),
                        validator: (v) =>
                            v == null ? 'Escolha o tipo de insumo' : null,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() {
                            _tipo = value;
                            _alterado = true;
                          });
                          AppFeedback.anunciar(
                            context,
                            'Tipo de insumo ${value.label} selecionado.',
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      // Sugestões do catálogo enquanto digita. Também aceita
                      // um produto que não está na lista.
                      Autocomplete<String>(
                        textEditingController: _insumoController,
                        focusNode: _insumoFocus,
                        optionsBuilder: (valor) => _sugestoes(valor.text),
                        onSelected: (_) {
                          _marcarAlterado();
                          _doseFocus.requestFocus();
                        },
                        fieldViewBuilder: (context, controller, focus, _) =>
                            AppTextField(
                              label: 'Insumo aplicado',
                              hint: _tipo == null
                                  ? 'Escolha o tipo primeiro'
                                  : 'Digite para ver as opções',
                              ajuda: 'Escolha da lista ou digite outro produto',
                              icon: Icons.science_outlined,
                              controller: controller,
                              focusNode: focus,
                              obrigatorio: true,
                              onChanged: _marcarAlterado,
                              onSubmitted: (_) => _doseFocus.requestFocus(),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Informe o produto aplicado'
                                  : null,
                            ),
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: 'Dose (mL/ha)',
                        hint: 'Ex.: 500',
                        ajuda: _doseAnterior == null
                            ? 'Em mililitros por hectare. Só números e vírgula'
                            : 'Dose anterior: $_doseAnterior. Informe em mL/ha',
                        icon: Icons.straighten,
                        controller: _doseController,
                        focusNode: _doseFocus,
                        obrigatorio: true,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [FormatadorDeDose()],
                        suffix: const SufixoUnidade(
                          NovoRegistroScreen.unidadeDose,
                        ),
                        onChanged: _marcarAlterado,
                        onSubmitted: (_) => _observacoesFocus.requestFocus(),
                        validator: validarDose,
                      ),
                      const SizedBox(height: 16),
                      _CampoData(
                        data: _data,
                        onChanged: (novaData) => setState(() {
                          _data = novaData;
                          _alterado = true;
                        }),
                      ),
                      // Etapa 6: previsão do tempo para a data escolhida.
                      if (ClimaScope.of(context).disponivel &&
                          _mostrarPrevisao) ...[
                        const SizedBox(height: 12),
                        PrevisaoDoDiaCard(data: _data!),
                      ],
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        // A chave muda quando uma pessoa é adicionada, para
                        // o campo mostrar a pessoa recém-escolhida.
                        key: ValueKey(
                          'responsavel-$_responsavel-$_aberturasAdicionarPessoa',
                        ),
                        initialValue: _responsavel,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Responsável *',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        hint: Text(
                          nomes.isEmpty
                              ? 'Nenhuma pessoa cadastrada'
                              : 'Escolha a pessoa',
                        ),
                        itemHeight: 56,
                        menuMaxHeight: 420,
                        items: [
                          for (final nome in nomes)
                            DropdownMenuItem(value: nome, child: Text(nome)),
                          const DropdownMenuItem(
                            value: _adicionarPessoa,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.person_add_alt_1_outlined,
                                  color: AppTheme.primaryGreen,
                                ),
                                SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'Adicionar pessoa',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppTheme.primaryGreen,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        validator: (v) =>
                            (_responsavel == null || v == _adicionarPessoa)
                            ? (nomes.isEmpty
                                  ? 'Cadastre a pessoa em "Adicionar pessoa"'
                                  : 'Escolha o responsável')
                            : null,
                        onChanged: _escolherResponsavel,
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: 'Observações',
                        ajuda: 'Opcional. Ex.: condições do tempo, equipamento',
                        icon: Icons.notes_outlined,
                        maxLines: 3,
                        controller: _observacoesController,
                        focusNode: _observacoesFocus,
                        textInputAction: TextInputAction.newline,
                        keyboardType: TextInputType.multiline,
                        onChanged: _marcarAlterado,
                      ),
                      const SizedBox(height: 28),
                      PrimaryButton(
                        label: _isEdicao
                            ? 'Salvar alterações'
                            : 'Salvar registro',
                        icon: Icons.save_outlined,
                        loading: _salvando,
                        onPressed: _salvar,
                      ),
                      const SizedBox(height: 12),
                      PrimaryButton(
                        label: 'Cancelar',
                        icon: Icons.close,
                        outlined: true,
                        onPressed: _salvando
                            ? null
                            : () => Navigator.of(context).maybePop(false),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Deixa digitar só números e uma vírgula na dose. O ponto, que alguns
/// teclados numéricos mostram no lugar da vírgula, vira vírgula.
class FormatadorDeDose extends TextInputFormatter {
  static final _formato = RegExp(r'^\d*,?\d*$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue antigo,
    TextEditingValue novo,
  ) {
    final texto = novo.text.replaceAll('.', ',');
    if (!_formato.hasMatch(texto)) return antigo;
    return novo.copyWith(text: texto);
  }
}

/// Validação da dose: obrigatória e maior que zero ("0,5", "180", "1,25").
String? validarDose(String? valor) {
  final texto = valor?.trim() ?? '';
  if (texto.isEmpty) return 'Informe a dose';
  final numero = double.tryParse(texto.replaceAll(',', '.'));
  if (numero == null) return 'Dose inválida';
  if (numero <= 0) return 'A dose deve ser maior que zero';
  return null;
}

/// Dose gravada convertida para mL/ha, no formato do campo ("0,5 L/ha" →
/// "500"; "250 mL/ha" → "250"; "12" → "12"). Unidades de massa usam a
/// conversão direta 1 kg = 1 L ("180 kg/ha" → "180000"). Devolve `null`
/// para unidades desconhecidas.
String? doseEmMl(String quantidade) {
  const fatores = {
    'ml/ha': 1.0,
    'l/ha': 1000.0,
    'g/ha': 1.0,
    'kg/ha': 1000.0,
    't/ha': 1000000.0,
  };
  final (:dose, :unidade) = separarDose(quantidade);
  if (dose.isEmpty) return quantidade.trim().isEmpty ? '' : null;
  final fator = unidade == null ? 1.0 : fatores[unidade.toLowerCase()];
  final valor = double.tryParse(dose.replaceAll(',', '.'));
  if (fator == null || valor == null) return null;
  final ml = (valor * fator * 100).round() / 100;
  final texto = ml == ml.roundToDouble()
      ? ml.round().toString()
      : ml.toString();
  return texto.replaceAll('.', ',');
}

/// Separa a quantidade gravada em dose e unidade: "0,5 L/ha" → ("0,5",
/// "L/ha"). Registros antigos com ponto ("0.5 L/ha") passam a usar vírgula.
/// Sem número no começo, a dose fica vazia para o usuário preencher.
({String dose, String? unidade}) separarDose(String quantidade) {
  final partes = RegExp(r'^\s*([\d.,]+)\s*(.*)$').firstMatch(quantidade);
  if (partes == null) return (dose: '', unidade: null);
  final unidade = partes.group(2)!.trim();
  return (
    dose: partes.group(1)!.replaceAll('.', ','),
    unidade: unidade.isEmpty ? null : unidade,
  );
}

/// Campo de data construído sobre `FormField`, para que participe da
/// validação do formulário como qualquer outro campo — inclusive exibindo
/// mensagem de erro e sendo anunciado por leitores de tela.
///
/// Datas futuras são permitidas: um registro com data futura é uma
/// aplicação agendada.
class _CampoData extends StatelessWidget {
  final DateTime? data;
  final ValueChanged<DateTime> onChanged;

  const _CampoData({required this.data, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return FormField<DateTime>(
      initialValue: data,
      validator: (_) => data == null ? 'Escolha a data da aplicação' : null,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      builder: (campo) {
        final texto = data == null
            ? 'Toque para escolher'
            : formatarData(data!);
        final hoje = DateTime.now();

        return Semantics(
          button: true,
          label: 'Data da aplicação, campo obrigatório',
          value: data == null ? 'Nenhuma data escolhida' : texto,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              // Ao editar um registro antigo, o intervalo se estende até a
              // data dele (o seletor exige que a data inicial caiba nele).
              var inicio = DateTime(hoje.year - 1);
              var fim = DateTime(hoje.year + 1, 12, 31);
              if (data != null && data!.isBefore(inicio)) inicio = data!;
              if (data != null && data!.isAfter(fim)) fim = data!;

              final escolhida = await showDatePicker(
                context: context,
                initialDate: data ?? hoje,
                firstDate: inicio,
                lastDate: fim,
                helpText: 'Data da aplicação',
                cancelText: 'Cancelar',
                confirmText: 'Confirmar',
              );
              if (escolhida == null) return;
              onChanged(escolhida);
              campo.didChange(escolhida);
            },
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: 'Data da aplicação *',
                helperText: 'Datas futuras ficam na aba "Agendadas"',
                prefixIcon: const Icon(Icons.calendar_today_outlined),
                errorText: campo.errorText,
              ),
              child: Text(
                texto,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: data == null
                      ? AppTheme.textSecondary
                      : AppTheme.textPrimary,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
