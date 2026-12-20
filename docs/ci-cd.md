# CI/CD — GitHub Actions com self-hosted runner

## Escopo

Esta política orienta os projetos de aplicação que precisam de testes em PR e deploy. **Os repositórios ai-docs e dotfiles são exceções: usam validação local, sem workflows de CI, Dockerfile ou containers de testes.** Não adicionar pipeline a eles como requisito de qualidade.

Um projeto pode estar em conformidade em qualquer um destes estados: CI configurado conforme esta política, ou ausência intencional de CI com validação local documentada. A ausência de workflow não é falha por si só. Projetos de estudo, protótipos e repositórios de documentação podem permanecer sem CI. Repositórios em `Code/taxtation` ficam fora deste inventário e desta regra.

O instalador de runner compartilhado mantido no ai-docs prepara a máquina para os outros projetos da organização; não constitui CI do próprio ai-docs. O módulo `containers` dos dotfiles instala Docker para uso do desenvolvedor, não para testar os dotfiles.

## Regra central

Testar localmente antes do merge e fazer deploy depois do merge.

- Testes unitários, de integração, cobertura e E2E executam localmente antes do commit ou push.
- O CI executa exclusivamente o deploy após `push` na `main`; não repete testes.
- O hook local bloqueia commits quando a validação configurada falha.
- Cada projeto deve expor um comando único de validação local, como `scripts/validate-local.sh`, que execute lint, testes, cobertura e E2E aplicáveis.
- O executor do deploy usa GitHub Actions ou CircleCI, conforme a configuração do projeto.
- Se o deploy hospedado não puder iniciar por falta de crédito/cota, a contingência é executar o deploy no runner local. Falha real do deploy não aciona essa troca.
- Adapte comandos e publicação à stack real. Não crie testes fictícios nem marque etapas ausentes como aprovadas.

## Preparação do computador

Requisitos: computador ligado e conectado à internet, Git e Docker funcionando e GitHub Actions Runner instalado como serviço. Não é necessário contratar VPS.

O `setup.sh` instala o runner como parte do fluxo padrão no Linux, após mostrar o plano e obter confirmação (`--yes` também autoriza a instalação). `--list` não altera a máquina. Em outras plataformas, informa que a instalação automática do runner não está disponível.

O registro é compartilhado pela organização `Zion-codes`, não vinculado à chave SSH. Autentique o `gh` em `github.com` como `ze-fernando`, com permissão administrativa de runners. O setup verifica que o grupo `Default` não permite repositórios públicos, consulta o pacote oficial pela API, verifica SHA-256 e obtém um token temporário de registro. Não registra em nome de outra conta nem substitui registro existente de outra organização.

O serviço usa a conta dedicada `ai-docs-runner`, com arquivos em `/var/lib/ai-docs-runner`, sem compartilhar a autenticação persistente do `gh` do desenvolvedor. A conta entra no grupo `docker`, que equivale a acesso privilegiado ao host. Docker e os requisitos do sistema devem estar instalados previamente; o setup não instala pacotes do sistema automaticamente. Verifique e restrinja os repositórios privados autorizados na organização; privacidade não garante que o código seja confiável.

O token temporário não é escrito em arquivo nem impresso. O runner precisa persistir suas próprias credenciais operacionais; elas ficam no diretório restrito da conta de serviço e nunca devem ir ao Git. O setup não considera a instalação concluída se o registro ou o serviço falhar. Reexecuções preservam o registro e iniciam/verificam o serviço existente; atualização do binário fica a cargo do mecanismo oficial do runner.

Para recuperação manual, abra na organização Settings → Actions → Runners → New runner, selecione Linux e a arquitetura correspondente e siga os comandos oficiais. Nunca invente ou reutilize tokens de registro.

Na pasta do runner:

```bash
sudo ./svc.sh install
sudo ./svc.sh start
sudo ./svc.sh status
```

Confirme que o serviço inicia automaticamente com o sistema. No CachyOS, valide as dependências exigidas pela versão do runner; não presuma suporte oficial à distribuição.

Configure a identidade local, substituindo os valores ilustrativos:

```bash
git config --global user.name "SEU NOME"
git config --global user.email "SEU EMAIL"
git config --global core.editor "nvim"
```

Se ainda não houver chave SSH adequada, gere uma sem sobrescrever chaves existentes:

```bash
ssh-keygen -t ed25519 -C "SEU EMAIL"
```

Leia apenas a chave pública `~/.ssh/id_ed25519.pub` e cadastre-a em GitHub → Settings → SSH and GPG keys. Nunca divulgue a chave privada.

```bash
ssh -T git@github.com
```

Verifique a identidade e o editor configurados sem publicar configurações que possam conter credenciais. A identidade global serve principalmente ao desenvolvimento local; workflows usam a autenticação fornecida pelo GitHub Actions.

## Isolamento e segurança

- Cada job de testes deve usar `container:` ou isolamento Docker equivalente, com ferramentas instaladas na imagem, não no sistema hospedeiro.
- Docker não é uma fronteira suficiente para executar código hostil no computador pessoal. Não execute PRs de terceiros ou código não confiável no runner local persistente, inclusive em branches do próprio repositório.
- Restrinja repositórios autorizados, usuários e permissões do runner. Use conta dedicada sem acesso a dados pessoais ou credenciais de produção.
- Não monte o socket Docker, diretórios pessoais ou volumes sensíveis no ambiente de testes; não use contêiner privilegiado.
- O acesso do serviço do runner ao Docker equivale, em geral, a acesso privilegiado ao host. Isole a máquina ou use ambiente descartável quando o risco exigir.
- Para contribuições não confiáveis, use infraestrutura local descartável isolada; testes não usam GitHub-hosted nesta arquitetura. Se isso não for viável, bloqueie a execução e o merge; nunca aprove sem testes.
- Nunca use `pull_request_target` para fazer checkout e executar código do PR com privilégios ou secrets.
- Use permissões mínimas no `GITHUB_TOKEN`, checkout sem persistir credenciais e secrets somente no deploy. Em workflows reais, fixe actions por SHA completo revisado.

## Validação local

A validação de qualidade fica fora do CI para reduzir consumo de minutos. Cada projeto deve criar um comando `scripts/validate-local.sh` ou equivalente, retornando código diferente de zero quando qualquer etapa falhar. O comando deve executar, conforme a stack, lint, testes unitários, testes de integração, verificação de cobertura e E2E.

O hook `pre-commit` pode chamar essa validação para bloquear commits incompletos. O hook `pre-push` deve repetir a validação quando o projeto exigir garantia antes do envio. Hooks locais podem ser ignorados; a equipe deve manter essa regra instalada e executar a validação antes de abrir ou atualizar um PR.

A cobertura mínima exigida deve ser configurada pelo projeto. Quando a política exigir 100% de linhas e branches alterados, a ferramenta de cobertura deve falhar explicitamente abaixo desse limite.

## Workflow de deploy

Crie `.github/workflows/deploy.yml`, adaptado ao provedor:

```yaml
name: Deploy

on:
  push:
    branches: [main]

permissions:
  contents: read

concurrency:
  group: production-deploy
  cancel-in-progress: false

jobs:
  deploy:
    name: Deploy
    runs-on: ubuntu-latest
    timeout-minutes: 15
    environment: production
    steps:
      - name: Checkout
        uses: actions/checkout@v4
        with:
          persist-credentials: false
      - name: Deploy
        run: ./scripts/deploy.sh
```

O script deve executar somente o necessário à publicação, sem chamar testes indiretamente. Use secrets do GitHub ou identidade federada, quando suportada, com escopo mínimo. Configure as permissões específicas exigidas pelo provedor. Não coloque credenciais no YAML, no script ou nos logs.

O executor hospedado é aceitável para deploy curto. `cancel-in-progress: false` evita interromper uma publicação em andamento, mas não garante fila completa de todas as execuções pendentes; confirme a estratégia de ordenação e recuperação do provedor.

## Verificação depois do deploy

Workflow verde prova que o deploy executou, não que a versão nova está no ar.

- Confirme a versão pelo commit publicado: exponha o hash do build (variável de ambiente ou endpoint de versão) e compare com o commit do push.
- Healthcheck respondendo não prova a versão: enquanto o container novo falha no boot ou no healthcheck, o anterior continua atendendo e a URL segue saudável.
- Deploy com migration: confira também se a migration foi aplicada no banco.
- Não dispare deploy manual enquanto o automático do mesmo push está na fila ou em execução: o resultado é publicação duplicada ou conflito entre os dois.

## Proteção obrigatória da main

Em Settings → Rules → Rulesets, ou Branch protection rules, configure para `main`:

- Exigir Pull Request antes do merge.
- Exigir os checks de validação que o projeto realmente publicar, sem inventar um check para testes locais.
- Exigir branch atualizada com a base antes do merge.
- Bloquear force push e exclusão da branch.
- Impedir bypass, inclusive por administradores, quando possível.

O deploy não deve ser usado como check pré-merge quando só executa depois da integração. A responsabilidade pela validação local deve estar documentada e instalada nos hooks do projeto.

Valide a proteção com um PR de teste e registre qualquer limitação do plano ou da visibilidade do repositório.

## Contingência do deploy por falta de crédito

O fluxo é fixo: testes no runner local; deploy no GitHub-hosted; deploy no runner local apenas quando a execução hospedada não puder iniciar por falta de crédito/cota.

- Não há fallback de testes para GitHub-hosted. Se o runner local estiver offline, os testes aguardam e o merge continua bloqueado.
- O GitHub não troca automaticamente um job hospedado bloqueado por um self-hosted. Um `if: failure()` no mesmo workflow não resolve bloqueio de faturamento antes da execução.
- A contingência deve distinguir explicitamente falta de crédito/cota de falha na aplicação, no script ou no provedor. Não execute outro deploy automaticamente só porque o primeiro falhou.
- Enquanto não houver controlador externo validado, a recuperação é operacional: confirmar o impedimento no GitHub, impedir execução tardia ou duplicada e publicar localmente o mesmo SHA aprovado e integrado à `main`, com autorização e registro do resultado.
- Um controlador externo pode acompanhar o workflow de deploy e, após confirmar o impedimento de faturamento, acionar o executor local. Ele não pode depender de um job hospedado que também ficará bloqueado.
- Antes de automatizar, valide se o bloqueio da conta permite iniciar workflows self-hosted. Não presuma isso; se necessário, a contingência deve operar fora do GitHub Actions.
- O caminho local executa apenas deploy, nunca repete testes, e deve preservar a exclusão mútua da publicação, as aprovações e o acesso mínimo às credenciais. Um deploy fora do Actions não herda `concurrency`, environments ou secrets automaticamente.
- Não instale credenciais de produção permanentemente na conta que executa testes de PR. Use executor/conta isolados para deploy ou credenciais temporárias com escopo mínimo.
- Preserve o SHA aprovado, o histórico e a ordenação dos deploys. Não publique uma versão antiga depois de uma nova nem permita execução simultânea local e hospedada.

## Consumo

Testes em self-hosted não consomem a franquia de minutos de runners hospedados. Somente deploy em GitHub-hosted pode consumir minutos conforme o plano e a visibilidade do repositório; a contingência de deploy é local. Armazenamento de artefatos e logs tem consumo separado; confirme os limites vigentes no GitHub.

Use retenção curta de artefatos, cancele PRs obsoletos quando seguro, evite workflows duplicados e nunca repita testes na `main`.

## Critérios de conclusão por projeto

- [ ] Runner local instalado no CachyOS e autorizado apenas para os repositórios previstos.
- [ ] Serviço iniciando automaticamente e status validado.
- [ ] Docker funcionando e jobs isolados, sem acesso irrestrito ao host.
- [ ] Git e autenticação local configurados.
- [ ] Validação local executando lint, testes, cobertura e E2E aplicáveis.
- [ ] Hooks locais instalados e bloqueando commits inválidos.
- [ ] Deploy executando exclusivamente em `push` na `main`, sem repetir testes.
- [ ] Versão no ar conferida pelo commit publicado depois do deploy, não só pelo healthcheck.
- [ ] Secrets e permissões mínimas configurados.
- [ ] Retenção de artefatos configurada quando aplicável.
- [ ] Contingência de deploy local por falta de crédito/cota validada, sem repetir testes nem duplicar publicação.
- [ ] Falha real de deploy não aciona fallback; indisponibilidade do runner local de testes não libera o merge.
- [ ] Consumo de minutos e armazenamento validado no GitHub.
