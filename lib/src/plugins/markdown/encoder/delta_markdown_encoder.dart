import 'dart:convert';

import 'package:appflowy_editor/appflowy_editor.dart';

/// A [Delta] encoder that encodes a [Delta] to Markdown.
///
/// Only support inline styles, like bold, italic, underline, strike, code.
class DeltaMarkdownEncoder extends Converter<Delta, String> {
  @override
  String convert(Delta input) {
    final buffer = StringBuffer();
    final ops = input.toList();
    for (var i = 0; i < ops.length; i++) {
      final op = ops[i];
      if (op is TextInsert) {
        final attributes = op.attributes;
        if (attributes != null) {
          final formula = attributes[BuiltInAttributeKey.formula] ?? '';
          // `_` não vale encostado numa letra do texto vizinho, e `*` se
          // funde com o negrito vizinho: cada um no seu caso (acréscimo do
          // FollowUp).
          final italic = _touchesWord(ops, i) ? '*' : '_';
          buffer.write(_prefixSyntax(attributes, italic));
          if (formula.isNotEmpty) {
            buffer.write(formula);
          } else {
            buffer.write(op.text);
          }
          buffer.write(_suffixSyntax(attributes, italic));
        } else {
          buffer.write(op.text);
        }
      }
    }
    return buffer.toString();
  }

  static final _startsWithWord = RegExp(r'^[\p{L}\p{N}]', unicode: true);
  static final _endsWithWord = RegExp(r'[\p{L}\p{N}]$', unicode: true);

  /// Há letra ou número de um trecho sem marcação colado em `ops[i]`.
  bool _touchesWord(List<TextOperation> ops, int i) {
    bool plain(int j, RegExp word) {
      if (j < 0 || j >= ops.length) return false;
      final op = ops[j];
      return op is TextInsert &&
          !temMarcacao(op.attributes) &&
          word.hasMatch(op.text);
    }

    return plain(i - 1, _endsWithWord) || plain(i + 1, _startsWithWord);
  }

  /// [atributos] gera alguma marcação no Markdown. O editor grava `false` ao
  /// desligar um estilo, e o trecho continua sem marcação (acréscimo do
  /// FollowUp).
  static bool temMarcacao(Attributes? atributos) {
    if (atributos == null) {
      return false;
    }
    return [
          BuiltInAttributeKey.bold,
          BuiltInAttributeKey.italic,
          BuiltInAttributeKey.strikethrough,
          BuiltInAttributeKey.underline,
          BuiltInAttributeKey.code,
        ].any((chave) => atributos[chave] == true) ||
        atributos[BuiltInAttributeKey.href] != null ||
        atributos[BuiltInAttributeKey.formula] != null;
  }

  String _prefixSyntax(Attributes attributes, String italic) {
    var syntax = '';

    if (attributes[BuiltInAttributeKey.bold] == true &&
        attributes[BuiltInAttributeKey.italic] == true) {
      syntax += '***';
    } else if (attributes[BuiltInAttributeKey.bold] == true) {
      syntax += '**';
    } else if (attributes[BuiltInAttributeKey.italic] == true) {
      syntax += italic;
    }

    if (attributes[BuiltInAttributeKey.strikethrough] == true) {
      syntax += '~~';
    }
    if (attributes[BuiltInAttributeKey.underline] == true) {
      syntax += '<u>';
    }
    if (attributes[BuiltInAttributeKey.code] == true) {
      syntax += '`';
    }

    if (attributes[BuiltInAttributeKey.href] != null) {
      syntax += '[';
    }

    if (attributes[BuiltInAttributeKey.formula] != null) {
      syntax += r'$';
    }

    return syntax;
  }

  String _suffixSyntax(Attributes attributes, String italic) {
    var syntax = '';

    if (attributes[BuiltInAttributeKey.href] != null) {
      syntax += '](${attributes[BuiltInAttributeKey.href]})';
    }

    if (attributes[BuiltInAttributeKey.code] == true) {
      syntax += '`';
    }

    if (attributes[BuiltInAttributeKey.underline] == true) {
      syntax += '</u>';
    }

    if (attributes[BuiltInAttributeKey.strikethrough] == true) {
      syntax += '~~';
    }

    if (attributes[BuiltInAttributeKey.bold] == true &&
        attributes[BuiltInAttributeKey.italic] == true) {
      syntax += '***';
    } else if (attributes[BuiltInAttributeKey.bold] == true) {
      syntax += '**';
    } else if (attributes[BuiltInAttributeKey.italic] == true) {
      syntax += italic;
    }

    if (attributes[BuiltInAttributeKey.formula] != null) {
      syntax += r'$';
    }

    return syntax;
  }
}
