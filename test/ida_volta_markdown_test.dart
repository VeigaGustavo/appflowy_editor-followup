import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter_test/flutter_test.dart';

const entrada = '''# Título

Texto com **negrito**, *itálico* e ~~tachado~~.
Segunda linha do mesmo parágrafo.

- item um
- item dois

1. primeiro
2. segundo

| IP | Porta | Serviço |
|---|---|---|
| 10.0.0.1 | 443 | **web** |
| 10.0.0.2 | 22 | ssh |

> citação

`código` em linha
''';

List<String> tipos(Document documento) =>
    documento.root.children.map((no) => no.type).toList();

Document idaEVolta(String markdown) =>
    markdownToDocument(documentToMarkdown(markdownToDocument(markdown)));

void main() {
  test('idaEVolta_preservaTiposDeBloco', () {
    expect(tipos(idaEVolta(entrada)), [
      'heading',
      'paragraph',
      'bulleted_list',
      'bulleted_list',
      'numbered_list',
      'numbered_list',
      'table',
      'quote',
      'paragraph',
    ]);
  });

  test('paragrafosSeparadosPorLinhaEmBranco', () {
    expect(
      documentToMarkdown(markdownToDocument('a\n\nb')),
      contains('a\n\nb'),
    );
  });

  test('quebraSimplesDentroDoParagrafo', () {
    final documento = idaEVolta('aaaa\nAaaa\naaaa');

    expect(tipos(documento), ['paragraph']);
    expect(
      documento.root.children.single.delta?.toPlainText(),
      'aaaa\nAaaa\naaaa',
    );
  });

  test('itensDaMesmaListaFicamSemLinhaEmBranco', () {
    const listas = '- um\n- dois\n\n1. tres\n2. quatro';

    // O segundo item numerado sai como "1.": o decodificador não guarda o número.
    expect(
      documentToMarkdown(markdownToDocument(listas)),
      '* um\n* dois\n\n1. tres\n1. quatro\n',
    );
  });

  test('celulasDaTabelaNaoGanhamLinhaEmBranco', () {
    const tabela = '| a | b |\n|---|---|\n| 1 | 2 |';

    expect(
      documentToMarkdown(markdownToDocument(tabela)),
      '|a|b|\n|-|-|\n|1|2|',
    );
  });

  test('paragrafoVazioNaoDuplicaALinhaEmBranco', () {
    final documento = Document.blank()
      ..insert(
        [0],
        [paragraphNode(text: 'a'), paragraphNode(), paragraphNode(text: 'b')],
      );

    expect(documentToMarkdown(documento), 'a\n\nb\n');
  });

  test('idaEVolta_preservaDivisorEListaDeTarefas', () {
    final documento = idaEVolta(
      'antes\n\n---\n\n- [ ] aberta\n- [x] feita\n\ndepois',
    );

    expect(tipos(documento), [
      'paragraph',
      'divider',
      'todo_list',
      'todo_list',
      'paragraph',
    ]);
    expect(
      documento.root.children
          .where((no) => no.type == 'todo_list')
          .map((no) => no.attributes['checked']),
      [false, true],
    );
  });

  test('idaEVolta_preservaTabelaDeUmaLinhaSo', () {
    final documento = Document.blank()
      ..insert([0], [
        TableNode.fromList([
          ['a'],
          ['b'],
        ]).node,
      ]);

    final relido = markdownToDocument(documentToMarkdown(documento));

    expect(relido.root.children.map((no) => no.type), ['table']);
  });
}
