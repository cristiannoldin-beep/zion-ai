> Padrão de commits (Conventional Commits sem emoji), validado pelo hook `hooks/commit-msg.sh`. Não use emojis no título do commit; mantenha também o corpo sem emojis. Use `rtk git ...` para operações Git e `rtk gh ...` para operações do GitHub. Faça commit sob pedido. Para pull, use `rtk git pull --ff-only --no-autostash`. Em caso de divergência ou risco de sobrescrita, aguarde a decisão do usuário. Pergunte antes de push, PR ou merge, salvo quando a operação já tiver sido solicitada.

## Identidade do Git

Use sempre `ze-fernando` como `user.name` e `zefernando.dev@gmail.com` como `user.email` ao criar commits.

Antes de criar um commit em um projeto que usa o zion-ai, aplique a identidade no repositório atual:

```sh
rtk git config --local user.name ze-fernando
rtk git config --local user.email zefernando.dev@gmail.com
```

## Formato

```
tipo: Short description

Optional body: impact, reasons and notes for the future

Optional footer: reviewer and card (ex.: Refs #133)
```

- Sempre em **inglês**
- Primeira linha com no máximo 4 palavras. Os detalhes vão no corpo
- Links completos, sem encurtador
- Sem rodapé de IA (`Co-Authored-By`, `Generated with`)

## Tipos

| Tipo | Quando |
| ---- | ------ |
| `init` | Commit inicial |
| `feat` | Novo recurso |
| `fix` | Correção de bug |
| `docs` | Documentação |
| `test` | Testes |
| `build` | Build e dependências |
| `perf` | Performance |
| `style` | Formatação e lint |
| `refactor` | Refatoração sem mudar comportamento |
| `chore` | Configuração e manutenção |
| `ci` | CI e infraestrutura |
| `raw` | Configuração, dados e parâmetros |
| `cleanup` | Limpeza de código |
| `remove` | Exclusão de arquivos ou recursos |

## Exemplos

```
init: Initial commit
feat: Login page
fix: Infinite loop
ci: Validate checks
refactor: User module
```
