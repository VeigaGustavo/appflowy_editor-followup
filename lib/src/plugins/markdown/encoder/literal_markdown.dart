import 'package:appflowy_editor/appflowy_editor.dart';

/// Markdown de um documento escrito num editor visual: tudo o que foi digitado
/// é texto, e só a formatação aplicada vira marcação (acréscimo do FollowUp).
///
/// - a marcação digitada sai escapada com `\` (dentro de código em linha não,
///   salvo o `|` de célula de tabela);
/// - espaços no começo e no fim de uma linha viram U+00A0 (dois no fim fariam
///   uma quebra forte, que cola as palavras), e uma linha em branco entre
///   textos vira um parágrafo com um U+00A0, para sobreviverem à releitura;
/// - célula de tabela vira uma linha só e item numerado sai em sequência;
/// - documento sem texto nenhum vira `''`.
///
/// [documento] não é alterado.
String documentToLiteralMarkdown(Document documento) {
  final raiz = documento.root.deepCopy();
  if (!_temTexto(raiz)) {
    return '';
  }
  // Linhas em branco antes do primeiro e depois do último texto não contam.
  while (raiz.children.isNotEmpty && _emBranco(raiz.children.first)) {
    raiz.children.first.unlink();
  }
  while (raiz.children.isNotEmpty && _emBranco(raiz.children.last)) {
    raiz.children.last.unlink();
  }
  for (final bloco in raiz.children.where(_emBranco).toList()) {
    bloco.updateAttributes({
      ParagraphBlockKeys.delta: (Delta()..insert('\u00a0')).toJson(),
    });
  }
  _preparar(raiz, emCelula: false);
  // `trim()` também apagaria o U+00A0 do recuo do primeiro parágrafo.
  return documentToMarkdown(Document(root: raiz))
      .replaceAll(RegExp(r'^[\r\n]+|[ \t\r\n]+$'), '');
}

bool _temTexto(Node no) =>
    (no.delta?.toPlainText().trim().isNotEmpty ?? false) ||
    no.children.any(_temTexto);

bool _emBranco(Node no) =>
    no.type == ParagraphBlockKeys.type &&
    no.children.isEmpty &&
    (no.delta?.toPlainText().trim().isEmpty ?? true);

void _preparar(Node no, {required bool emCelula}) {
  if (no.type == TableCellBlockKeys.type) {
    _juntarBlocosDaCelula(no);
  }
  final delta = no.delta;
  if (delta != null) {
    no.updateAttributes({
      ParagraphBlockKeys.delta: _literal(delta, emCelula: emCelula).toJson(),
    });
  }
  var numero = 0;
  for (final filho in no.children.toList()) {
    if (filho.type == NumberedListBlockKeys.type) {
      numero = numero == 0
          ? (filho.attributes[NumberedListBlockKeys.number] as int? ?? 1)
          : numero + 1;
      filho.updateAttributes({NumberedListBlockKeys.number: numero});
    } else {
      numero = 0;
    }
    _preparar(
      filho,
      emCelula: emCelula || no.type == TableCellBlockKeys.type,
    );
  }
}

void _juntarBlocosDaCelula(Node celula) {
  final blocos = celula.children.toList();
  if (blocos.isEmpty) {
    return;
  }
  final junto = Delta();
  for (final bloco in blocos) {
    final trechos = bloco.delta?.whereType<TextInsert>() ?? const [];
    if (junto.isNotEmpty && trechos.isNotEmpty) {
      junto.insert(' ');
    }
    for (final trecho in trechos) {
      junto.insert(
        trecho.text.replaceAll('\n', ' '),
        attributes: trecho.attributes,
      );
    }
  }
  blocos.first.updateAttributes({ParagraphBlockKeys.delta: junto.toJson()});
  for (final sobra in blocos.skip(1)) {
    sobra.unlink();
  }
}

const _marcacao = r'\`*_~[]<>&$#|';

/// Recuo da linha e, depois dele, o que só abre bloco no começo dela.
final _inicioDeLinha = RegExp(
  r'^([ \t\u00a0]*)(?:([-+=])|\d+([.)]))?',
  multiLine: true,
);

final _fimDeLinha = RegExp(r'[ \t\u00a0]+$', multiLine: true);

Delta _literal(Delta original, {required bool emCelula}) {
  // Sem os estilos desligados, os trechos que só diferiam por eles se juntam
  // antes de tudo, como se nunca tivessem sido separados.
  final delta = Delta();
  for (final trecho in original.whereType<TextInsert>()) {
    delta.insert(
      trecho.text,
      attributes: _semEstiloDesligado(trecho.attributes),
    );
  }
  final texto = delta.toPlainText();
  // Posições dos espaços que viram U+00A0.
  final brancos = <int>{};
  final escapar = <int>{};
  for (final linha in _inicioDeLinha.allMatches(texto)) {
    final fimDoRecuo = linha.start + linha[1]!.length;
    brancos.addAll([for (var i = linha.start; i < fimDoRecuo; i++) i]);
    if (linha[2] != null || linha[3] != null) {
      escapar.add(linha.end - 1);
    }
  }
  for (final fim in _fimDeLinha.allMatches(texto)) {
    brancos.addAll([for (var i = fim.start; i < fim.end; i++) i]);
  }
  final saida = Delta();
  var posicao = 0;
  for (final trecho in delta.whereType<TextInsert>()) {
    var atributos = trecho.attributes;
    var codigo = atributos?[AppFlowyRichTextKeys.code] == true;
    // Crase não cabe em código de uma crase só, e o leitor de tabela não tem
    // como representar `\|` em código: o trecho sai como texto comum.
    if (codigo &&
        (trecho.text.contains('`') ||
            (emCelula && trecho.text.contains(r'\|')))) {
      codigo = false;
      atributos = {...?atributos}..remove(AppFlowyRichTextKeys.code);
    }
    final buffer = StringBuffer();
    for (var i = 0; i < trecho.text.length; i++, posicao++) {
      final caractere = trecho.text[i];
      if (brancos.contains(posicao)) {
        buffer.write(caractere == '\t' ? '\u00a0' * 4 : '\u00a0');
        continue;
      }
      final precisa = codigo
          ? emCelula && caractere == '|'
          : escapar.contains(posicao) || _marcacao.contains(caractere);
      if (precisa) {
        buffer.write(r'\');
      }
      buffer.write(caractere);
      // Linha vazia no meio do bloco.
      if (caractere == '\n' &&
          posicao + 1 < texto.length &&
          texto[posicao + 1] == '\n') {
        buffer.write('\u00a0');
      }
    }
    if (!codigo) {
      _inserir(saida, buffer.toString(), atributos);
      continue;
    }
    // Código não atravessa linhas: cada uma leva a sua marcação.
    final linhas = buffer.toString().split('\n');
    for (var i = 0; i < linhas.length; i++) {
      if (i > 0) saida.insert('\n');
      if (linhas[i].isNotEmpty) _inserir(saida, linhas[i], atributos);
    }
  }
  return saida;
}

/// O editor grava `false` (ou `null`) ao desligar um estilo: esses atributos
/// saem.
Attributes? _semEstiloDesligado(Attributes? atributos) {
  if (atributos == null) {
    return null;
  }
  final ligados = {
    for (final MapEntry(:key, :value) in atributos.entries)
      if (value != null && value != false) key: value,
  };
  return ligados.isEmpty ? null : ligados;
}

/// `**forte **` não é negrito em Markdown: os espaços das pontas saem da
/// marcação.
void _inserir(Delta saida, String texto, Attributes? atributos) {
  if (!DeltaMarkdownEncoder.temMarcacao(atributos)) {
    saida.insert(texto);
    return;
  }
  final partes = RegExp(r'^(\s*)([\s\S]*?)(\s*)$').firstMatch(texto)!;
  if (partes[1]!.isNotEmpty) saida.insert(partes[1]!);
  if (partes[2]!.isNotEmpty) saida.insert(partes[2]!, attributes: atributos);
  if (partes[3]!.isNotEmpty) saida.insert(partes[3]!);
}

/// Lê o Markdown gravado por [documentToLiteralMarkdown]: sem link nem imagem,
/// para que endereços e colchetes continuem sendo só texto.
Document literalMarkdownToDocument(String markdown) =>
    markdownToDocument(markdown, literal: true);
