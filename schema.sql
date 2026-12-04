-- =====================================================================
--  NR Classroom IT Check — ฐานข้อมูล (Supabase / PostgreSQL)
--  วิธีใช้: Supabase Dashboard → SQL Editor → New query → วางทั้งไฟล์ → Run
--  รันซ้ำได้ปลอดภัย (idempotent)
-- =====================================================================

-- ---------- 1) ตาราง ----------
create table if not exists public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  username    text not null unique,
  name        text not null,
  role        text not null default 'inspector' check (role in ('admin','inspector')),
  active      boolean not null default true,
  created_at  timestamptz not null default now()
);

-- รายชื่อที่ผู้ดูแลอนุญาตให้ลงทะเบียน (ใช้แทนการเปิดสมัครสาธารณะ)
create table if not exists public.allowed_users (
  username    text primary key,
  name        text not null,
  role        text not null default 'inspector' check (role in ('admin','inspector')),
  created_at  timestamptz not null default now()
);

create table if not exists public.rooms (
  id          bigint generated always as identity primary key,
  name        text not null unique,
  sort        int  not null default 1000,
  active      boolean not null default true,
  created_at  timestamptz not null default now()
);

create table if not exists public.records (
  id           uuid primary key default gen_random_uuid(),
  room         text not null,                 -- เก็บเป็นชื่อห้อง เพื่อให้ประวัติอยู่แม้ลบห้องออก
  checked_at   timestamptz not null,          -- วัน-เวลาที่ตรวจ
  who          text not null default '',      -- ชื่อผู้ตรวจที่แสดง
  by_user      uuid references auth.users(id) on delete set null,
  by_username  text not null default '',
  net          text not null check (net  in ('ok','bad')),
  mic          text not null check (mic  in ('ok','bad')),
  proj         text not null check (proj in ('ok','bad')),
  comp         text not null check (comp in ('ok','bad')),
  air          text not null check (air  in ('ok','bad')),
  note         text not null default '',
  created_at   timestamptz not null default now(),
  -- ถ้ามีรายการไม่ผ่านต้องมีหมายเหตุ (ตรงกับกติกาในหน้าเว็บ)
  constraint note_required_when_bad check (
    note <> '' or (net='ok' and mic='ok' and proj='ok' and comp='ok' and air='ok')
  )
);
create index if not exists records_checked_at_idx on public.records (checked_at desc);
create index if not exists records_room_idx       on public.records (room, checked_at desc);

-- ---------- 2) ฟังก์ชันช่วยตรวจสิทธิ์ ----------
create or replace function public.is_active() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and active);
$$;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and active and role = 'admin');
$$;

-- หน้าเว็บใช้ถามว่ามีผู้ดูแลแล้วหรือยัง (เพื่อเลือกหน้า "ตั้งค่าครั้งแรก")
create or replace function public.has_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles where role = 'admin');
$$;
grant execute on function public.has_admin() to anon, authenticated;

-- ---------- 3) สร้างโปรไฟล์อัตโนมัติเมื่อมีการสมัคร ----------
--  • คนแรกของระบบ  → เป็น admin
--  • คนถัดไป      → ต้องมีชื่ออยู่ใน allowed_users ก่อน ไม่งั้นสมัครไม่ได้
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  uname text := lower(split_part(new.email, '@', 1));
  a public.allowed_users%rowtype;
begin
  if not exists (select 1 from public.profiles) then
    insert into public.profiles (id, username, name, role)
    values (new.id, uname, coalesce(nullif(new.raw_user_meta_data->>'name',''), uname), 'admin');
    return new;
  end if;

  select * into a from public.allowed_users where username = uname;
  if not found then
    raise exception 'username_not_allowed';
  end if;

  insert into public.profiles (id, username, name, role) values (new.id, uname, a.name, a.role);
  delete from public.allowed_users where username = uname;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- 4) Row Level Security ----------
alter table public.profiles      enable row level security;
alter table public.allowed_users enable row level security;
alter table public.rooms         enable row level security;
alter table public.records       enable row level security;

-- ล้างนโยบายเก่า (รันซ้ำได้)
do $$ declare p record; begin
  for p in select schemaname, tablename, policyname from pg_policies
           where schemaname='public' and tablename in ('profiles','allowed_users','rooms','records')
  loop execute format('drop policy %I on %I.%I', p.policyname, p.schemaname, p.tablename); end loop;
end $$;

-- profiles: ผู้ใช้ที่ active อ่านได้ทุกคน, แก้ได้เฉพาะ admin
create policy profiles_read   on public.profiles for select to authenticated using (id = auth.uid() or public.is_active());
create policy profiles_update on public.profiles for update to authenticated using (public.is_admin()) with check (public.is_admin());

-- allowed_users: admin เท่านั้น
create policy allowed_all on public.allowed_users for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- rooms: ทุกคนที่ active อ่าน/เพิ่มได้, แก้ไข-ลบเฉพาะ admin
create policy rooms_read   on public.rooms for select to authenticated using (public.is_active());
create policy rooms_insert on public.rooms for insert to authenticated with check (public.is_active());
create policy rooms_update on public.rooms for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy rooms_delete on public.rooms for delete to authenticated using (public.is_admin());

-- records: ทุกคนที่ active อ่าน/บันทึกได้ (บันทึกในนามตัวเองเท่านั้น), ลบเฉพาะ admin, ห้ามแก้ไข
create policy records_read   on public.records for select to authenticated using (public.is_active());
create policy records_insert on public.records for insert to authenticated
  with check (public.is_active() and by_user = auth.uid());
create policy records_delete on public.records for delete to authenticated using (public.is_admin());

-- ---------- 5) Realtime (ให้หน้าเว็บทุกเครื่องอัปเดตทันที) ----------
do $$ begin
  begin alter publication supabase_realtime add table public.records; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.rooms;   exception when duplicate_object then null; end;
end $$;

-- ---------- 6) รายชื่อห้องเริ่มต้น ----------
insert into public.rooms (name, sort) values
  ('ห้องประชุม 120', 10),
  ('ห้องประชุม 122', 20),
  ('ห้องประชุม 138', 30),
  ('ห้องประชุม 139', 40),
  ('ห้องบรรยาย 102', 50),
  ('ห้องบรรยาย 103', 60),
  ('ห้องบรรยาย 104', 70),
  ('ห้องบรรยาย 105', 80),
  ('ห้องบรรยาย 106', 90),
  ('ห้องบรรยาย 107', 100),
  ('ห้องประชุม 265', 110),
  ('ห้องประชุม 266', 120),
  ('ห้องบรรยาย 164', 130),
  ('ห้องบรรยาย 165', 140),
  ('ห้องบรรยาย 260', 150),
  ('ห้องบรรยาย 3207', 160),
  ('ห้องบรรยาย 3209', 170),
  ('ห้องบรรยาย 3303', 180),
  ('ห้องบรรยาย 3305', 190),
  ('ห้องบรรยาย 3307', 200),
  ('ห้องปฏิบัติการคอมพิวเตอร์ 159', 920),
  ('ห้องปฏิบัติการคอมพิวเตอร์ 259', 921)
on conflict (name) do nothing;
