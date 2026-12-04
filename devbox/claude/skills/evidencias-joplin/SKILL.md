---
name: evidencias-joplin
description: Registrar no Joplin as evidências de testes (screenshots do browser ou do emulador, resultado de builds) depois de testar uma funcionalidade.
---

# Evidências de teste no Joplin

> Rascunho. O Anderson ainda vai definir a organização (nota do projeto ou nota da
> tarefa, a depender do projeto). Até lá, siga as regras abaixo.

## Quando usar

Depois de testar algo que o Anderson vai querer ver: uma tela nova, um bug
corrigido, um build Android instalado no emulador.

## Como

1. Tire a screenshot:
   - browser: ferramenta de screenshot do MCP `playwright` (arquivo em
     `/workspace/.artifacts/playwright/`)
   - Android: `android shot` (arquivo em `/workspace/.artifacts/android/`)
2. Ache a nota de destino no Joplin pelo MCP `joplin` (`search_notes`):
   - procure a nota do projeto no caderno `*Projetos` pelo nome do projeto;
   - se a tarefa tiver nota própria em `**Pŕoximas Tarefas`, use essa.
   - Se não achar, **não crie cadernos**: pergunte ao Anderson onde registrar.
3. Anexe a imagem na nota e acrescente no fim da nota uma seção curta:

   ```
   ### <data> - <o que foi testado>
   - commit: <hash curto> (<repo>)
   - resultado: ok / falhou (<motivo>)
   - <imagem anexada>
   ```

4. Nunca apague nem reescreva o conteúdo existente da nota; só acrescente.
5. Nunca abra notas com as tags `credenciais`, `dados bancarios`, `documentos`.
