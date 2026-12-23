# Cópia local do appflowy_editor (FollowUp)

## Origem

- Pacote `appflowy_editor` 6.2.0, publicado no pub.dev em 2025-12-08.
- Projeto original: <https://github.com/AppFlowy-IO/appflowy-editor>.

## Licença

O pacote original tem licença dupla (AGPL-3.0 ou MPL-2.0). Esta cópia é usada e
distribuída sob a **MPL-2.0**. O arquivo `LICENSE` original é mantido sem
alterações.

## Alterações em relação ao original

Toda mudança nesta cópia precisa ser registrada aqui.

| Arquivo | Alteração | Motivo |
|---|---|---|
| `lib/src/editor/editor_component/service/ime/delta_input_service.dart` | `DeltaTextInputService` ganhou `onFocusReceived() => false`. | O Flutter 3.50 acrescentou esse membro a `TextInputClient`; sem ele o pacote não compila. |
| `lib/src/plugins/markdown/encoder/document_markdown_encoder.dart` | Blocos de topo saem separados por uma linha em branco; itens seguidos de uma mesma lista (marcador, numerada ou de tarefas) ficam juntos; parágrafo vazio não gera saída. Filhos aninhados e células de tabela não mudam, nem o uso com `lineBreak` preenchido. | Sem a separação, ao reler o Markdown o parágrafo depois de citação ou lista grudava nela, e o `---` depois de um parágrafo virava título. |
| `lib/src/plugins/markdown/decoder/parser/markdown_table_parser.dart` | Tabela só com o cabeçalho (uma linha) passa a ser lida. | O original a descartava: a tabela de uma linha sumia na releitura do Markdown. |
| `pubspec.yaml` | `device_info_plus` de `^11.0.0` para `^13.0.0` e `file_picker` de `^10.2.0` para `^13.0.0`. | As versões antigas exigem `win32` 5, e o `flutter_secure_storage ^11` do app exige `win32` 6: o `pub get` do app não resolvia. |
| `lib/src/editor/util/file_picker/file_picker_impl.dart` e `file_picker_service.dart` | Chamadas adaptadas à API do `file_picker` 13; saiu o `saveFile`, sem uso no pacote, e os parâmetros que deixaram de existir. | Acompanha a troca de versão do `file_picker`. |
| `lib/src/editor/block_component/image_block_component/image_upload_widget.dart` | No navegador, os bytes da imagem vêm de `readAsBytes()`. | O `file_picker` 13 removeu `withData` e `PlatformFile.bytes`. |
| `example/` | Pasta removida. | Dependia do `file_picker` antigo, fazia o `flutter pub get` da cópia falhar e não é usada pelo app. |
| `documentation/` | Pasta removida (cerca de 12 MB de imagens e textos). Os links e imagens relativos do `README.md` que apontam para ela deixam de funcionar. | O app não usa nada da pasta, e a MPL-2.0 exige manter a licença e os avisos, não a documentação. |
| `test/plugins/markdown/document_markdown_test.dart` | Saída esperada com as linhas em branco. | Acompanha a correção do encoder. |
| `test/plugins/markdown/encoder/document_markdown_encoder_test.dart` | Saída esperada com as linhas em branco. | Acompanha a correção do encoder. |
| `test/ida_volta_markdown_test.dart` | Arquivo novo. | Testa a ida e volta do Markdown. |
| `lib/src/plugins/markdown/encoder/literal_markdown.dart` (exportado em `plugins.dart`) | Arquivo novo: `documentToLiteralMarkdown`, que grava o que foi digitado como texto (marcação escapada com `\`), troca o recuo por U+00A0 e a linha em branco por um parágrafo com U+00A0, junta a célula numa linha e numera os itens em sequência. | O comentário de etapa do FollowUp é escrito num editor visual: texto como `[DB]: x`, `<Config>` ou `R$` sumia ou mudava na releitura. |
| `lib/src/plugins/markdown/encoder/document_markdown_encoder.dart` | Bloco só com U+00A0 não é mais descartado como vazio. | `trim()` trata U+00A0 como espaço, e a linha em branco se perdia. |
| `lib/src/plugins/markdown/decoder/document_markdown_decoder.dart` e `document_markdown.dart` | Opção `literal` (usada por `literalMarkdownToDocument`, em `literal_markdown.dart`): GFM sem o link automático, sem `[x](y)`, imagem ou `<endereço>`, e sem o ajuste de imagens do texto. O padrão não muda. | Comentário não tem link nem imagem: o link automático alterava endereços digitados (`__health__` virava `health`). |
| `lib/src/plugins/markdown/encoder/delta_markdown_encoder.dart` | Itálico encostado numa letra ou número de texto sem marcação sai com `*`; nos demais casos continua `_`. | `_` não vale no meio de uma palavra no CommonMark: `ab_cd_ef` aparecia com os sublinhados. |
| `test/markdown_literal_test.dart` | Arquivo novo. | Testa a ida e volta do texto literal. |

## Ajuste fora desta pasta

O `keyboard_height_plugin` 0.1.5, dependência do editor, não compila no Android
com o AGP 9 (`compileSdk 31` e fontes Kotlin ignoradas). O contorno está em
`android/build.gradle.kts` do app. A versão 0.3.0 do plugin também não compilou.

## Testes

```bash
cd packages/appflowy_editor
flutter pub get
flutter test
```

O `.gitignore` desta pasta cobre o que os testes geram, e o
`analysis_options.yaml` já exclui `build/**` (o `flutter pub get` acrescentaria a
linha).

A pasta `packages/**` fica fora do `flutter analyze` do app.

## Repositório público

<https://github.com/VeigaGustavo/appflowy_editor-followup>
