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
/// Negrito, itálico, tachado e código abrem e fecham só onde mudam (o estilo
/// que continua no trecho seguinte fica aberto, o código fica por dentro);
/// sublinhado, link, fórmula e cor não são gravados. O resultado é relido
/// antes de ser devolvido: o estilo que o CommonMark não consegue abrir ali
/// sai do bloco, e se o texto ainda assim mudar, o bloco (ou o documento) vai
/// sem formatação em linha. O texto nunca muda; o estilo pode se perder.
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
  final semEstilo = raiz.deepCopy();
  final blocos = Map<Node, _Bloco>.identity();
  _preparar(raiz, emCelula: false, blocos: blocos);
  var markdown = _markdownDe(raiz);
  if (blocos.values.every((bloco) => !bloco.comEstilo)) {
    return markdown;
  }
  // Rede de segurança. A releitura do documento inteiro confere cada bloco
  // formatado; o que não voltar igual é escrito de novo, relendo o bloco
  // sozinho a cada tentativa (`_emLinha`).
  final escritos = [
    for (final no in _emOrdem(raiz))
      if (blocos[no] case final bloco?) bloco,
  ];
  final lidos = _comTexto(literalMarkdownToDocument(markdown).root);
  final refazer = lidos.length == escritos.length
      ? [
          for (var i = 0; i < escritos.length; i++)
            if (escritos[i].comEstilo &&
                _comparar([lidos[i]], escritos[i].unidades).perdas != 0)
              escritos[i],
        ]
      : escritos.where((bloco) => bloco.comEstilo).toList();
  if (refazer.isEmpty) {
    return markdown;
  }
  for (final bloco in refazer) {
    bloco.escrever(_emLinha(bloco.unidades, emCelula: bloco.emCelula));
  }
  markdown = _markdownDe(raiz);
  // Por último, o documento inteiro: se o texto ainda mudar por causa da
  // formatação, ele vai sem formatação em linha.
  if (_mesmoTexto(markdown, escritos)) {
    return markdown;
  }
  final blocosSemEstilo = Map<Node, _Bloco>.identity();
  _preparar(
    semEstilo,
    emCelula: false,
    blocos: blocosSemEstilo,
    semEstilo: true,
  );
  final markdownSemEstilo = _markdownDe(semEstilo);
  final escritosSemEstilo = [
    for (final no in _emOrdem(semEstilo))
      if (blocosSemEstilo[no] case final bloco?) bloco,
  ];
  return _mesmoTexto(markdownSemEstilo, escritosSemEstilo)
      ? markdownSemEstilo
      : markdown;
}

/// Os nós com texto, na ordem de [_emOrdem].
List<Node> _comTexto(Node raiz) => [
      for (final no in _emOrdem(raiz))
        if (no.delta != null) no,
    ];

/// A releitura de [markdown] mostra o texto de [blocos], bloco por linha.
bool _mesmoTexto(String markdown, List<_Bloco> blocos) {
  final lido = _comTexto(literalMarkdownToDocument(markdown).root)
      .map((no) => no.delta!.toPlainText())
      .join('\n');
  final esperado = blocos
      .map((bloco) => bloco.unidades.map((unidade) => unidade.visivel).join())
      .join('\n');
  return _normalizar(lido) == _normalizar(esperado);
}

/// Um bloco com texto: o nó (cujo delta passa a ser o Markdown em linha) e
/// os caracteres dele.
class _Bloco {
  _Bloco(this.no, this.unidades, {required this.emCelula});

  final Node no;
  final List<_Unidade> unidades;
  final bool emCelula;

  bool get comEstilo => unidades.any((unidade) => unidade.estilos != 0);

  /// Um trecho sem atributos, que o codificador do pacote copia como está.
  void escrever(String emLinha) => no.updateAttributes({
        ParagraphBlockKeys.delta: (Delta()..insert(emLinha)).toJson(),
      });
}

// `trim()` também apagaria o U+00A0 do recuo do primeiro parágrafo.
String _markdownDe(Node raiz) => documentToMarkdown(Document(root: raiz))
    .replaceAll(RegExp(r'^[\r\n]+|[ \t\r\n]+$'), '');

bool _temTexto(Node no) =>
    (no.delta?.toPlainText().trim().isNotEmpty ?? false) ||
    no.children.any(_temTexto);

bool _emBranco(Node no) =>
    no.type == ParagraphBlockKeys.type &&
    no.children.isEmpty &&
    (no.delta?.toPlainText().trim().isEmpty ?? true);

/// Escreve cada bloco com a primeira escrita, sem conferir (a conferência é
/// do documento inteiro, em [documentToLiteralMarkdown]), e guarda os
/// blocos em [blocos].
void _preparar(
  Node no, {
  required bool emCelula,
  required Map<Node, _Bloco> blocos,
  bool semEstilo = false,
}) {
  if (no.type == TableCellBlockKeys.type) {
    _juntarBlocosDaCelula(no);
  }
  final delta = no.delta;
  if (delta != null) {
    final unidades = _unidades(delta, emCelula: emCelula);
    if (semEstilo) {
      for (final unidade in unidades) {
        unidade.estilos = 0;
      }
    }
    final bloco = _Bloco(no, unidades, emCelula: emCelula);
    blocos[no] = bloco;
    bloco.escrever(
      bloco.comEstilo
          ? _escrever(
              _transicoes(unidades, _ordemDosEstilos),
              _Italico.conforme,
            )
          : unidades.map((unidade) => unidade.comoTexto).join(),
    );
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
      blocos: blocos,
      semEstilo: semEstilo,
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

const _negrito = 1;
const _italico = 2;
const _tachado = 4;
const _codigo = 8;

/// Ordem de abertura dos estilos que começam e terminam juntos. O código fica
/// sempre por dentro: nada é lido como marcação dentro dele.
const _ordemDosEstilos = [_negrito, _tachado, _italico, _codigo];

/// Ordens tentadas, a padrão primeiro: com o tachado por fora, o `**` do
/// negrito não encosta no `*` do itálico vizinho (`***` muda de sentido).
const _ordens = [
  _ordemDosEstilos,
  [_tachado, _negrito, _italico, _codigo],
  [_tachado, _italico, _negrito, _codigo],
];

const _nbsp = '\u00a0';

/// Um caractere do bloco: como ele é escrito no Markdown (fora e dentro de
/// código), como a releitura o mostra e os estilos ligados nele.
class _Unidade {
  _Unidade(
    this.caractere,
    this.comoTexto,
    this.comoCodigo,
    this.visivel,
    this.estilos,
  );

  final String caractere;
  final String comoTexto;
  final String comoCodigo;
  final String visivel;
  int estilos;

  bool get branco => caractere.trim().isEmpty;

  String get escrito => estilos & _codigo != 0 ? comoCodigo : comoTexto;
}

/// Só negrito, itálico, tachado e código: o editor de comentário não grava
/// sublinhado, link, fórmula nem cor, e o leitor literal não os entende.
int _bitsDe(Attributes? atributos) {
  if (atributos == null) {
    return 0;
  }
  var bits = 0;
  if (atributos[AppFlowyRichTextKeys.bold] == true) bits |= _negrito;
  if (atributos[AppFlowyRichTextKeys.italic] == true) bits |= _italico;
  if (atributos[AppFlowyRichTextKeys.strikethrough] == true) bits |= _tachado;
  if (atributos[AppFlowyRichTextKeys.code] == true) bits |= _codigo;
  return bits;
}

List<_Unidade> _unidades(Delta original, {required bool emCelula}) {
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
  final unidades = <_Unidade>[];
  var posicao = 0;
  for (final trecho in delta.whereType<TextInsert>()) {
    var estilos = _bitsDe(trecho.attributes);
    // Crase não cabe em código de uma crase só, e o leitor de tabela não tem
    // como representar `\|` em código: o trecho sai como texto comum.
    if (estilos & _codigo != 0 &&
        (trecho.text.contains('`') ||
            (emCelula && trecho.text.contains(r'\|')))) {
      estilos &= ~_codigo;
    }
    for (var i = 0; i < trecho.text.length; i++, posicao++) {
      final caractere = trecho.text[i];
      String comoTexto;
      String comoCodigo;
      String visivel;
      if (brancos.contains(posicao)) {
        comoTexto = caractere == '\t' ? _nbsp * 4 : _nbsp;
        comoCodigo = comoTexto;
        visivel = comoTexto;
      } else {
        comoTexto = escapar.contains(posicao) || _marcacao.contains(caractere)
            ? '\\$caractere'
            : caractere;
        comoCodigo = emCelula && caractere == '|' ? r'\|' : caractere;
        visivel = caractere;
      }
      // Linha vazia no meio do bloco.
      if (caractere == '\n' &&
          posicao + 1 < texto.length &&
          texto[posicao + 1] == '\n') {
        comoTexto += _nbsp;
        comoCodigo += _nbsp;
        visivel += _nbsp;
      }
      unidades.add(
        _Unidade(
          caractere,
          comoTexto,
          comoCodigo,
          visivel,
          // Código não atravessa linhas: cada uma leva a sua marcação.
          caractere == '\n' ? estilos & ~_codigo : estilos,
        ),
      );
    }
  }
  _apararEstilos(unidades);
  return unidades;
}

/// `**forte **` não é negrito em Markdown: os espaços das pontas de cada
/// trecho de um estilo saem dele.
void _apararEstilos(List<_Unidade> unidades) {
  for (final estilo in _ordemDosEstilos) {
    var inicio = 0;
    while (inicio < unidades.length) {
      if (unidades[inicio].estilos & estilo == 0) {
        inicio++;
        continue;
      }
      var fim = inicio;
      while (fim < unidades.length && unidades[fim].estilos & estilo != 0) {
        fim++;
      }
      for (var i = inicio; i < fim && unidades[i].branco; i++) {
        unidades[i].estilos &= ~estilo;
      }
      for (var i = fim - 1; i >= inicio && unidades[i].branco; i--) {
        unidades[i].estilos &= ~estilo;
      }
      inicio = fim;
    }
  }
}

/// Marca de abrir ou fechar um estilo no Markdown em linha.
class _Marca {
  const _Marca(this.estilo, {required this.abre});

  final int estilo;
  final bool abre;
}

/// Como escolher a marca do itálico: `_` não vale encostado numa letra, e `*`
/// se funde com o `**` do negrito vizinho. [conforme] escolhe por trecho.
enum _Italico { conforme, asterisco, sublinhado }

/// Quantos estilos um bloco tenta tirar antes de sair sem formatação
/// nenhuma; e quantos candidatos de cada borda são testados um a um.
const _tentativas = 8;
const _candidatosPorBorda = 4;

/// Markdown em linha do bloco. Cada escrita é relida antes de ser aceita. O
/// CommonMark não consegue abrir estilo em certas bordas (`ab**(cd)**ef`, ou
/// negrito e tachado juntos no meio de uma palavra): aí sai um estilo daquela
/// borda e o bloco é escrito de novo. Se ainda assim o texto não voltar igual,
/// o bloco sai sem formatação em linha (perde o estilo, nunca o texto). Os
/// estilos que saem são tirados de [unidades].
String _emLinha(List<_Unidade> unidades, {required bool emCelula}) {
  var tentativa = _tentarEscritas(unidades, emCelula: emCelula);
  for (var i = 0; i < _tentativas; i++) {
    final markdown = tentativa.markdown;
    if (markdown != null) {
      return markdown;
    }
    final divergencia = tentativa.divergencia;
    if (divergencia == null) {
      break;
    }
    final candidatos = _estilosNaBorda(unidades, divergencia);
    if (candidatos.isEmpty) {
      break;
    }
    // O primeiro candidato que resolve a borda fica; senão sai o primeiro
    // (o mais longo) e a próxima borda que falhar é tratada.
    ({String? markdown, int? divergencia})? resolvida;
    for (final candidato in candidatos.take(_candidatosPorBorda)) {
      _trocarEstilo(unidades, candidato, ligar: false);
      final teste = _tentarEscritas(unidades, emCelula: emCelula);
      if (teste.markdown != null) {
        resolvida = teste;
        break;
      }
      _trocarEstilo(unidades, candidato, ligar: true);
    }
    if (resolvida != null) {
      return resolvida.markdown!;
    }
    _trocarEstilo(unidades, candidatos.first, ligar: false);
    tentativa = _tentarEscritas(unidades, emCelula: emCelula);
  }
  for (final unidade in unidades) {
    unidade.estilos = 0;
  }
  return unidades.map((unidade) => unidade.comoTexto).join();
}

/// Tenta as ordens de abertura e as marcas de itálico. Devolve a escrita que
/// volta com o mesmo texto e perde menos estilo, ou a unidade onde a primeira
/// releitura começou a diferir.
({String? markdown, int? divergencia}) _tentarEscritas(
  List<_Unidade> unidades, {
  required bool emCelula,
}) {
  if (unidades.every((unidade) => unidade.estilos == 0)) {
    return (
      markdown: unidades.map((unidade) => unidade.comoTexto).join(),
      divergencia: null,
    );
  }
  String? melhor;
  var menosPerdas = 0;
  int? divergencia;
  final escritas = <String>{};
  for (final ordem in _ordens) {
    final pecas = _transicoes(unidades, ordem);
    for (final italico in _Italico.values) {
      final markdown = _escrever(pecas, italico);
      if (!escritas.add(markdown)) {
        continue;
      }
      final conferencia = _conferir(markdown, unidades, emCelula: emCelula);
      final perdas = conferencia.perdas;
      if (perdas == 0) {
        return (markdown: markdown, divergencia: null);
      }
      if (perdas != null && (melhor == null || perdas < menosPerdas)) {
        melhor = markdown;
        menosPerdas = perdas;
      }
      divergencia ??= conferencia.divergencia;
    }
  }
  return (markdown: melhor, divergencia: divergencia);
}

/// Trechos de estilo `(estilo, início, fim)` que abrem ou fecham logo antes de
/// `unidades[posicao]` (só espaço no meio), do mais longo ao mais curto; sem
/// nenhum, os que passam por ela.
List<(int, int, int)> _estilosNaBorda(List<_Unidade> unidades, int posicao) {
  var inicioDaBorda = posicao;
  while (inicioDaBorda > 0 && unidades[inicioDaBorda - 1].branco) {
    inicioDaBorda--;
  }
  bool naBorda(int borda) => borda >= inicioDaBorda && borda <= posicao;
  final naBordaDela = <(int, int, int)>[];
  final passando = <(int, int, int)>[];
  for (final estilo in _ordemDosEstilos) {
    var inicio = 0;
    while (inicio < unidades.length) {
      if (unidades[inicio].estilos & estilo == 0) {
        inicio++;
        continue;
      }
      var fim = inicio;
      while (fim < unidades.length && unidades[fim].estilos & estilo != 0) {
        fim++;
      }
      if (naBorda(inicio) || naBorda(fim)) {
        naBordaDela.add((estilo, inicio, fim));
      } else if (inicio <= posicao && posicao < fim) {
        passando.add((estilo, inicio, fim));
      }
      inicio = fim;
    }
  }
  final escolhidos = naBordaDela.isNotEmpty ? naBordaDela : passando;
  // Ordem estável: no empate vale [_ordemDosEstilos].
  final ordenados = escolhidos.indexed.toList()
    ..sort((a, b) {
      final tamanho = (b.$2.$3 - b.$2.$2).compareTo(a.$2.$3 - a.$2.$2);
      return tamanho != 0 ? tamanho : a.$1.compareTo(b.$1);
    });
  return [for (final (_, trecho) in ordenados) trecho];
}

void _trocarEstilo(
  List<_Unidade> unidades,
  (int, int, int) trecho, {
  required bool ligar,
}) {
  final (estilo, inicio, fim) = trecho;
  for (var i = inicio; i < fim; i++) {
    unidades[i].estilos =
        ligar ? unidades[i].estilos | estilo : unidades[i].estilos & ~estilo;
  }
}

/// Abre e fecha os estilos só onde eles mudam: o estilo que continua no
/// trecho seguinte fica aberto, o que dura mais fica por fora, o código fica
/// por dentro e o fechamento segue a ordem inversa da abertura.
List<Object> _transicoes(List<_Unidade> unidades, List<int> ordem) {
  final pecas = <Object>[];
  final abertos = <int>[];
  var inicio = 0;
  while (inicio < unidades.length) {
    final quer = unidades[inicio].estilos;
    final texto = StringBuffer();
    var fim = inicio;
    while (fim < unidades.length && unidades[fim].estilos == quer) {
      texto.write(unidades[fim].escrito);
      fim++;
    }
    var mantidos = 0;
    var jaAbertos = 0;
    while (mantidos < abertos.length && quer & abertos[mantidos] != 0) {
      jaAbertos |= abertos[mantidos];
      mantidos++;
    }
    // Nada abre dentro do código: ele fecha e abre de novo por dentro.
    if (mantidos > 0 &&
        abertos[mantidos - 1] == _codigo &&
        quer & ~jaAbertos != 0) {
      mantidos--;
      jaAbertos &= ~_codigo;
    }
    for (var i = abertos.length - 1; i >= mantidos; i--) {
      pecas.add(_Marca(abertos[i], abre: false));
    }
    abertos.removeRange(mantidos, abertos.length);
    int duracao(int estilo) {
      if (estilo == _codigo) {
        return -1;
      }
      var i = inicio;
      while (i < unidades.length && unidades[i].estilos & estilo != 0) {
        i++;
      }
      return i - inicio;
    }

    final abrir = [
      for (final estilo in ordem)
        if (quer & estilo != 0 && jaAbertos & estilo == 0)
          (estilo, duracao(estilo)),
    ];
    // Ordem estável: no empate vale [ordem].
    for (var i = 1; i < abrir.length; i++) {
      for (var j = i; j > 0 && abrir[j].$2 > abrir[j - 1].$2; j--) {
        final troca = abrir[j];
        abrir[j] = abrir[j - 1];
        abrir[j - 1] = troca;
      }
    }
    for (final (estilo, _) in abrir) {
      pecas.add(_Marca(estilo, abre: true));
      abertos.add(estilo);
    }
    pecas.add(texto.toString());
    inicio = fim;
  }
  for (var i = abertos.length - 1; i >= 0; i--) {
    pecas.add(_Marca(abertos[i], abre: false));
  }
  return pecas;
}

String _escrever(List<Object> pecas, _Italico italico) {
  final saida = StringBuffer();
  var marcaDoItalico = '_';
  for (var i = 0; i < pecas.length; i++) {
    final peca = pecas[i];
    if (peca is String) {
      saida.write(peca);
      continue;
    }
    final marca = peca as _Marca;
    if (marca.estilo == _italico && marca.abre) {
      marcaDoItalico = _escolherItalico(pecas, i, italico);
    }
    saida.write(
      switch (marca.estilo) {
        _negrito => '**',
        _tachado => '~~',
        _codigo => '`',
        _ => marcaDoItalico,
      },
    );
  }
  return saida.toString();
}

final _terminaEmPalavra = RegExp(r'[\p{L}\p{N}]$', unicode: true);
final _comecaComPalavra = RegExp(r'^[\p{L}\p{N}]', unicode: true);

String _escolherItalico(List<Object> pecas, int abre, _Italico italico) {
  switch (italico) {
    case _Italico.asterisco:
      return '*';
    case _Italico.sublinhado:
      return '_';
    case _Italico.conforme:
      break;
  }
  var fecha = abre + 1;
  while (fecha < pecas.length) {
    final peca = pecas[fecha];
    if (peca is _Marca && peca.estilo == _italico && !peca.abre) {
      break;
    }
    fecha++;
  }
  final antes = abre > 0 ? pecas[abre - 1] : null;
  final depois = fecha + 1 < pecas.length ? pecas[fecha + 1] : null;
  final encosta = (antes is String && _terminaEmPalavra.hasMatch(antes)) ||
      (depois is String && _comecaComPalavra.hasMatch(depois));
  return encosta ? '*' : '_';
}

/// Resultado de reler um bloco: [perdas] é `null` quando o texto não volta
/// igual ou algum caractere ganha estilo, senão quantos caracteres perderam
/// estilo; [divergencia] é a unidade onde a releitura começa a diferir.
typedef _Conferencia = ({int? perdas, int? divergencia});

/// Relê [markdown] como bloco (numa tabela, se for célula) e compara com
/// [unidades].
_Conferencia _conferir(
  String markdown,
  List<_Unidade> unidades, {
  required bool emCelula,
}) {
  final lido = literalMarkdownToDocument(
    emCelula ? '|$markdown|\n|-|' : markdown,
  );
  return _comparar(_comTexto(lido.root), unidades);
}

/// Compara os nós relidos [nos] com [unidades]. Ver [_Conferencia].
_Conferencia _comparar(List<Node> nos, List<_Unidade> unidades) {
  final linhas = <String>[];
  final caracteres = <String>[];
  final estilos = <int>[];
  for (final no in nos) {
    final delta = no.delta;
    if (delta == null) {
      continue;
    }
    final linha = StringBuffer();
    for (final trecho in delta.whereType<TextInsert>()) {
      linha.write(trecho.text);
      final bits = _bitsDe(trecho.attributes);
      for (var i = 0; i < trecho.text.length; i++) {
        if (trecho.text[i].trim().isNotEmpty) {
          caracteres.add(trecho.text[i]);
          estilos.add(bits);
        }
      }
    }
    linhas.add(linha.toString());
  }
  final visiveis = [
    for (var i = 0; i < unidades.length; i++)
      if (!unidades[i].branco) i,
  ];
  for (var k = 0; k < visiveis.length || k < caracteres.length; k++) {
    if (k >= visiveis.length ||
        k >= caracteres.length ||
        unidades[visiveis[k]].caractere != caracteres[k]) {
      return (
        perdas: null,
        divergencia: k < visiveis.length ? visiveis[k] : unidades.length,
      );
    }
  }
  final esperado = unidades.map((unidade) => unidade.visivel).join();
  if (_normalizar(linhas.join('\n')) != _normalizar(esperado)) {
    return (perdas: null, divergencia: null);
  }
  var perdas = 0;
  for (var k = 0; k < visiveis.length; k++) {
    final querido = unidades[visiveis[k]].estilos;
    if (estilos[k] & ~querido != 0) {
      return (perdas: null, divergencia: visiveis[k]);
    }
    if (estilos[k] != querido) {
      perdas++;
    }
  }
  return (perdas: perdas, divergencia: null);
}

/// Os blocos na ordem do texto; as células de tabela por linha e coluna.
Iterable<Node> _emOrdem(Node no) sync* {
  yield no;
  final filhos = no.children.toList();
  if (no.type == TableBlockKeys.type) {
    int posicao(Node celula, String chave) =>
        celula.attributes[chave] as int? ?? 0;
    filhos.sort((a, b) {
      final linha = posicao(a, TableCellBlockKeys.rowPosition)
          .compareTo(posicao(b, TableCellBlockKeys.rowPosition));
      return linha != 0
          ? linha
          : posicao(a, TableCellBlockKeys.colPosition)
              .compareTo(posicao(b, TableCellBlockKeys.colPosition));
    });
  }
  for (final filho in filhos) {
    yield* _emOrdem(filho);
  }
}

/// Espaço nas pontas das linhas não conta: o leitor apara o fim do bloco e o
/// título, e o U+00A0 só existe para guardar esses espaços.
String _normalizar(String texto) => texto
    .replaceAll(_nbsp, ' ')
    .split('\n')
    .map((linha) => linha.trim())
    .join('\n');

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

/// Lê o Markdown gravado por [documentToLiteralMarkdown]: sem link nem imagem,
/// para que endereços e colchetes continuem sendo só texto.
Document literalMarkdownToDocument(String markdown) =>
    markdownToDocument(markdown, literal: true);
