-- Panthéon : tout ce dont le jeu a besoin sur le serveur (Supabase).
-- À coller une seule fois dans Supabase > SQL Editor > Run. Peut être relancé sans risque : rien n'est effacé.
-- Comptes : rien à créer (Authentication). Seul réglage : désactiver « Confirm email ».

-- 1. Sauvegarde de chaque joueur (une ligne par compte)
create table if not exists public.saves (
  user_id uuid primary key references auth.users(id) on delete cascade,
  data jsonb not null,
  rev integer not null default 1,
  updated_at timestamptz not null default now()
);
alter table public.saves enable row level security;
drop policy if exists saves_own on public.saves;
create policy saves_own on public.saves for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- 2. Fiche publique du joueur (classement « Joueurs en ligne », équipe visible par les amis)
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  pseudo text not null,
  team jsonb,
  power bigint not null default 0,
  stage integer not null default 1,
  updated_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
drop policy if exists profiles_read on public.profiles;
create policy profiles_read on public.profiles for select to authenticated using (true);
drop policy if exists profiles_ins on public.profiles;
create policy profiles_ins on public.profiles for insert to authenticated with check (auth.uid() = id);
drop policy if exists profiles_upd on public.profiles;
create policy profiles_upd on public.profiles for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

-- 3. Boss mondial : dégâts de la semaine de chaque joueur
create table if not exists public.boss_hits (
  user_id uuid not null references auth.users(id) on delete cascade,
  week integer not null,
  pseudo text not null,
  dmg bigint not null default 0,
  hits integer not null default 0,
  primary key (user_id, week)
);
alter table public.boss_hits enable row level security;
drop policy if exists boss_read on public.boss_hits;
create policy boss_read on public.boss_hits for select to authenticated using (true);
drop policy if exists boss_ins on public.boss_hits;
create policy boss_ins on public.boss_hits for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists boss_upd on public.boss_hits;
create policy boss_upd on public.boss_hits for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- 4. Kolizeum : points de la saison (classement des joueurs)
create table if not exists public.kol_scores (
  user_id uuid not null references auth.users(id) on delete cascade,
  season integer not null,
  pseudo text not null,
  pts integer not null default 0,
  lead text not null default '',
  primary key (user_id, season)
);
alter table public.kol_scores enable row level security;
drop policy if exists kol_read on public.kol_scores;
create policy kol_read on public.kol_scores for select to authenticated using (true);
drop policy if exists kol_ins on public.kol_scores;
create policy kol_ins on public.kol_scores for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists kol_upd on public.kol_scores;
create policy kol_upd on public.kol_scores for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- 5. Légions
create table if not exists public.legions (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  emb integer not null default 0,
  owner uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);
alter table public.legions enable row level security;
drop policy if exists legions_read on public.legions;
create policy legions_read on public.legions for select to authenticated using (true);
drop policy if exists legions_ins on public.legions;
create policy legions_ins on public.legions for insert to authenticated with check (auth.uid() = owner);

create table if not exists public.legion_members (
  user_id uuid primary key references auth.users(id) on delete cascade,
  legion_id uuid not null references public.legions(id) on delete cascade,
  pseudo text not null,
  wk integer not null default 0,
  gp integer not null default 0
);
create index if not exists legion_members_legion on public.legion_members (legion_id);
alter table public.legion_members enable row level security;
drop policy if exists lm_read on public.legion_members;
create policy lm_read on public.legion_members for select to authenticated using (true);
drop policy if exists lm_ins on public.legion_members;
create policy lm_ins on public.legion_members for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists lm_upd on public.legion_members;
create policy lm_upd on public.legion_members for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists lm_del on public.legion_members;
create policy lm_del on public.legion_members for delete to authenticated using (auth.uid() = user_id);

-- 6. Totaux lus par le jeu
create or replace view public.v_wb_total as
  select week, sum(dmg)::bigint as total, count(*)::integer as players from public.boss_hits group by week;
create or replace view public.v_legion_cnt as
  select l.id, l.name, l.emb, count(m.user_id)::integer as members
  from public.legions l left join public.legion_members m on m.legion_id = l.id group by l.id, l.name, l.emb;
create or replace view public.v_legion_wk as
  select l.id, l.name, l.emb, m.wk, sum(m.gp)::integer as gp, count(*)::integer as members
  from public.legions l join public.legion_members m on m.legion_id = l.id group by l.id, l.name, l.emb, m.wk;

-- 7. Droits d'accès pour les joueurs connectés
grant usage on schema public to authenticated;
grant select, insert, update, delete on public.saves, public.legion_members to authenticated;
grant select, insert, update on public.profiles, public.boss_hits, public.kol_scores to authenticated;
grant select, insert on public.legions to authenticated;
grant select on public.v_wb_total, public.v_legion_cnt, public.v_legion_wk to authenticated;
