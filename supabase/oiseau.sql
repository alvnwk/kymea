-- autorise les messages portés par un oiseau
alter table public.bottles drop constraint bottles_kind_check, add constraint bottles_kind_check check (kind in ('verre', 'fiole', 'jeanne', 'oiseau'));
