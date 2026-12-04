# Controle de Pendências

Aplicação web para acompanhar pendências de clientes: importa CSV, mostra indicadores (total, no prazo, vencidas, concluídas), filtra por setor e situação, permite concluir pendências e guarda tudo no **Supabase**. A página é estática e é hospedada na **Vercel**.

```
controle-pendencias/
├── public/index.html          ← a aplicação (HTML + CSS + JS, sem framework)
├── scripts/gerar-config.mjs   ← no build, cria public/config.js com a URL e a chave do Supabase
├── supabase/schema.sql        ← tabelas, funções e regras de acesso (rodar 1x no Supabase)
├── exemplos/                  ← CSVs para testar
├── vercel.json                ← diz à Vercel: rodar o build e publicar a pasta public
└── package.json
```

## 1. Criar o banco no Supabase

1. Crie um projeto em [supabase.com](https://supabase.com).
2. Abra **SQL Editor → New query**, cole todo o conteúdo de `supabase/schema.sql` e clique em **Run**.
   Ele cria as tabelas `pendencias`, `importacoes` e `configuracoes`, as funções `importar_pendencias` e `limpar_base`, e define a data de referência inicial como **30/11/2026**. Pode rodar de novo sem perder dados.
3. Em **Project Settings → API Keys**, anote:
   - a **URL do projeto** (`https://xxxx.supabase.co`);
   - a chave **publishable** (`sb_publishable_…`). Em projetos antigos, use a chave **anon**.

> Nunca use a chave **secret** / **service_role** no site. O build falha de propósito se ela for configurada.

## 2. Publicar na Vercel

1. Suba esta pasta para um repositório no GitHub (o `.gitignore` já está pronto).
2. Na Vercel: **Add New → Project**, importe o repositório. As configurações de build já vêm do `vercel.json`; não precisa mudar nada.
3. Em **Settings → Environment Variables**, crie:

   | Nome | Valor |
   |---|---|
   | `SUPABASE_URL` | URL do projeto |
   | `SUPABASE_PUBLISHABLE_KEY` | chave publishable (ou anon) |

   Se você conectar o Supabase pela integração oficial da Vercel (**Storage / Integrations → Supabase**), essas variáveis são criadas sozinhas e o build também as reconhece (`NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`, `SUPABASE_ANON_KEY`…). Nesse caso, ainda é preciso rodar o `schema.sql`.
4. Faça o deploy (ou **Deployments → Redeploy** se o projeto já existia antes das variáveis).

Sem as variáveis, o site abre mostrando as instruções de configuração em vez de dar erro.

**Sem GitHub:** com a [Vercel CLI](https://vercel.com/docs/cli), dentro da pasta rode `vercel` (cria o projeto), cadastre as variáveis com `vercel env add SUPABASE_URL` e `vercel env add SUPABASE_PUBLISHABLE_KEY`, e publique com `vercel --prod`.

## 3. Rodar no seu computador (opcional)

```bash
SUPABASE_URL=https://xxxx.supabase.co SUPABASE_PUBLISHABLE_KEY=sb_publishable_xxx npm run dev
```

Abre em `http://localhost:3000`. Precisa de Node 18 ou mais novo.

## Regras de negócio

- **Situação:** concluída, se marcada como concluída; **vencida**, se o vencimento é anterior à data de referência; **no prazo**, caso contrário. Vencer exatamente na data de referência conta como no prazo. A data de referência começa em 30/11/2026, pode ser trocada na tela e fica salva no banco.
- **Duplicidades:** um registro é duplicado se repetir o `id` de outro, ou se repetir cliente + setor + descrição + vencimento. Fica a **primeira ocorrência válida**; as repetições são ignoradas e listadas no relatório da importação.
- **Datas inválidas:** datas inexistentes (30/02, 31/04, 29/02 em ano não bissexto), em branco ou em formato desconhecido são rejeitadas e listadas no relatório; os registros válidos do mesmo arquivo são gravados normalmente. O banco também recusa datas inválidas (coluna do tipo `date`).
- **Importação:** acontece numa única transação (`importar_pendencias`). Se algo falhar, nada é gravado, nem a substituição da base.
- **CSV aceito:** separador `;`, `,` ou tabulação; UTF-8 ou Windows-1252; datas `DD/MM/AAAA` ou `AAAA-MM-DD`. Colunas reconhecidas (com ou sem acento): `id`/`codigo`, `cliente`/`empresa`, `setor`, `descricao`, `responsavel`, `vencimento`/`prazo`, `situacao`/`status`. Obrigatórias: cliente, setor e vencimento.

## Segurança: restringir acesso

As regras do `schema.sql` permitem que **qualquer pessoa com o link** leia e altere os dados. É adequado para a demonstração com clientes fictícios, e o Supabase vai mostrar um aviso sobre isso no painel (Security Advisor). Para dados reais, ligue o login do Supabase (Authentication) e troque `to anon, authenticated` por `to authenticated` nas três políticas e nos `grant`. A página também precisaria de uma tela de login; isso não está incluído.
