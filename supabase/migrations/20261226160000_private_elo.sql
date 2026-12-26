-- One immutable result per private room, retained after room cleanup.
create table aamix_private.elo_players (
 user_id uuid primary key references auth.users(id) on delete cascade,
 rating integer not null default 1000, wins integer not null default 0, losses integer not null default 0
);
create table aamix_private.elo_results (
 room_id uuid primary key, host_before integer not null, guest_before integer not null,
 host_delta integer not null
);
alter table aamix_private.elo_players enable row level security;
alter table aamix_private.elo_results enable row level security;
revoke all on aamix_private.elo_players,aamix_private.elo_results from public,anon,authenticated;

create function aamix_private.score_private_match() returns trigger
language plpgsql security definer set search_path='' as $body$
declare h integer; g integer; d integer;
begin
 if old.status in ('finished','cancelled') or new.status <> 'finished'
    or new.started_at is null or new.winner is null or new.winner not in (0,1)
    or new.guest_id is null or new.guest_id=new.host_id then return new; end if;
 insert into aamix_private.elo_players(user_id)
 select id from (values(new.host_id),(new.guest_id)) u(id) order by id on conflict do nothing;
 perform user_id from aamix_private.elo_players where user_id in (new.host_id,new.guest_id)
 order by user_id for update;
 select rating into strict h from aamix_private.elo_players where user_id=new.host_id;
 select rating into strict g from aamix_private.elo_players where user_id=new.guest_id;
 d:=round(32*((1-new.winner)-1/(1+power(10::numeric,(g-h)/400.0))))::integer;
 insert into aamix_private.elo_results values(new.id,h,g,d) on conflict do nothing;
 if found then
  update aamix_private.elo_players set
   rating=rating+case when user_id=new.host_id then d else -d end,
   wins=wins+((user_id=new.host_id)=(new.winner=0))::integer,
   losses=losses+((user_id=new.host_id)<>(new.winner=0))::integer
  where user_id in (new.host_id,new.guest_id);
 end if;
 return new;
end $body$;
revoke all on function aamix_private.score_private_match() from public,anon,authenticated;
create trigger score_private_match before update of status on aamix_private.mp_rooms
 for each row when (new.status='finished') execute function aamix_private.score_private_match();

-- Preserve the existing room protocol, including realtime pushes and rematches.
do $migration$
declare src text; hook text:='if s=0 then'; addition text:=$add$
  if r.status in ('waiting','ready') then
    data:=jsonb_set(data,'{players,0,elo}',to_jsonb(coalesce((select rating from aamix_private.elo_players where user_id=r.host_id),1000)));
    if r.guest_id is not null then
      data:=jsonb_set(data,'{players,1,elo}',to_jsonb(coalesce((select rating from aamix_private.elo_players where user_id=r.guest_id),1000)));
    end if;
  elsif r.status='finished' then
    data:=data||coalesce((select jsonb_build_object('elo',jsonb_build_object(
      'before',case when s=0 then host_before else guest_before end,
      'delta',case when s=0 then host_delta else -host_delta end))
      from aamix_private.elo_results where room_id=r.id),'{}'::jsonb);
  end if;
  $add$;
begin
 src:=pg_get_functiondef('aamix_private.mp_response(uuid,uuid,integer)'::regprocedure);
 if array_length(string_to_array(src,hook),1)<>2 then raise exception 'Unexpected mp_response version'; end if;
 execute replace(src,hook,addition||hook);
end $migration$;

create function public.aamix_ranking() returns jsonb language sql stable security definer set search_path='' as $$
 with ranks as (
  select rank() over(order by p.rating desc) as position,
   left(coalesce(nullif(btrim(u.raw_user_meta_data->>'display_name'),''),'Jugador'),24) as name,
   coalesce(s.avatar_code,'') as avatar_code,p.rating as elo,p.wins,p.losses,p.user_id=auth.uid() as mine
  from aamix_private.elo_players p join auth.users u on p.user_id=u.id
  left join public.aamix_rewards_state s on s.user_id=u.id
  where auth.uid() is not null and p.wins+p.losses>0
 )
 select jsonb_build_object('players',coalesce(jsonb_agg(to_jsonb(ranks) order by position,name),'[]'::jsonb)) from ranks
$$;
revoke all on function public.aamix_ranking() from public,anon;
grant execute on function public.aamix_ranking() to authenticated;
notify pgrst,'reload schema';
-- Transaction-local fixtures run the same trigger without touching player accounts.
do $test$
declare a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid(); r uuid:=gen_random_uuid(); src text;
begin
 create temporary table elo_players (like aamix_private.elo_players including all) on commit drop;
 create temporary table elo_results (like aamix_private.elo_results including all) on commit drop;
 create temporary table test_rooms(id uuid,host_id uuid,guest_id uuid,status text,winner int,started_at timestamptz) on commit drop;
 src:=pg_get_functiondef('aamix_private.score_private_match()'::regprocedure);
 execute replace(replace(src,'aamix_private.','pg_temp.'),'SECURITY DEFINER','SECURITY INVOKER');
 create trigger score_test before update of status on test_rooms for each row execute function pg_temp.score_private_match();
 insert into test_rooms values(r,a,b,'waiting',-1,null);
 update test_rooms set status='cancelled';
 if exists(select from pg_temp.elo_players) then raise exception 'Cancelled room scored'; end if;
 update test_rooms set status='playing',started_at=now();
 update test_rooms set status='finished',winner=0;
 update test_rooms set status='finished';
 update test_rooms set status='playing';
 update test_rooms set status='finished',winner=0;
 if (select count(*) from pg_temp.elo_players where (user_id=a and rating=1016 and wins=1) or (user_id=b and rating=984 and losses=1))<>2 then raise exception 'First result or duplicate failed'; end if;
 update test_rooms set id=gen_random_uuid(),status='playing';
 update test_rooms set status='finished',winner=1;
 if (select count(*) from pg_temp.elo_players where wins=1 and losses=1 and ((user_id=a and rating=999) or (user_id=b and rating=1001)))<>2 then raise exception 'Rematch failed'; end if;
 drop table pg_temp.test_rooms,pg_temp.elo_results,pg_temp.elo_players;
 drop function pg_temp.score_private_match();
end $test$;

