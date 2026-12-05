-- Forgiving address lookup, now also forgiving of suburb misspellings.
--
-- Builds on 20261205000720_forgiving_address_lookup. When the exact NSW lookup finds
-- nothing, the retry first checks the typed suburb (after trim_address_suburb strips
-- "NSW"/postcode) against the known suburbs: every suburb_name and alias in
-- public.suburb_aliases. If it is not one of them, the closest known suburb is used
-- instead, provided it is unambiguous and within 1 edit (names of 6 characters or
-- fewer) or 2 edits. The street retry then runs with the corrected suburb, so
-- "4924 THE BUCKETTS WAY" + "BURREL CREEK" resolves, as does a street and suburb
-- typo together. Unknown suburbs that are not close to a known one are left as typed.
--
-- Corrected matches log message 'fuzzy: <typed street> / <typed suburb>'.
-- Timing is unchanged: still at most one extra NSW call, under the same limits.

create or replace function private.addresspoint_lookup(address_text text, given_suburb text, in_srid_value integer, out_srid_value integer)
 returns table(return_status integer, valid_address text, principaladdresssiteoid integer, gurasid integer, addresspoint_geom geometry, community text, message text)
 language plpgsql
 set search_path to 'public', 'extensions'
as $function$
declare
    var_started timestamptz := clock_timestamp();
    var_where_clause text;
    var_status integer;
    var_error json;
    var_features json;
    var_feature json;
    var_lookup_geom geometry;
    var_have_community boolean;
    var_community text;
    var_added_to_project text;
    var_current boolean;
    var_custom_address record;
    -- forgiving retry
    var_note text;
    var_input text;
    var_number text;
    var_street text;
    var_suburb text;
    var_suburbs text[];
    var_fuzzy_where text;
    var_fuzzy_status integer;
    var_fuzzy_features json;
    var_best record;
    var_max_distance integer;
    var_suburb_best record;
begin
    -- First check if the address exists in custom_address table
    SELECT * INTO var_custom_address
    FROM public.custom_address
    WHERE upper(address) LIKE upper(address_text) || '%'
      AND (enddate IS NULL OR enddate > now())
    ORDER BY startdate DESC
    LIMIT 1;

    if FOUND THEN
        -- Use the custom address record
        with f as (
            select
                status,
                "content"::json -> 'features' as features,
                "content"::json -> 'error' as errors
            from private.nsw_addressing_query(
                'where=principaladdresssiteoid%3D' || var_custom_address.principaladdresssiteoid::text
                || '&outFields=*&returnGeometry=true&outSR=' || out_srid_value::text || '&f=geojson',
                'GET', 'addresspoint_lookup'
            )
        )
        select status, features, errors into var_status, var_features, var_error from f;

        if var_features::text != '[]' then
            select json_array_elements_text(var_features) into var_feature;
            select ST_SetSRID(ST_Transform(ST_GeomFromGeoJSON(var_feature::json -> 'geometry'), in_srid_value), in_srid_value) into var_lookup_geom;

            return query
                select 200 as return_status,
                    var_custom_address.address as valid_address,
                    var_custom_address.principaladdresssiteoid::integer as principaladdresssiteoid,
                    (var_feature::json -> 'properties' ->> 'gurasid')::int as gurasid,
                    ST_SetSRID(ST_GeomFromGeoJSON(var_feature::json -> 'geometry'), out_srid_value) as addresspoint_geom,
                    var_custom_address.community as community,
                    var_custom_address.startdate::text as message;
        else
            return query
            select 404 as return_status, '' as valid_address, 0 as principaladdresssiteoid, 0 as gurasid,
                ST_GeomFromText('POINT EMPTY') as addresspoint_geom, '' as community,
                'No features found for principaladdresssiteoid: ' || var_custom_address.principaladdresssiteoid::text as message;
        end if;
    else
        -- If not found in custom_address, proceed with the original geocoding logic
        select * from public.get_query_address(upper(address_text), upper(given_suburb)) into var_where_clause;

        with f as (
            select
                status,
                "content"::json -> 'features' as features,
                "content"::json -> 'error' as errors
            from private.nsw_addressing_query(
                'where=' || var_where_clause || '&outFields=*&returnGeometry=true&outSR=' || out_srid_value::text || '&f=geojson',
                'GET', 'addresspoint_lookup'
            )
        )
        select status, features, errors into var_status, var_features, var_error from f;

        -- Forgiving retry: same house number, same suburb(s), closest street name.
        if var_status = 200 and var_error is null and var_features::text = '[]'
           and coalesce(btrim(given_suburb), '') <> ''
           and clock_timestamp() - var_started < interval '1.5 seconds' then

            var_input  := upper(btrim(regexp_replace(address_text, '\s+', ' ', 'g')));
            var_number := substring(var_input from '^(\S+) ');
            var_street := regexp_replace(substring(var_input from '^\S+ (.+)$'), '^THE ', '');
            -- 1 edit for short street names, else 2
            var_max_distance := 2 - (length(var_street) <= 6)::int;

            if var_number ~ '^[0-9][0-9A-Z/-]*$' and coalesce(var_street, '') <> '' then
                select public.trim_address_suburb(upper(given_suburb)) into var_suburb;

                -- Suburb typo: swap an unknown suburb for the closest known one.
                if not exists (
                    select 1 from public.suburb_aliases sa
                    where sa.suburb_name = var_suburb or var_suburb = any(sa.aliases)
                ) then
                    select k.known, k.d, k.second_d
                      into var_suburb_best
                      from (
                          select n.known, lv.d,
                                 lead(lv.d) over (order by lv.d) as second_d,
                                 row_number() over (order by lv.d) as rn
                          from (
                              select sa.suburb_name as known from public.suburb_aliases sa
                              union
                              select unnest(sa.aliases) from public.suburb_aliases sa
                          ) n
                          cross join lateral (select levenshtein(n.known, var_suburb) as d) lv
                      ) k
                      where k.rn = 1;

                    if found
                       and var_suburb_best.d <= 2 - (length(var_suburb) <= 6)::int
                       and (var_suburb_best.second_d is null or var_suburb_best.second_d > var_suburb_best.d) then
                        var_suburb := var_suburb_best.known;
                    end if;
                end if;

                select array[var_suburb] || coalesce(sa.aliases, '{}')
                  into var_suburbs
                  from (select 1) x
                  left join public.suburb_aliases sa on sa.suburb_name = var_suburb;

                select 'address LIKE ''' || var_number || ' %'' AND ('
                       || string_agg('address LIKE ''% ' || replace(s, '''', '''''') || '''', ' OR ')
                       || ')'
                  into var_fuzzy_where
                  from unnest(var_suburbs) s;

                perform http_set_curlopt('CURLOPT_TIMEOUT_MS', '3000');
                select q.status, q."content"::json -> 'features'
                  into var_fuzzy_status, var_fuzzy_features
                  from private.nsw_addressing_query(
                      'where=' || urlencode(var_fuzzy_where)
                      || '&outFields=*&returnGeometry=true&outSR=' || out_srid_value::text || '&f=geojson',
                      'GET', 'addresspoint_lookup_fuzzy'
                  ) q;
                perform http_set_curlopt('CURLOPT_TIMEOUT_MS', '7000');

                if var_fuzzy_status = 200 and json_typeof(var_fuzzy_features) = 'array' then
                    -- Score each distinct candidate address. Candidate street = address minus
                    -- "<number> " and minus the longest matching " <suburb>", leading THE dropped.
                    select r.feature, r.distance, r.second_distance
                      into var_best
                      from (
                          select c.f as feature, c.d as distance,
                                 lead(c.d) over (order by c.d) as second_distance,
                                 row_number() over (order by c.d) as rn
                          from (
                              select distinct on (a.addr) feat as f, lv.d
                              from json_array_elements(var_fuzzy_features) feat
                              cross join lateral (select upper(feat -> 'properties' ->> 'address') as addr) a
                              cross join lateral (
                                  select s as sub from unnest(var_suburbs) s
                                  where a.addr like '% ' || s
                                  order by length(s) desc limit 1
                              ) m
                              cross join lateral (select levenshtein(
                                  regexp_replace(
                                      substr(a.addr, length(var_number) + 2,
                                             length(a.addr) - length(var_number) - 2 - length(m.sub)),
                                      '^THE ', ''),
                                  var_street) as d) lv
                              where a.addr like var_number || ' %'
                              order by a.addr
                          ) c
                      ) r
                      where r.rn = 1;

                    -- Accept only a close, unambiguous match (see var_max_distance).
                    if found
                       and var_best.distance <= var_max_distance
                       and (var_best.second_distance is null or var_best.second_distance > var_best.distance) then
                        var_features := json_build_array(var_best.feature);
                        var_note := 'fuzzy: ' || var_input || ' / ' || upper(btrim(given_suburb));
                    end if;
                end if;
            end if;
        end if;

        if var_status = 200 then
            if var_error is null then
                if var_features::text = '[]' then
                    return query
                    select 404 as return_status, '' as valid_address, 0 as principaladdresssiteoid, 0 as gurasid,
                        ST_GeomFromText('POINT EMPTY') as addresspoint_geom, '' as community, var_where_clause as message;
                else
                    select json_array_elements_text(var_features) into var_feature;
                    select ST_SetSRID(ST_Transform(ST_GeomFromGeoJSON(var_feature::json -> 'geometry'), in_srid_value), in_srid_value) into var_lookup_geom;

                    with aa as (
                        select var_lookup_geom as lookup_geom
                    )
                    select c.community, c.added_to_project::text into var_community, var_added_to_project
                    from public.communities c
                    join aa on ST_Intersects(aa.lookup_geom, c.geom);

                    if length(var_community) > 0 then
                        select (length(var_added_to_project) > 0) into var_current;
                        if var_current = true then
                            return query
                            select 200 as return_status,
                                (var_feature::json -> 'properties' ->> 'address')::text as valid_address,
                                (var_feature::json -> 'properties' ->> 'principaladdresssiteoid')::int as principaladdresssiteoid,
                                (var_feature::json -> 'properties' ->> 'gurasid')::int as gurasid,
                                ST_SetSRID(ST_GeomFromGeoJSON(var_feature::json -> 'geometry'), out_srid_value) as addresspoint_geom,
                                var_community as community,
                                coalesce(var_note, var_have_community::text) as message;
                        else
                            return query
                            select 401 as return_status,
                                (var_feature::json -> 'properties' ->> 'address')::text as valid_address,
                                (var_feature::json -> 'properties' ->> 'principaladdresssiteoid')::int as principaladdresssiteoid,
                                (var_feature::json -> 'properties' ->> 'gurasid')::int as gurasid,
                                ST_SetSRID(ST_GeomFromGeoJSON(var_feature::json -> 'geometry'), out_srid_value) as addresspoint_geom,
                                var_community as community,
                                coalesce(var_note, var_have_community::text) as message;
                        end if;
                    else
                        return query
                        select 403 as return_status,
                            (var_feature::json -> 'properties' ->> 'address')::text as valid_address,
                            (var_feature::json -> 'properties' ->> 'principaladdresssiteoid')::int as principaladdresssiteoid,
                            (var_feature::json -> 'properties' ->> 'gurasid')::int as gurasid,
                            ST_SetSRID(ST_GeomFromGeoJSON(var_feature::json -> 'geometry'), out_srid_value) as addresspoint_geom,
                            '' as community,
                            St_AsText(var_lookup_geom) as message;
                    end if;
                end if;
            else
                return query
                select (var_error::json ->> 'code')::int as return_status, '' as valid_address, 0 as principaladdresssiteoid, 0 as gurasid,
                    ST_GeomFromText('POINT EMPTY') as addresspoint_geom, '' as community, (var_error::json ->> 'message')::text as message;
            end if;
        else
            return query
            select var_status as return_status, '' as valid_address, 0 as principaladdresssiteoid, 0 as gurasid,
                ST_GeomFromText('POINT EMPTY') as addresspoint_geom, '' as community, '' as message;
        end if;
    end if;
end;
$function$;
