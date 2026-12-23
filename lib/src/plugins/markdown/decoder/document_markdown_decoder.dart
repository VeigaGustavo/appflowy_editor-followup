import 'dart:convert';

import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:appflowy_editor/src/plugins/markdown/decoder/custom_syntaxes/underline_syntax.dart';
import 'package:collection/collection.dart';
import 'package:markdown/markdown.dart' as md;

import 'custom_syntaxes/formula_syntax.dart';

class DocumentMarkdownDecoder extends Converter<String, Document> {
  DocumentMarkdownDecoder({
    this.markdownElementParsers = const [],
    this.inlineSyntaxes = const [],
    this.literal = false,
  });

  final List<CustomMarkdownParser> markdownElementParsers;
  final List<md.InlineSyntax> inlineSyntaxes;

  /// Leitura sem link nem imagem: nem o automático de endereços, nem `[x](y)`
  /// ou `<endereço>`, que continuam sendo texto (acréscimo do FollowUp).
  final bool literal;

  /// O GFM sem o link automático.
  static final _semLinkAutomatico = md.ExtensionSet(
    md.ExtensionSet.gitHubFlavored.blockSyntaxes,
    md.ExtensionSet.gitHubFlavored.inlineSyntaxes
        .where((sintaxe) => sintaxe is! md.AutolinkExtensionSyntax)
        .toList(),
  );

  @override
  Document convert(String input) {
    // As regras de [_formatMarkdown] são para imagens.
    final formattedMarkdown = literal ? input : _formatMarkdown(input);
    final List<md.Node> mdNodes = md.Document(
      extensionSet:
          literal ? _semLinkAutomatico : md.ExtensionSet.gitHubFlavored,
      inlineSyntaxes: [
        // Antes das padrão: o `[` e o `<` de um endereço viram texto.
        if (literal) ...[
          md.TextSyntax(r'!?\['),
          md.TextSyntax(r'<(?=[a-zA-Z][\w+.-]+:[^\s<>]*>|[^\s<>@]+@[^\s<>]+>)'),
        ],
        ...inlineSyntaxes,
        FormulaInlineSyntax(),
        UnderlineInlineSyntax(),
      ],
      encodeHtml: false,
    ).parse(formattedMarkdown);

    final document = Document.blank();
    final nodes = mdNodes
        .map((e) => _parseNode(e))
        .nonNulls
        .flattened
        .toList(growable: false); // avoid lazy evaluation
    if (nodes.isNotEmpty) {
      document.insert([0], nodes);
    }

    return document;
  }

  // handle node itself and its children
  List<Node> _parseNode(md.Node mdNode) {
    List<Node> nodes = [];

    for (final parser in markdownElementParsers) {
      nodes = parser.transform(
        mdNode,
        markdownElementParsers,
      );

      if (nodes.isNotEmpty) {
        break;
      }
    }

    if (nodes.isEmpty) {
      AppFlowyEditorLog.editor.debug(
        'empty result from node: $mdNode, text: ${mdNode.textContent}',
      );
    }

    return nodes;
  }

  String _formatMarkdown(String markdown) {
    // Rule 1: single '\n' between text and image, add double '\n'
    String result = markdown.replaceAllMapped(
      RegExp(r'([^\n])\n!\[([^\]]*)\]\(([^)]+)\)', multiLine: true),
      (match) {
        final text = match[1] ?? '';
        final altText = match[2] ?? '';
        final url = match[3] ?? '';
        return '$text\n\n![$altText]($url)';
      },
    );

    // Rule 2: without '\n' between text and image, add double '\n'
    result = result.replaceAllMapped(
      RegExp(r'([^\n])!\[([^\]]*)\]\(([^)]+)\)'),
      (match) => '${match[1]}\n\n![${match[2]}](${match[3]})',
    );

    // Add another rules here.

    return result;
  }
}
