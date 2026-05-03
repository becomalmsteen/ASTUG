-- Nome e cidade visíveis para a rota demo fixa (UUID alinhado com astug_core kDemoRouteId).

UPDATE public.routes
SET name = 'D1 Carne de Vaca Goiana/SENAI'
WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';

UPDATE public.cities
SET name = 'Goiânia'
WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
