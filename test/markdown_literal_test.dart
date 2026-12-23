import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter_test/flutter_test.dart';

String textoDe(Node no) => no.delta?.toPlainText() ?? '';

Document idaEVolta(List<Node> nos) => literalMarkdownToDocument(
      documentToLiteralMarkdown(Document.blank()..insert([0], nos)),
    );

List<Node> relidos(List<Node> nos) => idaEVolta(nos).root.children.toList();

void main() {
  const literais = [
    r'Custa R$ 10 e o outro R$ 20 hoje',
    '[DB]: servidor01',
    '<Config>',
    '</Config>',
    '```\nconteúdo\n```',
    '---',
    '- [ ] x',
    '![a](url)',
    r'C:\*.txt',
    '# x',
    '**x**',
    '1. x',
    '2) x',
    '> x',
    'a*b*c',
    '+ x',
    'titulo\n===',
    'a|b\n-|-',
    '&amp; <b>y</b> ~~z~~ `q` _w_',
    ':smile: e :-)',
    'nome_do_campo, 2 * 3 = 6 e C:\\pasta\\',
    'veja http://exemplo.com/a_b?x=1&y=2#f_g agora',
    'www.exemplo.com/a_b_',
    'joao_silva@exemplo.com',
    '`http://a.com` e `http://b.com`',
    '**http://exemplo.com**',
    '~~http://a.com~~ e _http://b.com_',
    'veja (http://a.com/x). fim',
    'http://a.com/x*y* e http://a.com\\',
    'a\n:-:\nb',
    'a\n:--',
    'http://localhost/__health__',
    'http://api:8080/users/*/roles/*',
    r'base=https://a.com/$tenant/$id',
    r'JDBC_URL=jdbc:http://db/$HOST:$PORT',
    'servidor=http://10.0.0.5/app/__init__.py',
    'Acesse http://intranet/_layouts_/x',
    r'preco=http://a.com/?p=$1 e R$ 2',
    '"http://a.com/**b**"',
    'ftp://files.example.com/a_b',
    'http://a.com<',
    'http://a.com/<id>',
    'http://a.com&amp;',
    'http://a.com<b>',
    '<http://a.com> e <a@b.com>',
    '[x](http://a.com) e ![y](z.png)',
    'fim com barra \\\nproxima',
    'http://a.com|b',
  ];

  final blocos = <String, Node Function(String)>{
    'paragraph': (texto) => paragraphNode(text: texto),
    'bulleted_list': (texto) => bulletedListNode(text: texto),
    'numbered_list': (texto) => numberedListNode(delta: Delta()..insert(texto)),
    'quote': (texto) => quoteNode(delta: Delta()..insert(texto)),
    'heading': (texto) => headingNode(level: 2, text: texto),
  };

  for (final bloco in blocos.entries) {
    test('textoLiteral_voltaIgual_em_${bloco.key}', () {
      for (final texto in literais) {
        // Título só tem uma linha.
        if (bloco.key == 'heading' && texto.contains('\n')) continue;
        final nos = relidos([bloco.value(texto)]);

        expect(nos.map((no) => no.type), [bloco.key], reason: texto);
        expect(textoDe(nos.single), texto, reason: texto);
      }
    });
  }

  test('celulas_comBarraInvertidaEPipe_voltamIguais', () {
    final celulas = [r'C:\dir\', r'a\|b', 'a|b', ...literais]
        .where((texto) => !texto.contains('\n'))
        .toList();
    final tabela = relidos([
      TableNode.fromList([
        for (final texto in celulas) [texto, 'z'],
      ]).node,
    ]).single;

    expect(tabela.type, 'table');
    for (var i = 0; i < celulas.length; i++) {
      final celula = tabela.children.firstWhere(
        (no) =>
            no.attributes['colPosition'] == i &&
            no.attributes['rowPosition'] == 0,
      );
      expect(textoDe(celula.children.first), celulas[i]);
    }
  });

  test('recuoELinhasEmBranco_sobrevivem', () {
    final nos = [
      paragraphNode(text: '    com recuo'),
      paragraphNode(),
      paragraphNode(),
      paragraphNode(text: 'fim'),
    ];
    final markdown = documentToLiteralMarkdown(
      Document.blank()..insert([0], nos),
    );
    final relido = literalMarkdownToDocument(markdown);

    expect(markdown.split('\n').where((l) => l == '\u00a0'), hasLength(2));
    // O leitor de Markdown entrega a linha em branco como parágrafo vazio.
    expect(relido.root.children.map(textoDe), [
      '\u00a0\u00a0\u00a0\u00a0com recuo',
      '',
      '',
      'fim',
    ]);
    // Regravar o que foi relido não muda nada.
    expect(documentToLiteralMarkdown(relido), markdown);
  });

  test('paragrafoDeVariasLinhas_naoViraBloco', () {
    const texto = 'a\n- b\n# c\n1. d\n===\n---\n    e\n\nf';
    final markdown = documentToLiteralMarkdown(
      Document.blank()..insert([0], [paragraphNode(text: texto)]),
    );
    final nos = literalMarkdownToDocument(markdown).root.children;

    expect(nos.map((no) => no.type).toSet(), {'paragraph'});
    expect(
      nos.map(textoDe).join('\n'),
      'a\n- b\n# c\n1. d\n===\n---\n\u00a0\u00a0\u00a0\u00a0e\n\u00a0\nf',
    );
  });

  test('linhasEmBrancoNasPontas_saem', () {
    final markdown = documentToLiteralMarkdown(
      Document.blank()
        ..insert(
          [0],
          [paragraphNode(), paragraphNode(text: 'a'), paragraphNode()],
        ),
    );

    expect(markdown, 'a');
  });

  test('documentoSemTexto_viraVazio', () {
    final markdown = documentToLiteralMarkdown(
      Document.blank()
        ..insert([
          0
        ], [
          paragraphNode(text: '  '),
          TableNode.fromList([
            ['', ''],
          ]).node,
        ]),
    );

    expect(markdown, '');
  });

  test('formatacaoReal_continuaFormatada', () {
    final nos = relidos([
      paragraphNode(
        delta: Delta()
          ..insert('um ')
          ..insert('forte ', attributes: {'bold': true})
          ..insert(r'e C:\x', attributes: {'code': true})
          ..insert(' fim'),
      ),
      TableNode.fromList([
        ['A', '1'],
        ['B', '2'],
      ]).node,
    ]);

    expect(nos.map((no) => no.type), ['paragraph', 'table']);
    expect(textoDe(nos.first), r'um forte e C:\x fim');
    final trechos = nos.first.delta!.whereType<TextInsert>().toList();
    expect(
      trechos.firstWhere((t) => t.text == 'forte').attributes?['bold'],
      true,
    );
    expect(
      trechos.firstWhere((t) => t.text == r'e C:\x').attributes?['code'],
      true,
    );
  });

  test('leituraLiteral_naoCriaLinkNemImagem', () {
    const textos = [
      'veja http://a.com e www.b.com',
      '<http://a.com> <a@b.com>',
      '[x](http://a.com) ![y](z.png) fim',
    ];
    for (final texto in textos) {
      // Markdown sem escape, como o que venha de fora do editor.
      final no = literalMarkdownToDocument(texto).root.children.single;

      expect(no.type, 'paragraph', reason: texto);
      expect(textoDe(no), texto);
      expect(
        no.delta!.whereType<TextInsert>().map((t) => t.attributes?['href']),
        everyElement(isNull),
        reason: texto,
      );
    }
  });

  test('codigoEmLinha_voltaIgual_inclusiveEmCelula', () {
    for (final texto in [r'x![a](b)', r'C:\dir\', r'a\|b', 'a|b', r'a\\|b']) {
      final codigo = Delta()..insert(texto, attributes: {'code': true});
      final tabela = TableNode.fromList([
        ['.', 'z'],
      ]).node;
      tabela.children.first.children.first.updateAttributes(
        {'delta': codigo.toJson()},
      );
      final nos = relidos([paragraphNode(delta: codigo), tabela]);

      expect(nos.map((no) => no.type), ['paragraph', 'table'], reason: texto);
      expect(textoDe(nos.first), texto);
      expect(textoDe(nos.last.children.first.children.first), texto);
    }
  });

  test('codigoComCraseOuVariasLinhas_naoPerdeTexto', () {
    for (final texto in ['`', 'a `b` c', 'um\ndois']) {
      final nos = relidos([
        paragraphNode(
          delta: Delta()..insert(texto, attributes: {'code': true}),
        ),
      ]);

      expect(nos.map(textoDe).join('\n'), texto);
    }
  });

  test('espacosAntesDaQuebra_naoColamPalavras', () {
    String semNbsp(String texto) => texto.replaceAll('\u00a0', ' ');
    for (final texto in ['a  \nb', 'a   \nb', 'a \t\nb']) {
      for (final bloco in blocos.entries) {
        final nos = relidos([bloco.value(texto)]);
        var lido = semNbsp(nos.map(textoDe).join('\n'));
        var escrito = texto.replaceAll('\t', '    ');
        // O leitor apara o fim do título: os espaços ali não importam.
        if (bloco.key == 'heading') {
          lido = lido.replaceAll(RegExp(r' +\n'), '\n');
          escrito = escrito.replaceAll(RegExp(r' +\n'), '\n');
        }

        expect(nos.first.type, bloco.key, reason: texto);
        // Título só tem uma linha: a segunda volta como parágrafo.
        if (bloco.key != 'heading') {
          expect(nos, hasLength(1), reason: '${bloco.key}: $texto');
        }
        expect(lido, escrito, reason: bloco.key);
      }
    }
  });

  test('espacosNoFimDaCelula_naoQuebramATabela', () {
    final tabela = relidos([
      TableNode.fromList([
        ['a  ', 'z'],
      ]).node,
    ]).single;

    expect(tabela.type, 'table');
    expect(textoDe(tabela.children.first.children.first), 'a');
  });

  test('italicoNoMeioDaPalavra_continuaItalico', () {
    for (final bloco in ['italic', 'bold', 'strikethrough']) {
      final nos = relidos([
        paragraphNode(
          delta: Delta()
            ..insert('ab')
            ..insert('cd', attributes: {bloco: true})
            ..insert('ef'),
        ),
      ]);
      final trechos = nos.single.delta!.whereType<TextInsert>().toList();

      expect(textoDe(nos.single), 'abcdef', reason: bloco);
      expect(
        trechos.map((t) => (t.text, t.attributes?[bloco] == true)),
        [('ab', false), ('cd', true), ('ef', false)],
        reason: bloco,
      );
    }
  });

  test('estiloDesligadoNoVizinho_naoMostraMarca', () async {
    for (final desligado in ['italic', 'bold']) {
      // Como o editor faz: `desligado` liga e desliga em `ab` e em `ef`, que
      // ficam com `false` gravado, e só `cd` termina em itálico.
      final editor = EditorState(
        document: Document.blank()
          ..insert([0], [paragraphNode(text: 'abcdef')]),
      );
      Selection trecho(int inicio, int fim) => Selection(
            start: Position(path: [0], offset: inicio),
            end: Position(path: [0], offset: fim),
          );
      if (desligado == 'bold') {
        for (final (inicio, fim) in [(0, 2), (4, 6)]) {
          await editor.toggleAttribute('bold', selection: trecho(inicio, fim));
          await editor.toggleAttribute('bold', selection: trecho(inicio, fim));
        }
        await editor.toggleAttribute('italic', selection: trecho(2, 4));
      } else {
        await editor.toggleAttribute('italic', selection: trecho(0, 6));
        await editor.toggleAttribute('italic', selection: trecho(0, 2));
        await editor.toggleAttribute('italic', selection: trecho(4, 6));
      }
      final original = editor.document.root.children.first.delta!
          .whereType<TextInsert>()
          .toList();
      expect(original.map((t) => t.text), ['ab', 'cd', 'ef']);
      expect(
        original.map((t) => t.attributes).toList(),
        [
          {desligado: false},
          {'italic': true},
          {desligado: false},
        ],
        reason: desligado,
      );

      final markdown = documentToLiteralMarkdown(editor.document);
      final nos = literalMarkdownToDocument(markdown).root.children.toList();
      final trechos = nos.single.delta!.whereType<TextInsert>().toList();

      expect(markdown, 'ab*cd*ef', reason: desligado);
      expect(textoDe(nos.single), 'abcdef', reason: desligado);
      expect(
        trechos.map((t) => (t.text, t.attributes?['italic'] == true)),
        [('ab', false), ('cd', true), ('ef', false)],
        reason: desligado,
      );
    }
  });

  test('vizinhoComEstiloDesligado_contaComoTextoSemMarcacao', () {
    // O codificador usado fora da gravação literal também não deve tratar
    // `false` como marcação ao escolher a marca do itálico.
    for (final desligado in [
      'bold',
      'italic',
      'strikethrough',
      'underline',
      'code',
    ]) {
      final markdown = DeltaMarkdownEncoder().convert(
        Delta()
          ..insert('ab', attributes: {desligado: false})
          ..insert('cd', attributes: {'italic': true})
          ..insert('ef', attributes: {desligado: false, 'href': null}),
      );

      expect(markdown, 'ab*cd*ef', reason: desligado);
    }
  });

  test('itensNumerados_saemEmSequencia', () {
    final markdown = documentToLiteralMarkdown(
      Document.blank()
        ..insert([
          0
        ], [
          numberedListNode(delta: Delta()..insert('a')),
          numberedListNode(delta: Delta()..insert('b')),
        ]),
    );

    expect(markdown, '1. a\n2. b');
  });

  test('estilosVizinhos_semEspaco_naoDeixamMarcaAMostra', () {
    // Casos da revisão final: trechos colados que dividem um estilo.
    final casos = <(Delta, String)>[
      (
        Delta()
          ..insert('aa', attributes: {'bold': true})
          ..insert('bb', attributes: {'bold': true, 'strikethrough': true}),
        '**aa~~bb~~**',
      ),
      (
        Delta()
          ..insert('aa', attributes: {'italic': true, 'strikethrough': true})
          ..insert('bb', attributes: {'italic': true}),
        '_~~aa~~bb_',
      ),
      (
        Delta()
          ..insert('x', attributes: {'bold': true, 'code': true})
          ..insert('y', attributes: {'bold': true}),
        '**`x`y**',
      ),
      // Mesmo estilo, cor diferente: a cor não vai para o Markdown.
      (
        Delta()
          ..insert('ab', attributes: {'bold': true, 'font_color': '0xffff0000'})
          ..insert('cd',
              attributes: {'bold': true, 'font_color': '0xff0000ff'}),
        '**abcd**',
      ),
    ];
    for (final (delta, esperado) in casos) {
      final markdown = documentToLiteralMarkdown(
        Document.blank()..insert([0], [paragraphNode(delta: delta)]),
      );
      final relido = relidos([paragraphNode(delta: delta)]).single;

      expect(markdown, esperado);
      expect(assinatura(relido.delta!), assinatura(delta), reason: esperado);
    }
  });

  test('estiloQueOCommonMarkNaoAbre_saiENaoMudaOTexto', () {
    // `ab**(cd)**ef`: o negrito não abre entre letra e pontuação. Sai o
    // negrito, fica o texto.
    final negrito = Delta()
      ..insert('ab')
      ..insert('(cd)', attributes: {'bold': true})
      ..insert('ef');
    expect(
      documentToLiteralMarkdown(
        Document.blank()..insert([0], [paragraphNode(delta: negrito)]),
      ),
      'ab(cd)ef',
    );

    // Negrito e tachado abrindo juntos no meio da palavra: o `**` encosta no
    // `~~` e não abre. Sai um dos dois, e o outro volta.
    final juntos = Delta()
      ..insert('x')
      ..insert('aa', attributes: {'bold': true, 'strikethrough': true})
      ..insert('y');
    final relido = relidos([paragraphNode(delta: juntos)]).single;
    final estilos = estilosPorCaractere(relido.delta!);
    expect(textoDe(relido), 'xaay');
    expect(estilos[1], isNotEmpty);
    expect(estilos[1], estilos[2]);
    expect(estilos[1].length, 1);

    // A formatação do resto do bloco não se perde com a borda impossível.
    final resto = Delta()
      ..insert('um ')
      ..insert('forte', attributes: {'bold': true})
      ..insert(' e ab')
      ..insert('(cd)', attributes: {'italic': true})
      ..insert(' fim');
    final trechos =
        relidos([paragraphNode(delta: resto)]).single.delta!.toList();
    expect(trechos.map((t) => (t as TextInsert).text).join(),
        'um forte e ab(cd) fim');
    expect(
      trechos
          .whereType<TextInsert>()
          .singleWhere((t) => t.text == 'forte')
          .attributes?['bold'],
      true,
    );
  });

  group('fuzz de estilos vizinhos', () {
    const negrito = 1, italico = 2, tachado = 4, codigo = 8;
    Map<String, Object>? atributos(int bits) => bits == 0
        ? null
        : {
            if (bits & negrito != 0) 'bold': true,
            if (bits & italico != 0) 'italic': true,
            if (bits & tachado != 0) 'strikethrough': true,
            if (bits & codigo != 0) 'code': true,
          };

    // Os outros estilos tratam o código como pontuação, e ele não tem regra
    // de borda. Itálico que muda junto do negrito numa borda sem espaço fica
    // de fora: `*` gruda no `**` (`***` muda de sentido) e `_` não vale no
    // meio da palavra.
    bool exprimivel(String? esquerda, String? direita, int antes, int depois) {
      final fecha = antes & ~depois, abre = depois & ~antes;
      bool borda(String? c) => c == null || c.trim().isEmpty;
      bool pontuacao(String? c) =>
          c != null && RegExp(r'^[\p{P}\p{S}]$', unicode: true).hasMatch(c);
      if ((fecha | abre) & italico != 0 &&
          (antes | depois) & negrito != 0 &&
          !borda(esquerda) &&
          !borda(direita)) {
        return false;
      }
      List<int> marcas(int bits) => [
            if (bits & (negrito | italico) == negrito | italico)
              negrito | italico
            else ...[
              if (bits & negrito != 0) negrito,
              if (bits & italico != 0) italico,
            ],
            if (bits & tachado != 0) tachado,
            if (bits & codigo != 0) codigo,
          ];
      final cadeia = [
        for (final marca in marcas(fecha).reversed) (marca, false),
        for (final marca in marcas(abre)) (marca, true),
      ];
      for (var i = 0; i < cadeia.length; i++) {
        final (marca, abreMarca) = cadeia[i];
        if (marca == codigo) continue;
        final antesDela = i == 0 ? esquerda : '*';
        final depoisDela = i == cadeia.length - 1 ? direita : '*';
        if (abreMarca &&
            (borda(depoisDela) ||
                (pontuacao(depoisDela) &&
                    !borda(antesDela) &&
                    !pontuacao(antesDela)))) {
          return false;
        }
        if (!abreMarca &&
            (borda(antesDela) ||
                (pontuacao(antesDela) &&
                    !borda(depoisDela) &&
                    !pontuacao(depoisDela)))) {
          return false;
        }
      }
      return true;
    }

    var total = 0, estiloPerdido = 0, exprimiveis = 0;
    void conferir(List<(String, int)> trechos) {
      final delta = Delta();
      for (final (texto, bits) in trechos) {
        delta.insert(texto, attributes: atributos(bits));
      }
      final markdown = documentToLiteralMarkdown(
        Document.blank()..insert([0], [paragraphNode(delta: delta)]),
      );
      final nos = literalMarkdownToDocument(markdown).root.children.toList();
      final caso = '${trechos.map((t) => '${t.$1}:${t.$2}').join(' ')} '
          '→ $markdown';
      total++;

      // O texto volta sempre igual, e nenhum caractere ganha estilo.
      expect(nos, hasLength(1), reason: caso);
      expect(textoDe(nos.single), delta.toPlainText(), reason: caso);
      final original = estilosPorCaractere(delta);
      final lido = estilosPorCaractere(nos.single.delta!);
      for (var i = 0; i < original.length; i++) {
        for (final estilo in lido[i].split('')) {
          expect(original[i], contains(estilo), reason: caso);
        }
      }

      var ok = true;
      for (var i = 0; i <= trechos.length; i++) {
        final esquerda = i == 0 ? null : trechos[i - 1].$1;
        final direita = i == trechos.length ? null : trechos[i].$1;
        ok &= exprimivel(
          esquerda?.substring(esquerda.length - 1),
          direita?.substring(0, 1),
          i == 0 ? 0 : trechos[i - 1].$2,
          i == trechos.length ? 0 : trechos[i].$2,
        );
      }
      if (ok) {
        exprimiveis++;
        // Onde o CommonMark consegue, o estilo também volta igual.
        expect(assinatura(nos.single.delta!), assinatura(delta), reason: caso);
      } else if (assinatura(nos.single.delta!) != assinatura(delta)) {
        estiloPerdido++;
      }
    }

    // Antes e depois: nada, espaço, letra (meio da palavra) e pontuação.
    const contextos = [
      ('', ''),
      ('x ', ' y'),
      ('x', 'y'),
      ('(', ')'),
      ('x.', '.y')
    ];
    List<(String, int)> comContexto(
            (String, String) contexto, List<(String, int)> meio) =>
        [
          if (contexto.$1.isNotEmpty) (contexto.$1, 0),
          ...meio,
          if (contexto.$2.isNotEmpty) (contexto.$2, 0),
        ];

    test('pares', () {
      const textos = ['aa', '(b)', 'c.', 'e f'];
      for (final contexto in contextos) {
        for (var a = 0; a < 16; a++) {
          for (var b = 0; b < 16; b++) {
            for (final ta in textos) {
              for (final tb in textos) {
                conferir(comContexto(contexto, [(ta, a), (tb, b)]));
              }
            }
          }
        }
      }
      expect(total, 20480);
      // Registro (LEIAME): 7.097 pares exprimíveis voltam iguais; dos outros,
      // 6.164 perdem algum estilo (nunca texto).
      expect(exprimiveis, 7097);
      expect(estiloPerdido, 6164);
    });

    test('trios', () {
      total = 0;
      estiloPerdido = 0;
      exprimiveis = 0;
      for (final contexto in [contextos[0], contextos[2]]) {
        for (var a = 0; a < 16; a++) {
          for (var b = 0; b < 16; b++) {
            for (var c = 0; c < 16; c++) {
              conferir(
                  comContexto(contexto, [('aa', a), ('bb', b), ('cc', c)]));
              conferir(comContexto(contexto, [('a(', a), ('b', b), ('.c', c)]));
            }
          }
        }
      }
      expect(total, 16384);
      expect(exprimiveis, greaterThan(0));
    });
  });
}

/// Cada caractere visível seguido das iniciais dos estilos ligados nele.
String assinatura(Delta delta) {
  final saida = StringBuffer();
  final estilos = estilosPorCaractere(delta);
  final visiveis = delta
      .toPlainText()
      .split('')
      .where((caractere) => caractere.trim().isNotEmpty)
      .toList();
  for (var i = 0; i < visiveis.length; i++) {
    saida.write('${visiveis[i]}${estilos[i]};');
  }
  return saida.toString();
}

/// As iniciais dos estilos de cada caractere visível de [delta].
List<String> estilosPorCaractere(Delta delta) => [
      for (final trecho in delta.whereType<TextInsert>())
        for (final caractere in trecho.text.split(''))
          if (caractere.trim().isNotEmpty)
            [
              for (final (chave, inicial) in [
                ('bold', 'B'),
                ('italic', 'I'),
                ('strikethrough', 'S'),
                ('code', 'C'),
              ])
                if (trecho.attributes?[chave] == true) inicial,
            ].join(),
    ];
