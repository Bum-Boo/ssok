-- ssok public robot library, v1 (ADR 0046).
--
-- Anyone can read visible robots without signing in. Uploading, liking and reporting use
-- Supabase anonymous sign-in, so every write is tied to auth.uid(). The client checks the
-- same rules first for fast feedback; these triggers are the authority.
--
-- Limits mirror src/core/project_store.gd: 512 KB project file, 64 KB learner source and
-- the ssok-project v1 envelope. Tunable values live in public.library_settings.

-- ---------------------------------------------------------------------------
-- Settings and word list (not readable through the API; edit in the dashboard)
-- ---------------------------------------------------------------------------

create table public.library_settings (
	key text primary key,
	value integer not null check (value >= 0)
);

insert into public.library_settings (key, value) values
	('report_hide_threshold', 3),
	('daily_upload_limit', 10),
	('title_max_length', 40),
	('nickname_max_length', 20);

alter table public.library_settings enable row level security;

create table public.banned_words (
	word text primary key check (word = lower(word) and char_length(word) between 1 and 40)
);

-- Keep in sync with assets/policies/library_banned_words.json (tests/library_check.gd).
insert into public.banned_words (word) values
	('fuck'), ('shit'), ('bitch'), ('cunt'), ('nigger'), ('nigga'), ('faggot'), ('porn'),
	('시발'), ('씨발'), ('씨바'), ('ㅅㅂ'), ('ㅆㅂ'), ('병신'), ('ㅂㅅ'), ('좆'), ('존나'),
	('졸라'), ('개새끼'), ('니애미'), ('느금마'), ('지랄'), ('섹스'), ('야동'),
	('死ね'), ('殺す'), ('傻逼'), ('操你'), ('他妈的');

alter table public.banned_words enable row level security;

create function public.library_setting(setting_key text, fallback integer)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
	select coalesce((select s.value from public.library_settings s where s.key = setting_key), fallback);
$$;

-- Lower case and drop spaces/punctuation so "f u-c k" still matches.
create function public.library_normalize(input text)
returns text
language sql
immutable
set search_path = ''
as $$
	select regexp_replace(lower(coalesce(input, '')), '[[:space:][:punct:]]', '', 'g');
$$;

create function public.library_text_blocked(input text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
	select exists (
		select 1 from public.banned_words b
		where position(b.word in public.library_normalize(input)) > 0
	);
$$;

-- Titles and nicknames must not carry e-mail addresses or phone-like numbers.
create function public.library_personal_info(input text)
returns boolean
language sql
immutable
set search_path = ''
as $$
	select position('@' in coalesce(input, '')) > 0
		or regexp_replace(coalesce(input, ''), '[[:space:].()+-]', '', 'g') ~ '[0-9]{9,}';
$$;

-- Structural check of the ssok-project v1 envelope. The client re-validates the graph
-- against its part catalog (ProjectStore.parse) before anything is loaded.
create function public.library_valid_project(project jsonb)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
	part jsonb;
	link jsonb;
	keys text[];
begin
	if project is null or jsonb_typeof(project) <> 'object' then
		return false;
	end if;
	select array_agg(k order by k collate "C") into keys from jsonb_object_keys(project) as k;
	if keys is distinct from array['format', 'graph', 'saved_utc', 'source', 'title', 'version'] then
		return false;
	end if;
	if jsonb_typeof(project->'format') <> 'string' or project->>'format' <> 'ssok-project' then
		return false;
	end if;
	if jsonb_typeof(project->'version') <> 'number' or project->>'version' <> '1' then
		return false;
	end if;
	if jsonb_typeof(project->'title') <> 'string'
			or char_length(btrim(project->>'title')) not between 1 and 80 then
		return false;
	end if;
	if jsonb_typeof(project->'source') <> 'string' then
		return false;
	end if;
	if jsonb_typeof(project->'saved_utc') <> 'string' or char_length(project->>'saved_utc') > 32 then
		return false;
	end if;
	if jsonb_typeof(project->'graph') <> 'object' then
		return false;
	end if;
	select array_agg(k order by k collate "C") into keys from jsonb_object_keys(project->'graph') as k;
	if keys is distinct from array['links', 'parts', 'version'] then
		return false;
	end if;
	if jsonb_typeof(project->'graph'->'version') <> 'number' or project->'graph'->>'version' <> '1' then
		return false;
	end if;
	if jsonb_typeof(project->'graph'->'parts') <> 'array' or jsonb_typeof(project->'graph'->'links') <> 'array' then
		return false;
	end if;
	-- An empty workbench is a valid local project but nothing to share.
	if jsonb_array_length(project->'graph'->'parts') not between 1 and 256
			or jsonb_array_length(project->'graph'->'links') > 1024 then
		return false;
	end if;
	for part in select value from jsonb_array_elements(project->'graph'->'parts') loop
		if jsonb_typeof(part) <> 'object'
				or jsonb_typeof(part->'id') <> 'string'
				or (part->>'id') !~ '^[a-z0-9_]{1,64}$'
				or jsonb_typeof(part->'transform') <> 'array'
				or jsonb_array_length(part->'transform') <> 12 then
			return false;
		end if;
	end loop;
	for link in select value from jsonb_array_elements(project->'graph'->'links') loop
		if jsonb_typeof(link) <> 'object' then
			return false;
		end if;
	end loop;
	return true;
end;
$$;

-- Six characters without 0/O/1/I, shown as K7Q-29M. Codes are public identifiers,
-- not secrets; uniqueness is what matters.
create function public.library_new_share_code()
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
	alphabet constant text := '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
	candidate text;
	attempt integer := 0;
begin
	loop
		candidate := '';
		for i in 1..6 loop
			candidate := candidate || substr(alphabet, 1 + floor(random() * 32)::integer, 1);
			if i = 3 then
				candidate := candidate || '-';
			end if;
		end loop;
		exit when not exists (select 1 from public.robots r where r.share_code = candidate);
		attempt := attempt + 1;
		if attempt > 20 then
			raise exception 'ssok_share_code_exhausted';
		end if;
	end loop;
	return candidate;
end;
$$;

-- ---------------------------------------------------------------------------
-- Robots
-- ---------------------------------------------------------------------------

create table public.robots (
	id uuid primary key default gen_random_uuid(),
	share_code text not null unique
		check (share_code ~ '^[2-9A-HJ-NP-Z]{3}-[2-9A-HJ-NP-Z]{3}$'),
	owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
	title text not null,
	nickname text not null,
	project jsonb not null,
	auto_tags text[] not null default '{}',
	user_tags text[] not null default '{}',
	tags text[] generated always as (auto_tags || user_tags) stored,
	thumbnail_path text,
	parent_id uuid references public.robots (id) on delete set null,
	like_count integer not null default 0,
	report_count integer not null default 0,
	hidden boolean not null default false,
	created_at timestamptz not null default now(),
	constraint robots_auto_tags_allowed check (auto_tags <@ array[
		'wheeled', 'legged', 'arm', 'sensor', 'light', 'gears', 'microbit', 'arduino'
	]::text[]),
	constraint robots_user_tags_allowed check (user_tags <@ array[
		'race', 'carry', 'dance', 'mission', 'free', 'push', 'art'
	]::text[]),
	constraint robots_user_tags_count check (cardinality(user_tags) between 1 and 3)
);

create index robots_newest on public.robots (created_at desc) where not hidden;
create index robots_popular on public.robots (like_count desc, created_at desc) where not hidden;
create index robots_tags on public.robots using gin (tags);
create index robots_parent on public.robots (parent_id);
create index robots_owner on public.robots (owner_id, created_at desc);

create function public.robots_before_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
	uid uuid := auth.uid();
	title_max integer := public.library_setting('title_max_length', 40);
	nickname_max integer := public.library_setting('nickname_max_length', 20);
	daily_limit integer := public.library_setting('daily_upload_limit', 10);
begin
	if uid is null then
		raise exception 'ssok_auth_required' using errcode = '42501';
	end if;
	new.owner_id := uid;
	new.title := btrim(coalesce(new.title, ''));
	new.nickname := btrim(coalesce(new.nickname, ''));
	if char_length(new.title) not between 1 and title_max then
		raise exception 'ssok_title_invalid' using errcode = 'P0001';
	end if;
	if char_length(new.nickname) not between 1 and nickname_max then
		raise exception 'ssok_nickname_invalid' using errcode = 'P0001';
	end if;
	if public.library_text_blocked(new.title) or public.library_text_blocked(new.nickname) then
		raise exception 'ssok_banned_word' using errcode = 'P0001';
	end if;
	if public.library_personal_info(new.title) or public.library_personal_info(new.nickname) then
		raise exception 'ssok_personal_info' using errcode = 'P0001';
	end if;
	if octet_length(new.project::text) > 524288 then
		raise exception 'ssok_project_too_large' using errcode = 'P0001';
	end if;
	if not public.library_valid_project(new.project) then
		raise exception 'ssok_project_invalid' using errcode = 'P0001';
	end if;
	if octet_length(new.project->>'source') > 65536 then
		raise exception 'ssok_source_too_large' using errcode = 'P0001';
	end if;
	new.auto_tags := coalesce(array(select distinct t from unnest(new.auto_tags) as t order by t), '{}');
	new.user_tags := coalesce(array(select distinct t from unnest(new.user_tags) as t order by t), '{}');
	if new.thumbnail_path is not null
			and new.thumbnail_path !~ ('^' || uid::text || '/[A-Za-z0-9_-]{8,64}\.(png|webp)$') then
		raise exception 'ssok_thumbnail_invalid' using errcode = 'P0001';
	end if;
	-- Serialize one user's uploads so the daily count cannot be raced.
	perform pg_advisory_xact_lock(hashtext('ssok_upload:' || uid::text));
	if (select count(*) from public.robots r
			where r.owner_id = uid and r.created_at > now() - interval '1 day') >= daily_limit then
		raise exception 'ssok_daily_limit' using errcode = 'P0001';
	end if;
	new.id := gen_random_uuid();
	new.share_code := public.library_new_share_code();
	new.like_count := 0;
	new.report_count := 0;
	new.hidden := false;
	new.created_at := now();
	return new;
end;
$$;

create trigger robots_before_insert
	before insert on public.robots
	for each row execute function public.robots_before_insert();

alter table public.robots enable row level security;

create policy "robots: anyone reads visible robots, owners read their own"
	on public.robots for select
	to anon, authenticated
	using (not hidden or owner_id = (select auth.uid()));

create policy "robots: signed-in users insert their own"
	on public.robots for insert
	to authenticated
	with check (owner_id = (select auth.uid()));

create policy "robots: owners delete their own"
	on public.robots for delete
	to authenticated
	using (owner_id = (select auth.uid()));

-- Robots are immutable: edits are new uploads. Counters change only through triggers.
revoke update on public.robots from anon, authenticated;
revoke insert, delete on public.robots from anon;

-- ---------------------------------------------------------------------------
-- Likes (one per user per robot)
-- ---------------------------------------------------------------------------

create table public.robot_likes (
	robot_id uuid not null references public.robots (id) on delete cascade,
	user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
	created_at timestamptz not null default now(),
	primary key (robot_id, user_id)
);

create index robot_likes_user on public.robot_likes (user_id);

create function public.robot_likes_count()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
	if tg_op = 'INSERT' then
		update public.robots set like_count = like_count + 1 where id = new.robot_id;
		return new;
	end if;
	update public.robots set like_count = greatest(like_count - 1, 0) where id = old.robot_id;
	return old;
end;
$$;

create trigger robot_likes_count
	after insert or delete on public.robot_likes
	for each row execute function public.robot_likes_count();

alter table public.robot_likes enable row level security;

create policy "likes: users read their own"
	on public.robot_likes for select
	to authenticated
	using (user_id = (select auth.uid()));

create policy "likes: users like visible robots"
	on public.robot_likes for insert
	to authenticated
	with check (
		user_id = (select auth.uid())
		and exists (select 1 from public.robots r where r.id = robot_id and not r.hidden)
	);

create policy "likes: users remove their own"
	on public.robot_likes for delete
	to authenticated
	using (user_id = (select auth.uid()));

revoke update on public.robot_likes from anon, authenticated;
revoke insert, delete on public.robot_likes from anon;

-- ---------------------------------------------------------------------------
-- Reports (one per user per robot; auto-hide at the threshold)
-- ---------------------------------------------------------------------------

create table public.robot_reports (
	robot_id uuid not null references public.robots (id) on delete cascade,
	user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
	reason text not null default 'inappropriate'
		check (reason in ('inappropriate', 'personal_info', 'spam', 'other')),
	created_at timestamptz not null default now(),
	primary key (robot_id, user_id)
);

create function public.robot_reports_count()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
	threshold integer := public.library_setting('report_hide_threshold', 3);
begin
	update public.robots
		set report_count = report_count + 1,
			hidden = hidden or (threshold > 0 and report_count + 1 >= threshold)
		where id = new.robot_id;
	return new;
end;
$$;

create trigger robot_reports_count
	after insert on public.robot_reports
	for each row execute function public.robot_reports_count();

alter table public.robot_reports enable row level security;

create policy "reports: users read their own"
	on public.robot_reports for select
	to authenticated
	using (user_id = (select auth.uid()));

create policy "reports: users report visible robots once"
	on public.robot_reports for insert
	to authenticated
	with check (
		user_id = (select auth.uid())
		and exists (select 1 from public.robots r where r.id = robot_id and not r.hidden)
	);

revoke update, delete on public.robot_reports from anon, authenticated;
revoke insert on public.robot_reports from anon;

-- Internal helpers are not part of the public API.
revoke execute on function public.library_setting(text, integer) from public, anon, authenticated;
revoke execute on function public.library_text_blocked(text) from public, anon, authenticated;
revoke execute on function public.library_new_share_code() from public, anon, authenticated;
revoke execute on function public.robots_before_insert() from public, anon, authenticated;
revoke execute on function public.robot_likes_count() from public, anon, authenticated;
revoke execute on function public.robot_reports_count() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Thumbnails: public bucket; each user writes only under "<uid>/"
-- ---------------------------------------------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('robot-thumbnails', 'robot-thumbnails', true, 262144, array['image/png', 'image/webp'])
on conflict (id) do update set
	public = excluded.public,
	file_size_limit = excluded.file_size_limit,
	allowed_mime_types = excluded.allowed_mime_types;

create policy "robot thumbnails: owners upload into their folder"
	on storage.objects for insert
	to authenticated
	with check (
		bucket_id = 'robot-thumbnails'
		and (storage.foldername(name))[1] = (select auth.uid()::text)
	);

-- Storage removal needs select as well as delete on the object.
create policy "robot thumbnails: owners read their folder"
	on storage.objects for select
	to authenticated
	using (
		bucket_id = 'robot-thumbnails'
		and (storage.foldername(name))[1] = (select auth.uid()::text)
	);

create policy "robot thumbnails: owners delete their folder"
	on storage.objects for delete
	to authenticated
	using (
		bucket_id = 'robot-thumbnails'
		and (storage.foldername(name))[1] = (select auth.uid()::text)
	);
