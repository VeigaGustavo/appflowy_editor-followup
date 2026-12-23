import 'dart:convert';

import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:collection/collection.dart';

class DocumentMarkdownEncoder extends Converter<Document, String> {
  DocumentMarkdownEncoder({
    this.parsers = const [],
    this.lineBreak = '',
  });

  final List<NodeParser> parsers;
  final String lineBreak;

  @override
  String convert(Document input) {
    // Só os blocos de topo da página levam linha em branco entre si: células de
    // tabela e filhos aninhados continuam sendo apenas concatenados.
    return _codificar(
      input,
      separarBlocos: lineBreak.isEmpty && input.root.type == PageBlockKeys.type,
    );
  }

  static final _vazio = RegExp(r'^[ \t\r\n]*$');

  String _codificar(Document input, {required bool separarBlocos}) {
    final buffer = StringBuffer();
    Node? anterior;
    var anteriorTerminaEmNovaLinha = false;
    for (final node in input.root.children) {
      NodeParser? parser = parsers.firstWhereOrNull(
        (element) => element.id == node.type,
      );
      if (parser != null) {
        final bloco = parser.transform(node, this);
        if (separarBlocos) {
          // Parágrafo vazio não gera bloco em Markdown.
          // (U+00A0 não conta como vazio: é linha em branco de propósito.)
          if (_vazio.hasMatch(bloco)) continue;
          if (anterior != null) {
            if (!anteriorTerminaEmNovaLinha) buffer.write('\n');
            if (!_mesmaLista(anterior, node)) buffer.write('\n');
          }
          anterior = node;
          anteriorTerminaEmNovaLinha = bloco.endsWith('\n');
        }
        buffer.write(bloco);
        if (lineBreak.isNotEmpty && node.id != input.root.children.last.id) {
          buffer.write(lineBreak);
        }
      }
    }
    return buffer.toString();
  }

  /// Itens seguidos de uma mesma lista ficam juntos: uma linha em branco entre
  /// eles tornaria a lista "solta" na releitura.
  bool _mesmaLista(Node anterior, Node atual) =>
      anterior.type == atual.type &&
      const [
        BulletedListBlockKeys.type,
        NumberedListBlockKeys.type,
        TodoListBlockKeys.type,
      ].contains(atual.type);

  String convertNodes(
    List<Node> nodes, {
    bool withIndent = false,
  }) {
    final result = _codificar(
      Document(root: pageNode(children: nodes)),
      separarBlocos: false,
    );
    if (result.isNotEmpty && withIndent) {
      return result
          .split('\n')
          .map((e) => e.isNotEmpty ? '\t$e' : e)
          .join('\n');
    }
    return result;
  }
}
