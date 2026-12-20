---
name: zion-stack-nestjs
description: Padrões Zion para APIs NestJS com Prisma e Zod — módulos, controllers, services, schemas de entrada e saída, erros e testes. Usar com zion-coding-standards em qualquer tarefa NestJS.
---

# NestJS

Base: `zion-coding-standards`. Projeto existente mantém as escolhas atuais.

## Stack padrão
NestJS, Prisma (PostgreSQL), Zod, Pino (via `nestjs-pino`, perguntar se ausente), Vitest ou Jest, bun.

## Estrutura
```text
src/
├── modules/user/
│   ├── controllers/user.controller.ts
│   ├── services/user.service.ts
│   ├── schemas/create-user.input.ts     Zod de entrada
│   ├── schemas/user.output.ts           Zod de saída
│   ├── errors/user-not-found.error.ts
│   └── user.module.ts
├── core/
│   ├── errors/base.error.ts + erros padrão + global-error.filter.ts
│   ├── database/prisma.service.ts + prisma.module.ts
│   └── config/env.schema.ts             variáveis validadas com Zod no boot
├── app.module.ts
└── main.ts
```

## Regras
- Controller: rota, guard, validação com o schema Zod de entrada (pipe próprio em `core/`), chamada ao service e serialização pelo schema de saída. Sem regra de negócio nem Prisma.
- Service: classe `@Injectable`, organizada por contexto (`UserService`, não `CreateUserService`). Usa `PrismaService` injetado; nunca `new PrismaClient()`.
- Toda resposta JSON passa por `schema.parse()` do output, que lista explicitamente os campos expostos. Nunca retorne o objeto do Prisma.
- JSON da API em snake_case; conversão no schema de saída e no pipe de entrada.
- Erros estendem `BaseError` (status, code, message). O `GlobalErrorFilter` monta `{ id, code, message }` e esconde 5xx.
- Escritas em mais de uma tabela dentro de `prisma.$transaction`.
- Prisma: modelos PascalCase singular, `@@map` para tabela snake_case plural, `@map` nas colunas. Soft delete com `deletedAt` quando o domínio pede.
- Endpoints protegidos por guard; rota pública só quando o plano disser.
- Swagger com `@nestjs/swagger` quando o projeto já usa.

## Banco em produção
- Schema muda por migration versionada: `prisma migrate dev` no desenvolvimento e `prisma migrate deploy` no deploy. `prisma db push` fica para protótipo: em mudança que cria ou troca índice único, ou remove coluna ou tabela, ele para com aviso de perda de dados e derruba o boot do container.
- Mudança incompatível vai em três deploys: adiciona o novo (coluna, tabela ou índice), migra dados e código, só então remove o antigo. A versão anterior da aplicação continua funcionando durante o deploy e o rollback não exige desfazer o banco.
- Checkout, clone ou worktree novo: rode `prisma generate` antes de `tsc` ou dos testes. Sem o client gerado aparecem dezenas de erros `is of type 'unknown'` em arquivos que a tarefa não tocou.
- Imagem Docker: prefira base Debian slim. Em Alpine o engine depende do `openssl` e do binário musl corretos, e a falha no boot nem sempre traz mensagem clara.

## Testes
- Unitário do service com repository/Prisma mockado na fronteira.
- e2e dos controllers com Supertest cobrindo status e formato.
- Cobertura 100% conforme `zion-coding-standards`.
