# VNEXUS TV

Reprodutor de listas IPTV (Xtream Codes, URL M3U/M3U8 e arquivo M3U) para
**Android celular, Android TV, TV Box e Fire Stick** — um único APK.

> O VNEXUS TV é apenas um reprodutor. Não fornecemos, hospedamos nem vendemos
> canais, filmes ou listas. O conteúdo é de responsabilidade do provedor da
> lista do usuário.

O administrador controla o **acesso ao app** (aprovação, mensalidade, aparelhos)
pelo Supabase. Nenhum vídeo passa pelo Supabase: o stream vai direto do provedor
para o aparelho.

## Tecnologia

Flutter (stable) · media_kit (libmpv/FFmpeg) · Supabase · Riverpod · go_router ·
drift (SQLite) · dio · flutter_secure_storage.

## Configuração do Supabase (uma vez)

1. Crie um projeto em <https://supabase.com> (plano gratuito serve).
2. **Chaves do app:** no painel do projeto, abra **Project Settings → API**
   (ou **Connect**) e copie:
   - **Project URL** → `SUPABASE_URL`
   - **anon / publishable key** (chave pública) → `SUPABASE_ANON_KEY`

   Copie `env.example.json` para `env.json` (na raiz do projeto) e cole os
   valores. O `env.json` **não** vai para o git.
3. **Banco:** abra **SQL Editor → New query**, cole todo o conteúdo de
   [`supabase/schema.sql`](supabase/schema.sql) e clique em **Run**.
   (Pode rodar de novo sem problema; o arquivo é idempotente.)
   - Alternativa com a CLI: `supabase login`, `supabase link --project-ref <ref>`
     e `supabase db push` (as migrações ficam em `supabase/migrations/`).
4. **Desative a confirmação de e-mail:** **Authentication → Sign In / Providers →
   Email** → desligue **Confirm email** → **Save**.
   O app usa um e-mail interno (`<usuario>@usuarios.vnexustv.app`); a pessoa só
   vê e digita o nome de usuário, então não existe e-mail para confirmar.
5. **Torne-se administrador:** crie a sua conta pelo app e depois rode no
   SQL Editor (troque `seu_usuario`):

   ```sql
   update public.perfis set papel = 'admin', status = 'ativo' where usuario = 'seu_usuario';
   ```

### Administrador e painel web

O painel administrativo (Next.js) é um projeto separado que usa este mesmo Supabase; o
admin entra nele com o mesmo usuário e senha do app. O banco já traz RPCs exclusivas de
admin (`admin_aprovar_usuario`, `admin_bloquear_usuario`, `admin_registrar_pagamento`,
`admin_definir_mensalidade`, `admin_definir_lista`, `admin_remover_lista`,
`admin_desconectar_aparelho`, `admin_reativar_aparelho`) e a view `painel_usuarios`.
Quem tem `papel = 'admin'` sempre entra no app e usa as telas normais de usuário.

Exemplo no SQL Editor (como dono do projeto):

```sql
update public.config_app set valor = 'true' where chave = 'manutencao';  -- liga a manutenção
```

## Rodar e compilar

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # gera o código do drift
flutter run --dart-define-from-file=env.json

```

Release: só pelo script, que gera o APK universal assinado em `dist/vnexustv-<versão>-universal.apk`
e mostra versão, build, tamanho e sha256 para o painel:

```powershell
powershell -ExecutionPolicy Bypass -File tool\gerar_apk.ps1
```

Sem `env.json`, a versão **debug** abre em "modo desenvolvedor" (sem login),
útil para testar o player e as listas. A versão release sem configuração mostra
"App sem configuração".

### Assinatura do APK de release

Por padrão o release é assinado com a chave de debug (só para testes). Para
publicar, gere uma keystore e crie `android/key.properties`:

```properties
storePassword=...
keyPassword=...
keyAlias=vnexustv
storeFile=C:/caminho/vnexustv.jks
```

## Testes

```bash
flutter analyze
flutter test
```

Os testes usam apenas dados fictícios (`test/fixtures/`) e streams públicos de
teste. Nenhuma lista real fica no código.

## Estrutura

```
lib/
  core/          tema, cores, fontes, TV (foco/controle), utilitários, erros
  data/supabase/ login, acesso, aparelhos, avisos, listas do admin, tempo real
  data/iptv/     cliente Xtream, parser M3U, XMLTV, classificador
  data/local/    banco drift, preferências, armazenamento seguro
  features/      telas (splash, acesso, listas, início, ao vivo, guia, filmes,
                 séries, busca, player, configurações, avisos)
supabase/schema.sql
```
