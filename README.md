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
     e `supabase db push` (o schema também está em `supabase/migrations/`).
4. **Desative a confirmação de e-mail:** **Authentication → Sign In / Providers →
   Email** → desligue **Confirm email** → **Save**.
   O app usa um e-mail interno (`<usuario>@usuarios.vnexustv.app`); a pessoa só
   vê e digita o nome de usuário, então não existe e-mail para confirmar.
5. **Torne-se administrador:** crie a sua conta pelo app e depois rode no
   SQL Editor (troque `seu_usuario`):

   ```sql
   update public.perfis set papel = 'admin', status = 'ativo' where usuario = 'seu_usuario';
   ```

### Operações do administrador (até o painel web ficar pronto)

```sql
-- Aprovar um usuário
update public.perfis set status = 'ativo' where usuario = 'fulano';

-- Definir plano e vencimento
insert into public.mensalidades (usuario_id, plano_id, vencimento, tolerancia_dias)
select p.id, (select id from public.planos where nome = 'Mensal' limit 1), current_date + 30, 3
from public.perfis p where p.usuario = 'fulano'
on conflict (usuario_id) do update set vencimento = excluded.vencimento;

-- Registrar pagamento (renova a mensalidade automaticamente)
insert into public.pagamentos (usuario_id, valor, forma)
select id, 30, 'pix' from public.perfis where usuario = 'fulano';

-- Enviar uma lista Xtream para o usuário
insert into public.listas (usuario_id, nome, tipo, url_servidor, login, senha)
select id, 'Minha lista', 'xtream', 'http://servidor:8080', 'login', 'senha'
from public.perfis where usuario = 'fulano';

-- Bloquear / desconectar aparelho / manutenção
update public.perfis set status = 'bloqueado', motivo_bloqueio = 'Pagamento pendente' where usuario = 'fulano';
update public.aparelhos set ativo = false where nome = 'TV da Sala';
update public.config_app set valor = 'true' where chave = 'manutencao';
```

## Rodar e compilar

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # gera o código do drift
flutter run --dart-define-from-file=env.json

# APKs de release (armeabi-v7a para TV Box barata, arm64-v8a para aparelhos novos)
flutter build apk --release --split-per-abi --dart-define-from-file=env.json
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
