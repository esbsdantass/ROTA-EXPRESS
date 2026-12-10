[README.md](https://github.com/user-attachments/files/36133814/README.md)
# Rota Express — GitHub Pages + Supabase

Aplicação estática de gestão de entregas com login administrativo via CPF/celular, dados no Supabase e acompanhamento público de rota em tempo real. **Não há modo demo nem credenciais de demonstração.** O acesso administrativo só funciona depois de configurar o Supabase.

## Configuração do Supabase

1. Crie um projeto no [Supabase](https://supabase.com).
2. Abra **SQL Editor** e execute o arquivo `supabase-setup.sql`. Ele cria as tabelas e também adiciona, com segurança em instalações existentes, a coluna `completed_at` usada para registrar data e hora da conclusão.
3. Em **Authentication → Users**, crie o usuário administrador com e-mail e senha e marque **Auto Confirm User**.
4. Copie o UUID do usuário e insira o perfil administrativo no SQL Editor, substituindo os dados:

```sql
insert into public.admin_profiles (id, email, name, cpf, phone)
values (
  'UUID-DO-USUARIO',
  'admin@seu-dominio.com',
  'Administrador',
  '12345678909', -- CPF apenas dígitos
  '82999999999'  -- celular com DDD, apenas dígitos
);
```

5. Em **Authentication → URL Configuration**, configure os endereços de retorno do site:
   - **Site URL**: URL publicada no GitHub Pages, por exemplo `https://SEU-USUARIO.github.io/SEU-REPOSITORIO/`.
   - **Redirect URLs**: inclua essa URL e, se disponível, o padrão `https://SEU-USUARIO.github.io/SEU-REPOSITORIO/**`.
   - Salve. Links de recuperação criados antes dessa alteração continuam apontando para o endereço antigo; solicite um novo link depois de salvar.

6. Em `index.html`, no início do `<script>`, substitua os valores de configuração:

```js
const SUPABASE_URL = 'https://SEU-PROJETO.supabase.co';
const SUPABASE_ANON_KEY = 'SUA-CHAVE-ANON-PUBLIC';
```

Use somente a **anon/public key**. Nunca coloque a chave `service_role` no HTML, no GitHub ou no navegador. A chave anon é pública por natureza; as permissões devem ser protegidas por RLS no Supabase.

O login consulta a função `lookup_admin_login` para resolver o CPF/celular e depois autentica com Supabase Auth. O SQL não libera leitura pública da tabela `admin_profiles`; cada usuário autenticado pode ler somente o próprio perfil. A aplicação não usa dados de exemplo nem armazena uma cópia local como fonte de dados: rotas e pedidos são carregados e salvos no Supabase. Se as credenciais não estiverem preenchidas, o login fica desativado. Quando o link de recuperação retorna ao site, a aplicação mostra um formulário para definir e confirmar a nova senha.

### Finalizar rota

No detalhe de uma rota ativa, **Finalizar rota** permite encerrá-la mesmo com pedidos pendentes, após uma confirmação. Os status individuais dos pedidos não são alterados. A rota vai para o Histórico; o link público mostra **“Esta rota foi concluída”**, data/hora e, se houver, quantos pedidos ficaram sem status final. O SQL adiciona `public.routes.completed_at`; em uma instalação já configurada, execute ao menos:

```sql
alter table public.routes add column if not exists completed_at timestamptz;
```

## Publicar no GitHub Pages

O repositório já inclui `.github/workflows/pages.yml` para publicar automaticamente o `index.html` no GitHub Pages.

1. Crie um repositório no GitHub.
2. Envie para a raiz do repositório os arquivos desta pasta: `index.html`, `supabase-setup.sql`, `README.md`, `.nojekyll` e a pasta `.github/`.
3. Faça o push para a branch `main`.
4. No repositório, abra **Settings → Pages** e selecione **GitHub Actions** como fonte de publicação.
5. Abra **Actions** e aguarde o workflow **Deploy Rota Express to GitHub Pages** terminar com sucesso.
6. O endereço do site aparecerá em **Settings → Pages**. Abra-o e teste o login.

Sempre que enviar uma alteração para `main`, o GitHub Actions publica a nova versão. O fluxo publica apenas o `index.html`; o SQL e o README permanecem no repositório, sem serem servidos como parte do site.

## Acompanhamento em tempo real

- A rota pública usa o formato `https://SEU-USUARIO.github.io/SEU-REPOSITORIO/#acompanhar/ID`.
- Supabase Realtime observa alterações nas tabelas `orders` e `routes`.
- A ordem das paradas é mantida por data de criação do pedido, com ID como desempate, inclusive depois das atualizações de status.
- O script SQL inclui as tabelas na publicação `supabase_realtime`.
- Se o status não atualizar, confirme que o Realtime está habilitado no projeto e que as políticas de leitura pública de `routes` e `orders` estão ativas.

## Arquivos

- `index.html` — aplicação web estática.
- `assets/rota-express-logo.png` — logotipo usado no painel, login e acompanhamento público.
- `supabase-setup.sql` — tabelas, índices, políticas e publicação do Realtime.
- `.github/workflows/pages.yml` — publicação automática via GitHub Pages.
- `.nojekyll` — evita processamento Jekyll.
