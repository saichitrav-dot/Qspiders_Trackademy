-- ============================================================================
--  Trackademy v43 — owner view tolerant of a missing program link
--
--  v_item_owner resolved the effective owner by INNER-joining content_item all
--  the way up to main_subject (program). So any content under a subject whose
--  main_subject_id is NULL (not linked to a program) was DROPPED from the view —
--  it showed in the content list (that uses left joins for display) but never got
--  an owner, so Subject/Chapter/Topic/Sub-topic assignments never reflected.
--
--  Switch the joins to LEFT joins: items with a partial hierarchy still appear and
--  inherit whatever level IS assigned. Columns and semantics are otherwise
--  unchanged. (The cleaner long-term fix is also to link such subjects to a
--  program, but this stops the silent "Unassigned".)
--
--  Idempotent / safe to re-run. Run once in the Supabase SQL editor.
-- ============================================================================

drop view if exists v_item_owner;
create view v_item_owner as
  select ci.id as content_item_id,
         coalesce(ci.planned_trainer_id, t.default_trainer_id, c.default_trainer_id, s.default_trainer_id, ms.default_trainer_id) as trainer_id,
         case
           when ci.planned_trainer_id is not null then 'Sub-topic'
           when t.default_trainer_id  is not null then 'Topic'
           when c.default_trainer_id  is not null then 'Chapter'
           when s.default_trainer_id  is not null then 'Subject'
           when ms.default_trainer_id is not null then 'Program'
           else null end as level,
         case
           when ci.planned_trainer_id is not null then ci.assigned_at
           when t.default_trainer_id  is not null then t.assigned_at
           when c.default_trainer_id  is not null then c.assigned_at
           when s.default_trainer_id  is not null then s.assigned_at
           when ms.default_trainer_id is not null then ms.assigned_at
           else null end as assigned_at
  from content_item ci
  left join subtopic st     on st.id = ci.subtopic_id
  left join topic t         on t.id  = st.topic_id
  left join chapter c       on c.id  = t.chapter_id
  left join subject s       on s.id  = c.subject_id
  left join main_subject ms on ms.id = s.main_subject_id;
grant select on v_item_owner to authenticated, anon;

notify pgrst, 'reload schema';

-- verification — items the view now covers, and how many have an owner
select (select count(*) from v_item_owner)                           as items_in_view,
       (select count(*) from v_item_owner where trainer_id is not null) as items_with_owner;
