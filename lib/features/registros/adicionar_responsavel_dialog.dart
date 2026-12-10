import 'package:flutter/material.dart';
import 'package:plotter/core/api/plotter_api.dart';
import 'package:plotter/core/dados/plotter_crud.dart';

/// Janela para cadastrar uma pessoa responsável sem sair do formulário de
/// registro. Devolve o nome cadastrado, ou `null` se o usuário cancelar.
class AdicionarResponsavelDialog extends StatefulWidget {
  const AdicionarResponsavelDialog({super.key});

  static Future<String?> abrir(BuildContext context) => showDialog<String>(
    context: context,
    builder: (_) => const AdicionarResponsavelDialog(),
  );

  @override
  State<AdicionarResponsavelDialog> createState() =>
      _AdicionarResponsavelDialogState();
}

class _AdicionarResponsavelDialogState
    extends State<AdicionarResponsavelDialog> {
  final _nomeController = TextEditingController();
  bool _salvando = false;
  String? _erro;

  @override
  void dispose() {
    _nomeController.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    final nome = _nomeController.text.trim();
    if (nome.isEmpty) {
      setState(() => _erro = 'Informe o nome da pessoa');
      return;
    }

    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      final pessoa = await PlotterCrudScope.read(context)
          .inserirResponsavel(nome);
      if (!mounted) return;
      Navigator.of(context).pop(pessoa.nome);
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _salvando = false;
        _erro = mensagemDeErro(
          erro,
          'Não foi possível cadastrar a pessoa. Tente novamente.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Adicionar pessoa'),
      content: TextField(
        controller: _nomeController,
        autofocus: true,
        enabled: !_salvando,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _salvar(),
        decoration: InputDecoration(
          labelText: 'Nome *',
          hintText: 'Ex.: João Operador',
          prefixIcon: const Icon(Icons.person_outline),
          errorText: _erro,
        ),
      ),
      actions: [
        TextButton(
          onPressed: _salvando ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _salvando ? null : _salvar,
          child: Text(_salvando ? 'Salvando…' : 'Salvar'),
        ),
      ],
    );
  }
}
