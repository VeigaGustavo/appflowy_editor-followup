# appflowy_editor (cópia alterada para o FollowUp)

Cópia do pacote Flutter [`appflowy_editor`](https://pub.dev/packages/appflowy_editor) **6.2.0**, do projeto
[AppFlowy-IO/appflowy-editor](https://github.com/AppFlowy-IO/appflowy-editor), com alterações usadas pelo
editor de comentários do FollowUp.

Este repositório existe para publicar o código-fonte das alterações, como pede a licença MPL-2.0.
Para usar o editor em outro projeto, prefira o pacote original.

## O que mudou

A lista completa de alterações, arquivo por arquivo, está no [LEIAME.md](LEIAME.md). Em resumo:

- compatibilidade com o Flutter 3.50;
- leitura e gravação de Markdown "literal": o texto digitado volta idêntico ao reabrir
  (`documentToLiteralMarkdown` / `literalMarkdownToDocument`);
- correções no Markdown de tabelas, listas e estilos vizinhos;
- dependências `device_info_plus` e `file_picker` atualizadas.

As pastas `example/` e `documentation/` do original foram removidas.

## Testes

```bash
flutter pub get
flutter test
```

## Licença

O original tem licença dupla (AGPL-3.0 ou MPL-2.0). Esta cópia é distribuída sob a **MPL-2.0**.
O arquivo [LICENSE](LICENSE) original é mantido.
