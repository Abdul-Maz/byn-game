-- «بينا غريب» — نسخة خارجية مستقلة
-- الصق هذا الملف كاملًا في Supabase ← SQL Editor ← Run (مرة واحدة)
-- الجداول مسبوقة بـ byn_ حتى لا تتعارض مع جداول «أصدقاء المخبأ» و«السؤال الشاطح» في نفس المشروع.
-- الأمان: لا وصول مباشر للجداول من المتصفح (RLS بلا سياسات + سحب الصلاحيات).
-- كل العمليات عبر دوال RPC بـ security definer تتحقق من رمز اللاعب السري (token)،
-- فلا تتسرب الكلمة ولا هوية الغريب قبل الكشف حتى لو فُحصت طلبات الشبكة.
-- اختيار الكلمة والغريب خادميًا من بنك byn_words نفسه في اللعبة الأصلية.

create table if not exists public.byn_rooms (
  code text primary key,
  phase text not null default 'lobby'
    check (phase in ('lobby','card','discuss','vote','guess','result','restart','final','ended')),
  category text not null default 'all',
  total_rounds int not null default 5 check (total_rounds in (3,5,7)),
  discuss_secs int not null default 90 check (discuss_secs in (60,90,120,180)),
  hint_on boolean not null default true,
  round_no int not null default 0,
  round_attempt int not null default 0,
  host_id uuid,
  stranger_id uuid,
  prev_stranger_id uuid,
  word text, hint text, cat_id text, cat_name text,
  used jsonb not null default '[]'::jsonb,
  clue_order uuid[] not null default '{}',
  clue_idx int not null default 0,
  discuss_ends_at timestamptz,
  paused_left int,
  vote_stage int not null default 1,
  tie_candidates uuid[],
  accused_id uuid,
  guess_options jsonb,
  result jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.byn_players (
  id uuid primary key default gen_random_uuid(),
  room_code text not null references public.byn_rooms(code) on delete cascade,
  name text not null, token text not null, join_key text not null,
  is_host boolean not null default false,
  active boolean not null default true,
  score int not null default 0,
  card_seen_round int not null default 0,
  card_seen_attempt int not null default 0,
  created_at timestamptz not null default now(),
  unique (room_code, join_key)
);
create table if not exists public.byn_votes (
  room_code text not null references public.byn_rooms(code) on delete cascade,
  round_no int not null, vote_stage int not null,
  voter_id uuid not null, target_id uuid,
  skipped boolean not null default false,
  primary key (room_code, round_no, vote_stage, voter_id)
);
create table if not exists public.byn_words (
  cat_id text not null, cat_name text not null, word text not null, hint text not null,
  primary key (cat_id, word)
);
insert into public.byn_words(cat_id,cat_name,word,hint) values
('food','أكل وشرب','كبسة','طبق يجمع الربع حوله'),
('food','أكل وشرب','قهوة عربية','تتصبّ في المجلس'),
('food','أكل وشرب','تمر','رفيق القهوة'),
('food','أكل وشرب','شاورما','تلفّ وتتاكل بسرعة'),
('food','أكل وشرب','مطبّق','يجي من الفرن حار'),
('food','أكل وشرب','برجر','وجبة سريعة مشهورة'),
('food','أكل وشرب','كنافة','حلا يذوب بالفم'),
('food','أكل وشرب','شاي نعناع','يروّق المزاج'),
('food','أكل وشرب','جريش','أكلة شعبية دافية'),
('food','أكل وشرب','شوربة عدس','تفتح النفس قبل الأكل'),
('food','أكل وشرب','عصير برتقال','منعش وبارد'),
('food','أكل وشرب','مرقوق','أكلة شتوية ثقيلة'),
('places','أماكن','مطار','منه تبدأ الرحلات'),
('places','أماكن','سوق','فيه زحمة ومساومة'),
('places','أماكن','شاطئ','رمل وموج'),
('places','أماكن','مكتبة','هدوء وكتب'),
('places','أماكن','مزرعة','خضرة وهواء نقي'),
('places','أماكن','صالة سينما','ظلام وشاشة كبيرة'),
('places','أماكن','محطة قطار','مواعيد وانتظار'),
('places','أماكن','حديقة','نزهة وتمشية'),
('places','أماكن','مستشفى','مكان العلاج'),
('places','أماكن','مدرسة','حصص وفسحة'),
('places','أماكن','ميناء','سفن وبضائع'),
('places','أماكن','مكتب','اجتماعات وأوراق'),
('home','في البيت','كنبة','مكان الراحة والسوالف'),
('home','في البيت','ثلاجة','تحفظ الأكل بارد'),
('home','في البيت','مكيّف','بدونه الصيف صعب'),
('home','في البيت','مكنسة','تنظيف سريع'),
('home','في البيت','مراية','تشوف نفسك فيها'),
('home','في البيت','غسالة','تدور وتدور'),
('home','في البيت','سجادة','تفرش الأرض'),
('home','في البيت','مصباح','ينوّر المكان'),
('home','في البيت','خزانة','تخزين وترتيب'),
('home','في البيت','فرن','منه تطلع الروائح الحلوة'),
('home','في البيت','ستارة','تحجب الشمس'),
('home','في البيت','طاولة سفرة','يجتمع حولها الأهل'),
('sport','رياضة وحركة','كرة قدم','اللعبة اللي تجمع الكل'),
('sport','رياضة وحركة','سباحة','في الماء'),
('sport','رياضة وحركة','ملاكمة','قفازات وحلبة'),
('sport','رياضة وحركة','تنس','مضرب وكرة صغيرة'),
('sport','رياضة وحركة','دراجة','عجلتين وخوذة'),
('sport','رياضة وحركة','تسلّق','طريقك لفوق'),
('sport','رياضة وحركة','كرة سلة','هدفك فوق'),
('sport','رياضة وحركة','غولف','هدوء وتركيز'),
('sport','رياضة وحركة','يوجا','تنفس وتوازن'),
('sport','رياضة وحركة','جري','سرعة ونَفَس'),
('sport','رياضة وحركة','رفع أثقال','قوة وعضلات'),
('sport','رياضة وحركة','صيد سمك','صبر على الشاطئ'),
('tech','تقنية','جوال','ما يفارق يدك'),
('tech','تقنية','سماعات','تعزلك عن العالم'),
('tech','تقنية','شاحن','ينقذك وقت الحاجة'),
('tech','تقنية','لابتوب','شغل ودراسة'),
('tech','تقنية','كاميرا','تلقط اللحظة'),
('tech','تقنية','راوتر','بدونه ما فيه نت'),
('tech','تقنية','ساعة ذكية','على معصمك دائمًا'),
('tech','تقنية','طابعة','تطلع الورق'),
('tech','تقنية','درون','يطير ويصوّر'),
('tech','تقنية','تلفزيون','شاشة المجلس'),
('tech','تقنية','لوحة مفاتيح','أزرار كثيرة'),
('tech','تقنية','تطبيق خرائط','يدلّك الطريق'),
('nature','طبيعة وحيوانات','جمل','سفينة الصحراء'),
('nature','طبيعة وحيوانات','صقر','عينه حادة'),
('nature','طبيعة وحيوانات','نخلة','رمز الكرم'),
('nature','طبيعة وحيوانات','مطر','يغيّر مزاج المدينة'),
('nature','طبيعة وحيوانات','بحر','موج وملح'),
('nature','طبيعة وحيوانات','جبل','عالي وثابت'),
('nature','طبيعة وحيوانات','قمر','ينوّر الليل'),
('nature','طبيعة وحيوانات','حصان','أصالة وسرعة'),
('nature','طبيعة وحيوانات','سمكة','تعيش في الماء'),
('nature','طبيعة وحيوانات','وردة','ريحتها تسبقها'),
('nature','طبيعة وحيوانات','رمل','يمشي بين الأصابع'),
('nature','طبيعة وحيوانات','غيمة','تمشي في السماء'),
('majlis','مجلس وكشتة','دلة','تتصبّ منها القهوة'),
('majlis','مجلس وكشتة','فنجان','صغير ويمتلي بسرعة'),
('majlis','مجلس وكشتة','مبخرة','ريحتها تملأ المكان'),
('majlis','مجلس وكشتة','عود','طيب المجالس'),
('majlis','مجلس وكشتة','كشتة','برّ وهواء'),
('majlis','مجلس وكشتة','خيمة','سقفها قماش'),
('majlis','مجلس وكشتة','حطب','يشعل النار'),
('majlis','مجلس وكشتة','تمرية','تقدم مع القهوة'),
('majlis','مجلس وكشتة','براد شاي','على النار يغلي'),
('majlis','مجلس وكشتة','مسند','تسند ظهرك عليه'),
('majlis','مجلس وكشتة','سدو','نقوش تراثية'),
('majlis','مجلس وكشتة','منقل','جمر ودفا'),
('jobs','مهن','طبيب','يشخّص ويعالج'),
('jobs','مهن','معلّم','يشرح ويوجّه'),
('jobs','مهن','طيّار','يقود في السماء'),
('jobs','مهن','طبّاخ','نكهات وأطباق'),
('jobs','مهن','مهندس','حسابات ومخططات'),
('jobs','مهن','مصوّر','عدسة ولقطة'),
('jobs','مهن','حلاق','مقص ومراية'),
('jobs','مهن','نجّار','خشب ومنشار'),
('jobs','مهن','مزارع','أرض ومحصول'),
('jobs','مهن','رجل إطفاء','يواجه النار'),
('jobs','مهن','سائق أجرة','يعرف الشوارع'),
('jobs','مهن','صيدلي','دواء ووصفة')on conflict (cat_id,word) do update set cat_name=excluded.cat_name, hint=excluded.hint;

-- ترقية تثبيت قائم (idempotent): عدّاد محاولة الجولة حتى لا تُورث رؤية البطاقة
-- عند إعادة نفس رقم الجولة بعد انسحاب الغريب. لا نُرحّل «شاهد بطاقته» القديمة:
-- بعد الترقية يعيد كل لاعب كشف بطاقته مرة، وهو الأسلم لسرية البطاقة الجديدة.
alter table public.byn_rooms add column if not exists round_attempt int not null default 0;
alter table public.byn_players add column if not exists card_seen_attempt int not null default 0;
update public.byn_rooms set round_attempt=1 where round_attempt=0 and round_no>0;

alter table public.byn_rooms enable row level security;
alter table public.byn_players enable row level security;
alter table public.byn_votes enable row level security;
alter table public.byn_words enable row level security;
revoke all on public.byn_rooms, public.byn_players, public.byn_votes, public.byn_words
  from anon, authenticated, public;

-- ===== دوال داخلية =====
create or replace function public.byn__auth(p_code text, p_token text)
returns public.byn_players language plpgsql security definer set search_path=public as $$
declare v public.byn_players;
begin
  if not exists(select 1 from byn_rooms where code=upper(trim(coalesce(p_code,'')))) then
    raise exception 'الغرفة ما عادت موجودة وانتهت جلستك، ارجع للردهة وادخل من جديد';
  end if;
  select * into v from byn_players where room_code=upper(trim(p_code)) and token=p_token;
  if not found then raise exception 'انتهت جلستك أو دخلت من جهاز ثاني، ارجع للردهة وادخل من جديد'; end if;
  return v;
end $$;

-- ترقية مضيف عند غيابه: العائد المفضّل إن كان نشطًا، وإلا أقدم لاعب نشط.
-- يقفل صف الغرفة أولًا حتى لا يتنافس ترقيتان/انتقالات متزامنة.
create or replace function public.byn__ensure_host(p_code text, p_preferred uuid default null)
returns uuid language plpgsql security definer set search_path=public as $$
declare v_room byn_rooms; v_host uuid;
begin
  select * into v_room from byn_rooms where code=p_code for update;
  if not found then return null; end if;
  if v_room.host_id is not null and exists(
      select 1 from byn_players where id=v_room.host_id and room_code=p_code and active and is_host) then
    return v_room.host_id;
  end if;
  select id into v_host from byn_players
   where room_code=p_code and active
   order by (id is distinct from p_preferred), created_at limit 1;
  update byn_players set is_host=coalesce(id=v_host,false)
   where room_code=p_code and is_host is distinct from coalesce(id=v_host,false);
  update byn_rooms set host_id=v_host,updated_at=now() where code=p_code;
  return v_host;
end $$;

create or replace function public.byn__finish(p_code text, p_accused uuid, p_guessed boolean)
returns void language plpgsql security definer set search_path=public as $$
declare v_room byn_rooms; v_deltas jsonb:='{}'::jsonb; v_counts jsonb:='{}'::jsonb; r record; v_verdict text;
begin
  select * into v_room from byn_rooms where code=p_code for update;
  -- قفل الصف + فحص الحالة: نداء ثانٍ (ضغط مزدوج/سباق) بعد الانتقال لنتيجة لا يضاعف النقاط.
  if v_room.phase not in ('vote','guess') then return; end if;
  for r in select v.target_id,count(*)::int c from byn_votes v
    join byn_players p on p.id=v.voter_id and p.active
    where v.room_code=p_code and v.round_no=v_room.round_no and v.vote_stage=v_room.vote_stage and v.target_id is not null
    group by v.target_id loop
    v_counts:=v_counts||jsonb_build_object(r.target_id::text,r.c);
  end loop;
  if p_accused is null then
    v_verdict:='tie';
    update byn_players set score=score+200 where id=v_room.stranger_id and active;
    v_deltas:=jsonb_build_object(v_room.stranger_id::text,200);
  elsif p_accused<>v_room.stranger_id then
    v_verdict:='innocent';
    update byn_players set score=score+200 where id=v_room.stranger_id and active;
    v_deltas:=jsonb_build_object(v_room.stranger_id::text,200);
  elsif p_guessed then
    v_verdict:='guessed';
    update byn_players set score=score+150 where id=v_room.stranger_id and active;
    v_deltas:=jsonb_build_object(v_room.stranger_id::text,150);
    for r in select v.voter_id from byn_votes v
      join byn_players p on p.id=v.voter_id and p.active
      where v.room_code=p_code and v.round_no=v_room.round_no
      and v.vote_stage=v_room.vote_stage and v.target_id=v_room.stranger_id and v.voter_id<>v_room.stranger_id loop
      update byn_players set score=score+50 where id=r.voter_id;
      v_deltas:=v_deltas||jsonb_build_object(r.voter_id::text,50);
    end loop;
  else
    v_verdict:='caught';
    for r in select v.voter_id from byn_votes v
      join byn_players p on p.id=v.voter_id and p.active
      where v.room_code=p_code and v.round_no=v_room.round_no
      and v.vote_stage=v_room.vote_stage and v.target_id=v_room.stranger_id and v.voter_id<>v_room.stranger_id loop
      update byn_players set score=score+100 where id=r.voter_id;
      v_deltas:=v_deltas||jsonb_build_object(r.voter_id::text,100);
    end loop;
  end if;
  update byn_rooms set phase='result', accused_id=p_accused,
    result=jsonb_build_object('verdict',v_verdict,'stranger_id',v_room.stranger_id,
      'accused_id',p_accused,'word',v_room.word,'counts',v_counts,'deltas',v_deltas),
    updated_at=now() where code=p_code;
end $$;

create or replace function public.byn__tally(p_code text)
returns void language plpgsql security definer set search_path=public as $$
declare v_room byn_rooms; v_max int; v_top uuid[]; v_opts jsonb;
begin
  select * into v_room from byn_rooms where code=p_code for update;
  if v_room.phase<>'vote' then return; end if;
  select coalesce(max(c),0) into v_max from (
    select count(*) c from byn_votes v join byn_players p on p.id=v.voter_id and p.active
     where v.room_code=p_code and v.round_no=v_room.round_no
      and v.vote_stage=v_room.vote_stage and v.target_id is not null group by v.target_id) s;
  select array_agg(target_id) into v_top from (
    select v.target_id,count(*) c from byn_votes v join byn_players p on p.id=v.voter_id and p.active
     where v.room_code=p_code and v.round_no=v_room.round_no
      and v.vote_stage=v_room.vote_stage and v.target_id is not null group by v.target_id) s where c=v_max;
  if v_top is null or array_length(v_top,1)=0 then perform byn__finish(p_code,null,false); return; end if;
  if array_length(v_top,1)>1 and v_room.vote_stage=1 then
    update byn_rooms set vote_stage=2, tie_candidates=v_top, updated_at=now() where code=p_code; return;
  end if;
  if array_length(v_top,1)>1 then perform byn__finish(p_code,null,false); return; end if;
  if v_top[1]=v_room.stranger_id then
    select jsonb_agg(w order by random()) into v_opts from (
      (select word w from byn_words where cat_id=v_room.cat_id and word<>v_room.word order by random() limit 3)
      union all select v_room.word) s;
    update byn_rooms set phase='guess', accused_id=v_top[1], guess_options=v_opts, updated_at=now() where code=p_code;
  else
    perform byn__finish(p_code,v_top[1],false);
  end if;
end $$;

create or replace function public.byn__maybe_tally(p_code text)
returns void language plpgsql security definer set search_path=public as $$
declare v_room byn_rooms; v_active int; v_done int;
begin
  select * into v_room from byn_rooms where code=p_code;
  if v_room.phase<>'vote' then return; end if;
  select count(*) into v_active from byn_players where room_code=p_code and active;
  select count(*) into v_done from byn_votes v join byn_players p on p.id=v.voter_id and p.active
   where v.room_code=p_code and v.round_no=v_room.round_no and v.vote_stage=v_room.vote_stage;
  if v_active>0 and v_done>=v_active then perform byn__tally(p_code); end if;
end $$;

create or replace function public.byn__player_left(p_code text, p_player_id uuid)
returns void language plpgsql security definer set search_path=public as $$
declare v_room byn_rooms; v_active int;
begin
  -- قفل الغرفة قبل تغيير اللاعب: ترتيب قفل موحّد مع بقية RPCs ضد السباقات.
  select * into v_room from byn_rooms where code=p_code for update;
  if not found then return; end if;
  update byn_players set active=false,is_host=false where id=p_player_id and room_code=p_code;
  if v_room.host_id=p_player_id then
    perform byn__ensure_host(p_code,null);
    select * into v_room from byn_rooms where code=p_code;
  end if;
  select count(*) into v_active from byn_players where room_code=p_code and active;
  -- result/final/lobby لا تُنهى هنا: النتيجة تتقدم للنهائية عبر byn_start حتى لو نقص العدد.
  if v_active<4 and v_room.phase in ('card','discuss','vote','guess','restart') then
    update byn_rooms set phase='ended',updated_at=now() where code=p_code; return;
  end if;
  if v_room.stranger_id=p_player_id and v_room.phase in ('card','discuss','vote') then
    delete from byn_votes where room_code=p_code and round_no=v_room.round_no;
    update byn_rooms set phase='restart',updated_at=now() where code=p_code; return;
  end if;
  if v_room.stranger_id=p_player_id and v_room.phase='guess' then
    perform byn__finish(p_code,v_room.stranger_id,false); return;
  end if;
  perform byn__maybe_tally(p_code);
end $$;

create or replace function public.byn__new_round(p_code text, p_round int)
returns void language plpgsql security definer set search_path=public as $$
declare v_room byn_rooms; v_w byn_words; v_stranger uuid; v_order uuid[]; v_start int; v_ids uuid[];
begin
  select * into v_room from byn_rooms where code=p_code for update;
  select * into v_w from byn_words
   where (v_room.category='all' or cat_id=v_room.category)
     and not (v_room.used @> jsonb_build_array(cat_id||':'||word))
   order by random() limit 1;
  if not found then
    update byn_rooms set used='[]'::jsonb where code=p_code;
    select * into v_room from byn_rooms where code=p_code;
    select * into v_w from byn_words where (v_room.category='all' or cat_id=v_room.category)
     order by random() limit 1;
  end if;
  select id into v_stranger from byn_players
   where room_code=p_code and active and id is distinct from v_room.prev_stranger_id
   order by random() limit 1;
  if v_stranger is null then
    select id into v_stranger from byn_players where room_code=p_code and active order by random() limit 1;
  end if;
  select array_agg(id order by created_at) into v_ids from byn_players where room_code=p_code and active;
  v_start:=1+floor(random()*array_length(v_ids,1))::int;
  select array_agg(v_ids[1+((v_start-1+i)%array_length(v_ids,1))]) into v_order
    from generate_series(0,array_length(v_ids,1)-1) i;
  delete from byn_votes where room_code=p_code and round_no=p_round;
  update byn_players set card_seen_attempt=0,card_seen_round=0 where room_code=p_code;
  update byn_rooms set phase='card',round_no=p_round,round_attempt=round_attempt+1,
    stranger_id=v_stranger,prev_stranger_id=v_stranger,
    word=v_w.word,hint=v_w.hint,cat_id=v_w.cat_id,cat_name=v_w.cat_name,
    used=used||jsonb_build_array(v_w.cat_id||':'||v_w.word),
    clue_order=v_order,clue_idx=0,discuss_ends_at=null,paused_left=null,
    vote_stage=1,tie_candidates=null,accused_id=null,guess_options=null,result=null,updated_at=now()
   where code=p_code;
end $$;

-- ===== دوال المتصفح (RPC) =====
create or replace function public.byn_create_room(p_name text,p_join_key text,p_token text,
  p_category text,p_rounds int,p_secs int,p_hint boolean)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_code text; v_pid uuid; v_chars text:='ABCDEFGHJKMNPQRSTUVWXYZ23456789'; i int; j int;
begin
  if length(trim(coalesce(p_name,'')))=0 then raise exception 'اكتب اسمك أولًا'; end if;
  if p_category not in ('all','food','places','home','sport','tech','nature','majlis','jobs') then p_category:='all'; end if;
  if p_rounds not in (3,5,7) then p_rounds:=5; end if;
  if p_secs not in (60,90,120,180) then p_secs:=90; end if;
  delete from byn_rooms where created_at<now()-interval '2 days';
  for i in 1..20 loop
    v_code:='';
    for j in 1..4 loop v_code:=v_code||substr(v_chars,1+floor(random()*length(v_chars))::int,1); end loop;
    begin
      insert into byn_rooms(code,category,total_rounds,discuss_secs,hint_on)
        values(v_code,p_category,p_rounds,p_secs,coalesce(p_hint,true));
      insert into byn_players(room_code,name,token,join_key,is_host)
        values(v_code,left(trim(p_name),16),p_token,p_join_key,true) returning id into v_pid;
      update byn_rooms set host_id=v_pid where code=v_code;
      return jsonb_build_object('code',v_code,'player_id',v_pid);
    exception when unique_violation then end;
  end loop;
  raise exception 'تعذّر إنشاء الغرفة، حاول مرة ثانية';
end $$;

create or replace function public.byn_join_room(p_code text,p_name text,p_join_key text,p_token text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_room byn_rooms; v_player byn_players; v_active int; v_reactivate boolean;
begin
  if length(trim(coalesce(p_name,'')))=0 then raise exception 'اكتب اسمك أولًا'; end if;
  -- قفل صف الغرفة يسرّي الانضمامات المتزامنة: فحص السعة/الاسم/المرحلة تحت القفل
  -- فلا يتجاوز العدد ١٢ مهما تزامنت الطلبات.
  select * into v_room from byn_rooms where code=upper(trim(coalesce(p_code,''))) for update;
  if not found then raise exception 'الغرفة غير موجودة، تأكد من الرمز'; end if;
  select count(*) into v_active from byn_players where room_code=v_room.code and active;
  select * into v_player from byn_players where room_code=v_room.code and join_key=p_join_key;
  if found then
    v_reactivate:=not v_player.active and v_room.phase in ('lobby','final','ended');
    if v_reactivate and v_active>=12 then raise exception 'الغرفة ممتلئة (١٢ لاعبًا كحد أقصى)'; end if;
    update byn_players set token=p_token,name=left(trim(p_name),16),
      active=case when v_room.phase in ('lobby','final','ended') then true else active end
     where id=v_player.id;
    -- غرفة بلا مضيف نشط: العائد النشط يصير مضيفًا (وإلا أقدم نشط داخل الدالة).
    perform byn__ensure_host(v_room.code,v_player.id);
    return jsonb_build_object('code',v_room.code,'player_id',v_player.id);
  end if;
  if v_room.phase<>'lobby' then raise exception 'بدأت المباراة في هذه الغرفة، انتظر مباراة جديدة أو اطلب رمزًا آخر'; end if;
  if exists(select 1 from byn_players where room_code=v_room.code and active and name=left(trim(p_name),16)) then
    raise exception 'الاسم مستخدم في الغرفة، اختر اسمًا مختلفًا'; end if;
  if v_active>=12 then raise exception 'الغرفة ممتلئة (١٢ لاعبًا كحد أقصى)'; end if;
  insert into byn_players(room_code,name,token,join_key)
    values(v_room.code,left(trim(p_name),16),p_token,p_join_key) returning id into v_player.id;
  perform byn__ensure_host(v_room.code,v_player.id);
  return jsonb_build_object('code',v_room.code,'player_id',v_player.id);
end $$;

create or replace function public.byn_state(p_code text,p_token text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_me byn_players; v_room byn_rooms; v_players jsonb; v_reveal boolean;
begin
  v_me:=byn__auth(p_code,p_token);
  select * into v_room from byn_rooms where code=v_me.room_code;
  -- إصلاح ذاتي: مضيف مفقود/غير نشط يُرقّى مكانه أقدم لاعب نشط بدل غرفة عالقة بلا مضيف.
  if (v_room.host_id is null or not exists(
      select 1 from byn_players where id=v_room.host_id and room_code=v_room.code and active and is_host))
     and exists(select 1 from byn_players where room_code=v_room.code and active) then
    perform byn__ensure_host(v_room.code,null);
    select * into v_room from byn_rooms where code=v_me.room_code;
    select * into v_me from byn_players where id=v_me.id;
  end if;
  v_reveal:=v_room.phase in ('guess','result','final');
  select coalesce(jsonb_agg(jsonb_build_object(
      'id',p.id,'name',p.name,'score',p.score,'is_host',p.is_host,'active',p.active,
      'seen',v_room.round_attempt>0 and p.card_seen_attempt=v_room.round_attempt,
      'voted',exists(select 1 from byn_votes v where v.room_code=p.room_code
        and v.round_no=v_room.round_no and v.vote_stage=v_room.vote_stage and v.voter_id=p.id)
    ) order by p.created_at),'[]'::jsonb) into v_players
    from byn_players p where p.room_code=v_room.code;
  return jsonb_build_object(
    'code',v_room.code,'phase',v_room.phase,'category',v_room.category,
    'total_rounds',v_room.total_rounds,'discuss_secs',v_room.discuss_secs,'hint_on',v_room.hint_on,
    'round_no',v_room.round_no,'round_attempt',v_room.round_attempt,'host_id',v_room.host_id,'players',v_players,
    'me',jsonb_build_object('id',v_me.id,'name',v_me.name,'is_host',v_me.is_host,'active',v_me.active),
    'cat_name',case when v_room.phase in ('card','discuss','vote','guess','result','final') then v_room.cat_name else null end,
    'my_card',case when v_room.phase in ('card','discuss','vote') and v_me.active then
      case when v_me.id=v_room.stranger_id then jsonb_build_object('stranger',true,
          'hint',case when v_room.hint_on then v_room.hint else null end)
        else jsonb_build_object('stranger',false,'word',v_room.word) end else null end,
    'clue_order',to_jsonb(v_room.clue_order),'clue_idx',v_room.clue_idx,
    'discuss_ends_at',v_room.discuss_ends_at,'paused_left',v_room.paused_left,
    'server_now',now(),
    'vote_stage',v_room.vote_stage,'tie_candidates',to_jsonb(v_room.tie_candidates),
    'my_vote',(select v.target_id from byn_votes v where v.room_code=v_room.code
      and v.round_no=v_room.round_no and v.vote_stage=v_room.vote_stage and v.voter_id=v_me.id),
    'stranger_id',case when v_reveal then v_room.stranger_id else null end,
    'word',case when v_room.phase in ('result','final') then v_room.word else null end,
    'guess_options',case when v_room.phase='guess' and v_me.id=v_room.stranger_id then v_room.guess_options else null end,
    'result',case when v_room.phase in ('result','final') then v_room.result else null end
  );
end $$;

create or replace function public.byn_update_settings(p_code text,p_token text,
  p_category text,p_rounds int,p_secs int,p_hint boolean)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_me byn_players; v_room byn_rooms;
begin
  v_me:=byn__auth(p_code,p_token);
  select * into v_room from byn_rooms where code=v_me.room_code for update;
  select * into v_me from byn_players where id=v_me.id;
  if not v_me.is_host then raise exception 'المضيف فقط يقدر يغيّر الإعدادات'; end if;
  if v_room.phase<>'lobby' then raise exception 'الإعدادات تتغير قبل بدء المباراة فقط'; end if;
  if p_category not in ('all','food','places','home','sport','tech','nature','majlis','jobs') then p_category:=v_room.category; end if;
  if p_rounds not in (3,5,7) then p_rounds:=v_room.total_rounds; end if;
  if p_secs not in (60,90,120,180) then p_secs:=v_room.discuss_secs; end if;
  update byn_rooms set category=p_category,total_rounds=p_rounds,discuss_secs=p_secs,
    hint_on=coalesce(p_hint,hint_on),updated_at=now() where code=v_room.code;
  return jsonb_build_object('ok',true);
end $$;

create or replace function public.byn_start(p_code text,p_token text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_me byn_players; v_room byn_rooms; v_active int;
begin
  v_me:=byn__auth(p_code,p_token);
  -- قفل الصف ثم إعادة قراءة اللاعب/الحالة: ضغط مزدوج لا يولّد جولتين،
  -- والطلب الثاني يرى المرحلة الجديدة فيُرفض بدل إعادة التوليد.
  select * into v_room from byn_rooms where code=v_me.room_code for update;
  select * into v_me from byn_players where id=v_me.id;
  if not v_me.is_host or not v_me.active then raise exception 'المضيف فقط يقدر يبدأ'; end if;
  select count(*) into v_active from byn_players where room_code=v_room.code and active;
  if v_room.phase='result' then
    -- تقدم لطيف: آخر جولة أو نقص النشطين عن أربعة ينهي المباراة بالنتيجة النهائية، لا تعليق.
    if v_room.round_no>=v_room.total_rounds or v_active<4 then
      update byn_rooms set phase='final',updated_at=now() where code=v_room.code;
    else perform byn__new_round(v_room.code,v_room.round_no+1); end if;
  elsif v_room.phase in ('lobby','restart') then
    if v_active<4 then raise exception 'لازم أربعة لاعبين على الأقل، الغريب يحتاج جمهور'; end if;
    if v_room.phase='lobby' then perform byn__new_round(v_room.code,1);
    else perform byn__new_round(v_room.code,v_room.round_no); end if;
  else raise exception 'ما تقدر تبدأ في هذه المرحلة'; end if;
  return jsonb_build_object('ok',true);
end $$;

create or replace function public.byn_card_seen(p_code text,p_token text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_me byn_players; v_room byn_rooms;
begin
  v_me:=byn__auth(p_code,p_token);
  select * into v_room from byn_rooms where code=v_me.room_code for update;
  -- تُسجّل الرؤية لمحاولة الجولة الحالية فقط؛ طلب متأخر من محاولة سابقة لا يعلّم الجديدة.
  if v_room.phase='card' then
    update byn_players set card_seen_attempt=v_room.round_attempt,card_seen_round=v_room.round_no
     where id=v_me.id and active;
  end if;
  return jsonb_build_object('ok',true);
end $$;

create or replace function public.byn_to_discuss(p_code text,p_token text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_me byn_players; v_room byn_rooms;
begin
  v_me:=byn__auth(p_code,p_token);
  select * into v_room from byn_rooms where code=v_me.room_code for update;
  select * into v_me from byn_players where id=v_me.id;
  if not v_me.is_host then raise exception 'المضيف فقط يقدر يبدأ النقاش'; end if;
  if v_room.phase<>'card' then raise exception 'النقاش يبدأ بعد البطاقات'; end if;
  update byn_rooms set phase='discuss',clue_idx=0,paused_left=null,
    discuss_ends_at=now()+make_interval(secs=>discuss_secs),updated_at=now() where code=v_room.code;
  return jsonb_build_object('ok',true);
end $$;

create or replace function public.byn_clue_next(p_code text,p_token text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_me byn_players; v_room byn_rooms;
begin
  v_me:=byn__auth(p_code,p_token);
  select * into v_room from byn_rooms where code=v_me.room_code for update;
  select * into v_me from byn_players where id=v_me.id;
  if not v_me.is_host then raise exception 'المضيف فقط يقدر ينقل الدور'; end if;
  if v_room.phase<>'discuss' then raise exception 'مو وقت التلميحات'; end if;
  update byn_rooms set clue_idx=least(clue_idx+1,coalesce(array_length(clue_order,1),0)),updated_at=now()
   where code=v_room.code;
  return jsonb_build_object('ok',true);
end $$;

create or replace function public.byn_timer(p_code text,p_token text,p_action text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_me byn_players; v_room byn_rooms; v_left int;
begin
  v_me:=byn__auth(p_code,p_token);
  select * into v_room from byn_rooms where code=v_me.room_code for update;
  select * into v_me from byn_players where id=v_me.id;
  if not v_me.is_host then raise exception 'المضيف فقط يقدر يتحكم بالمؤقت'; end if;
  if v_room.phase<>'discuss' then raise exception 'المؤقت في مرحلة النقاش فقط'; end if;
  if p_action='pause' and v_room.paused_left is null then
    v_left:=greatest(0,ceil(extract(epoch from (v_room.discuss_ends_at-now())))::int);
    update byn_rooms set paused_left=v_left,updated_at=now() where code=v_room.code;
  elsif p_action='resume' and v_room.paused_left is not null then
    update byn_rooms set discuss_ends_at=now()+make_interval(secs=>paused_left),paused_left=null,updated_at=now()
     where code=v_room.code;
  elsif p_action='plus30' then
    if v_room.paused_left is not null then
      update byn_rooms set paused_left=paused_left+30,updated_at=now() where code=v_room.code;
    else
      update byn_rooms set discuss_ends_at=greatest(discuss_ends_at,now())+interval '30 seconds',updated_at=now()
       where code=v_room.code;
    end if;
  end if;
  return jsonb_build_object('ok',true);
end $$;

create or replace function public.byn_to_vote(p_code text,p_token text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_me byn_players; v_room byn_rooms;
begin
  v_me:=byn__auth(p_code,p_token);
  select * into v_room from byn_rooms where code=v_me.room_code for update;
  select * into v_me from byn_players where id=v_me.id;
  if not v_me.is_host then raise exception 'المضيف فقط يقدر يبدأ التصويت'; end if;
  if v_room.phase<>'discuss' then raise exception 'التصويت يبدأ بعد النقاش'; end if;
  update byn_rooms set phase='vote',vote_stage=1,tie_candidates=null,updated_at=now() where code=v_room.code;
  return jsonb_build_object('ok',true);
end $$;

create or replace function public.byn_vote(p_code text,p_token text,p_target uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_me byn_players; v_room byn_rooms;
begin
  v_me:=byn__auth(p_code,p_token);
  select * into v_room from byn_rooms where code=v_me.room_code for update;
  select * into v_me from byn_players where id=v_me.id;
  if v_room.phase<>'vote' then raise exception 'انتهى وقت التصويت'; end if;
  if not v_me.active then raise exception 'أنت خارج هذه المباراة'; end if;
  if p_target=v_me.id then raise exception 'ما تقدر تصوّت لنفسك… أكيد'; end if;
  if v_room.vote_stage=2 and not (p_target=any(v_room.tie_candidates)) then
    raise exception 'التصويت الفاصل بين المتهمين بس'; end if;
  if not exists(select 1 from byn_players where id=p_target and room_code=v_room.code and active) then
    raise exception 'هذا اللاعب مو موجود في الغرفة'; end if;
  insert into byn_votes(room_code,round_no,vote_stage,voter_id,target_id,skipped)
    values(v_room.code,v_room.round_no,v_room.vote_stage,v_me.id,p_target,false)
    on conflict(room_code,round_no,vote_stage,voter_id)
    do update set target_id=excluded.target_id,skipped=false;
  perform byn__maybe_tally(v_room.code);
  return jsonb_build_object('ok',true);
end $$;

create or replace function public.byn_skip_player(p_code text,p_token text,p_target uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_me byn_players; v_room byn_rooms;
begin
  v_me:=byn__auth(p_code,p_token);
  select * into v_room from byn_rooms where code=v_me.room_code for update;
  select * into v_me from byn_players where id=v_me.id;
  if not v_me.is_host then raise exception 'المضيف فقط يقدر يتخطى لاعبًا'; end if;
  if v_room.phase<>'vote' then raise exception 'التخطي في مرحلة التصويت فقط'; end if;
  if not exists(select 1 from byn_players where id=p_target and room_code=v_room.code and active) then
    raise exception 'هذا اللاعب مو موجود في الغرفة'; end if;
  insert into byn_votes(room_code,round_no,vote_stage,voter_id,target_id,skipped)
    values(v_room.code,v_room.round_no,v_room.vote_stage,p_target,null,true)
    on conflict(room_code,round_no,vote_stage,voter_id) do nothing;
  perform byn__maybe_tally(v_room.code);
  return jsonb_build_object('ok',true);
end $$;

create or replace function public.byn_remove_player(p_code text,p_token text,p_target uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_me byn_players; v_room byn_rooms;
begin
  v_me:=byn__auth(p_code,p_token);
  select * into v_room from byn_rooms where code=v_me.room_code for update;
  select * into v_me from byn_players where id=v_me.id;
  if not v_me.is_host or not v_me.active then raise exception 'المضيف فقط يقدر يزيل لاعبًا'; end if;
  if p_target=v_me.id then raise exception 'للانسحاب استخدم زر الخروج'; end if;
  if not exists(select 1 from byn_players where id=p_target and room_code=v_me.room_code and active) then
    raise exception 'هذا اللاعب مو موجود في الغرفة'; end if;
  perform byn__player_left(v_me.room_code,p_target);
  return jsonb_build_object('ok',true);
end $$;

create or replace function public.byn_leave(p_code text,p_token text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_me byn_players;
begin
  v_me:=byn__auth(p_code,p_token);
  perform byn__player_left(v_me.room_code,v_me.id);
  return jsonb_build_object('ok',true);
end $$;

create or replace function public.byn_guess(p_code text,p_token text,p_word text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_me byn_players; v_room byn_rooms;
begin
  v_me:=byn__auth(p_code,p_token);
  -- قفل الصف قبل فحص المرحلة: التخمين الثاني المتزامن ينتظر ثم يرى phase=result فيُرفض،
  -- فلا تُحتسب النقاط مرتين. وbyn__finish نفسه يفحص المرحلة تحت القفل.
  select * into v_room from byn_rooms where code=v_me.room_code for update;
  select * into v_me from byn_players where id=v_me.id;
  if v_room.phase<>'guess' then raise exception 'مو وقت التخمين'; end if;
  if v_me.id<>v_room.stranger_id or not v_me.active then raise exception 'التخمين للغريب بس'; end if;
  perform byn__finish(v_room.code,v_room.stranger_id,p_word=v_room.word);
  return jsonb_build_object('ok',true);
end $$;

create or replace function public.byn_rematch(p_code text,p_token text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_me byn_players; v_room byn_rooms;
begin
  v_me:=byn__auth(p_code,p_token);
  select * into v_room from byn_rooms where code=v_me.room_code for update;
  select * into v_me from byn_players where id=v_me.id;
  if not v_me.is_host then raise exception 'المضيف فقط يقدر يبدأ مباراة جديدة'; end if;
  if v_room.phase not in ('final','ended') then raise exception 'المباراة الجديدة تبدأ بعد نهاية الحالية'; end if;
  delete from byn_votes where room_code=v_room.code;
  update byn_players set score=0,card_seen_round=0,card_seen_attempt=0 where room_code=v_room.code;
  -- used لا تُصفّر حتى لا تتكرر كلمات الجلسة عند إعادة المباراة
  update byn_rooms set phase='lobby',round_no=0,stranger_id=null,prev_stranger_id=null,
    word=null,hint=null,result=null,accused_id=null,guess_options=null,updated_at=now()
   where code=v_room.code;
  return jsonb_build_object('ok',true);
end $$;

revoke all on function public.byn__auth(text,text) from public,anon,authenticated;
revoke all on function public.byn__ensure_host(text,uuid) from public,anon,authenticated;
revoke all on function public.byn__finish(text,uuid,boolean) from public,anon,authenticated;
revoke all on function public.byn__tally(text) from public,anon,authenticated;
revoke all on function public.byn__maybe_tally(text) from public,anon,authenticated;
revoke all on function public.byn__player_left(text,uuid) from public,anon,authenticated;
revoke all on function public.byn__new_round(text,int) from public,anon,authenticated;
grant execute on function public.byn_create_room(text,text,text,text,int,int,boolean) to anon,authenticated;
grant execute on function public.byn_join_room(text,text,text,text) to anon,authenticated;
grant execute on function public.byn_state(text,text) to anon,authenticated;
grant execute on function public.byn_update_settings(text,text,text,int,int,boolean) to anon,authenticated;
grant execute on function public.byn_start(text,text) to anon,authenticated;
grant execute on function public.byn_card_seen(text,text) to anon,authenticated;
grant execute on function public.byn_to_discuss(text,text) to anon,authenticated;
grant execute on function public.byn_clue_next(text,text) to anon,authenticated;
grant execute on function public.byn_timer(text,text,text) to anon,authenticated;
grant execute on function public.byn_to_vote(text,text) to anon,authenticated;
grant execute on function public.byn_vote(text,text,uuid) to anon,authenticated;
grant execute on function public.byn_skip_player(text,text,uuid) to anon,authenticated;
grant execute on function public.byn_remove_player(text,text,uuid) to anon,authenticated;
grant execute on function public.byn_leave(text,text) to anon,authenticated;
grant execute on function public.byn_guess(text,text,text) to anon,authenticated;
grant execute on function public.byn_rematch(text,text) to anon,authenticated;
