import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/core/dados/database_helper.dart';
import 'package:plotter/core/modelos/registro.dart';
import 'package:plotter/core/texto.dart';
import 'package:plotter/features/registros/novo_registro_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Testes de unidade das regras do formulário de registro: dose, tipos de
/// insumo e a migração do banco do aparelho para a versão 2.
void main() {
  group('dose', () {
    TextEditingValue digitar(String antes, String depois) =>
        FormatadorDeDose().formatEditUpdate(
          TextEditingValue(text: antes),
          TextEditingValue(text: depois),
        );

    test('aceita só números e uma vírgula; o ponto vira vírgula', () {
      expect(digitar('', '12').text, '12');
      expect(digitar('0', '0.').text, '0,');
      expect(digitar('0,5', '0,5a').text, '0,5', reason: 'letra recusada');
      expect(digitar('0,5', '0,5,').text, '0,5', reason: 'segunda vírgula');
      expect(digitar('', '-1').text, '', reason: 'sinal recusado');
    });

    test('validação exige um número maior que zero', () {
      expect(validarDose(''), 'Informe a dose');
      expect(validarDose(','), 'Dose inválida');
      expect(validarDose('0'), 'A dose deve ser maior que zero');
      expect(validarDose('0,5'), isNull);
      expect(validarDose('180'), isNull);
    });

    test('dose antiga vira mL/ha quando dá para converter', () {
      expect(doseEmMl('0,5 L/ha'), '500');
      expect(doseEmMl('1.25 L/ha'), '1250');
      expect(doseEmMl('250 mL/ha'), '250');
      expect(doseEmMl('12'), '12');
      expect(doseEmMl(''), '');
      expect(doseEmMl('180 kg/ha'), '180000', reason: '1 kg = 1 L');
      expect(doseEmMl('2 sc/ha'), isNull, reason: 'unidade desconhecida');
    });

    test('separa a quantidade gravada em dose e unidade', () {
      expect(separarDose('0,5 L/ha'), (dose: '0,5', unidade: 'L/ha'));
      expect(separarDose('0.3 L/ha'), (dose: '0,3', unidade: 'L/ha'));
      expect(separarDose('180kg/ha'), (dose: '180', unidade: 'kg/ha'));
      expect(separarDose('12'), (dose: '12', unidade: null));
      expect(separarDose('meio litro'), (dose: '', unidade: null));
    });

    test('a busca ignora acentos', () {
      expect(semAcento('calcário dolomítico'), 'calcario dolomitico');
      expect(semAcento('ação'), 'acao');
    });
  });

  group('tipos de insumo', () {
    test('cada código vira o tipo certo, e códigos antigos viram "Outro"', () {
      for (final tipo in TipoInsumo.values) {
        expect(TipoInsumo.doCodigo(tipo.codigo), tipo);
      }
      expect(
        TipoInsumo.doCodigo('fertilizante_foliar').label,
        'Fertilizante foliar',
      );
      expect(TipoInsumo.doCodigo('defensivo'), TipoInsumo.outro);
    });

    test('o registro grava e lê o código do tipo', () {
      final registro = Registro(
        talhaoId: 1,
        insumo: 'Fosfito de potássio',
        tipo: TipoInsumo.fertilizanteFoliar,
        data: DateTime(2026, 3, 2),
        quantidade: '2 L/ha',
      );

      expect(registro.toJson()['tipo'], 'fertilizante_foliar');
      final lido = Registro.fromMap({...registro.toMap(), 'id': 1});
      expect(lido.tipo, TipoInsumo.fertilizanteFoliar);
    });
  });

  test('banco do aparelho da versão 1 ganha as tabelas novas sem perder '
      'os dados', () async {
    // Arrange: banco como o app da versão anterior deixava no aparelho,
    // gravado em um arquivo temporário.
    sqfliteFfiInit();
    final fabrica = databaseFactoryFfiNoIsolate;
    final pasta = await Directory.systemTemp.createTemp('plotter_migracao');
    addTearDown(() => pasta.delete(recursive: true));
    final caminho = '${pasta.path}/plotter.db';
    final antigo = await fabrica.openDatabase(
      caminho,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE talhoes (id INTEGER PRIMARY KEY, nome TEXT)',
          );
          await db.insert('talhoes', {'id': 1, 'nome': 'Talhão antigo'});
        },
      ),
    );
    await antigo.close();

    // Act: o app novo abre o mesmo arquivo.
    final db = await DatabaseHelper.abrir(factory: fabrica, caminho: caminho);

    // Assert
    expect(await db.getVersion(), DatabaseHelper.versao);
    expect(await db.query('talhoes'), hasLength(1));
    await db.insert('responsaveis', {'nome': 'Ana'});
    await db.insert('insumos', {'nome': 'Ureia', 'tipo': 'fertilizante'});
    expect(await db.query('responsaveis'), hasLength(1));
    await db.close();
  });
}
