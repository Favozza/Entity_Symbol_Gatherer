-- generated_creatures.lua
-- Surveys EVERY procedurally-generated creature race in the loaded world:
-- forgotten beasts, titans, demons, and the night-creature family
-- (bogeymen, nightmares, night trolls, and necromancer/goblin-leader
-- experiments). For each one it prints the token, appearance
-- description, and cross-references world.history.figures for status
-- (dead/year, or "never manifested").
--
-- Detection is based on the raw CREATURE token prefix, verified against
-- actual extracted raws for each type (not guessed flag names):
--   FORGOTTEN_BEAST_<n>   -> forgotten beast
--   TITAN_<n>             -> titan
--   DEMON_<n>             -> demon
--   NIGHT_CREATURE_<n>    -> night creature (subtyped further by name:
--                            bogeyman / nightmare / night troll / other)
--   HFEXP<n>...           -> experiment
--
-- NOT covered here: megabeasts/semi-megabeasts (dragon, bronze colossus,
-- roc, hydra, giant). Those are fixed vanilla creature types, not
-- unique per-world races -- their identity lives on the historical
-- figure, not a one-off creature_raw, so they need a different approach
-- (walking history.figures, like hf_appearance.lua does).
--
-- Usage: same as the other scripts in this set.

local function safe(f, ...)
    local ok, r = pcall(f, ...)
    if ok then return r end
end

if not dfhack.isWorldLoaded() then
    qerror('No world data loaded yet. Try again after loading the save.')
end

local function classify(raw)
    local id = safe(function() return raw.creature_id end)
    if not id then return nil end

    if id:match('^FORGOTTEN_BEAST_%d') then
        return 'Forgotten Beast'
    elseif id:match('^TITAN_%d') then
        return 'Titan'
    elseif id:match('^DEMON_%d') then
        return 'Demon'
    elseif id:match('^NIGHT_CREATURE_%d') then
        local n = (safe(function() return raw.name[0] end) or ''):lower()
        if n:find('bogeyman', 1, true) then
            return 'Night Creature -- Bogeyman'
        elseif n:find('nightmare', 1, true) then
            return 'Night Creature -- Nightmare'
        elseif n:match('^were') then
            return 'Night Creature -- Werebeast'
        else
            -- Night trolls get randomized flavor names ("hag of twilight",
            -- etc.) rather than a fixed generic name like bogeyman/
            -- nightmare/werebeast, so there's no string to match on.
            -- Whatever's left after excluding those three known patterns
            -- is night troll by elimination.
            return 'Night Creature -- Night Troll'
        end
    elseif id:match('^HFEXP%d') then
        return 'Experiment'
    end

    -- Fallback for the forgotten-beast case in case token numbering
    -- ever changes: the generic name is a stable second signal.
    local n = safe(function() return raw.name[0] end)
    if n and n:lower() == 'forgotten beast' then
        return 'Forgotten Beast'
    end

    return nil
end

local function get_description(raw)
    local d = safe(function() return raw.description end)
    if d and d ~= '' then return d end
    local caste0 = safe(function() return raw.caste[0] end)
    d = caste0 and safe(function() return caste0.description end)
    if d and d ~= '' then return d end
    return nil
end

local out = {}
out[#out + 1] = 'Procedurally-generated creatures'
out[#out + 1] = ('generated %s'):format(os.date('%Y-%m-%d %H:%M:%S'))

-- group results by category so the report reads like a table of contents
local by_category = {}
local counts = {}
local total = 0

for race_id, raw in ipairs(df.global.world.raws.creatures.all) do
    local category = classify(raw)
    if category then
        total = total + 1
        counts[category] = (counts[category] or 0) + 1
        by_category[category] = by_category[category] or {}

        local token = safe(function() return raw.creature_id end) or ('race#' .. tostring(race_id))
        local desc = get_description(raw)

        local lines = {}
        lines[#lines + 1] = ('=== %s ==='):format(token)
        lines[#lines + 1] = desc and ('Appearance: ' .. desc) or 'Appearance: (no description field on this raw)'

        local hf_lines = {}
        for _, hf in ipairs(df.global.world.history.figures) do
            if hf.race == race_id - 1 then -- ipairs is 1-based, df vector is 0-based
                local name = safe(function() return dfhack.translation.translateName(hf.name, true) end) or '(unnamed)'
                local dead = safe(function() return hf.died_year end)
                local status = (dead and dead >= 0) and ('died year ' .. dead) or 'still alive/unaccounted for'
                hf_lines[#hf_lines + 1] = ('  %s -- %s'):format(name, status)
            end
        end
        if #hf_lines > 0 then
            lines[#lines + 1] = 'Historical figure(s):'
            for _, l in ipairs(hf_lines) do lines[#lines + 1] = l end
        else
            lines[#lines + 1] = 'Historical figure(s): none found (defined but never manifested)'
        end

        table.insert(by_category[category], table.concat(lines, '\n'))
    end
end

local category_order = {
    'Forgotten Beast', 'Titan', 'Demon',
    'Night Creature -- Night Troll', 'Night Creature -- Bogeyman', 
    'Night Creature -- Nightmare', 'Night Creature -- Werebeast',
    'Experiment',
}
for _, category in ipairs(category_order) do
    if by_category[category] then
        out[#out + 1] = ''
        out[#out + 1] = ('################################################## %s (%d) ##################################################'):format(category, counts[category])
        for _, entry in ipairs(by_category[category]) do
            out[#out + 1] = ''
            out[#out + 1] = entry
        end
    end
end

out[#out + 1] = ''
out[#out + 1] = ('Total procedurally-generated creatures found: %d'):format(total)

local world_name = safe(dfhack.world.ReadWorldFolder)
    or safe(function() return dfhack.translation.translateName(df.global.world.world_data.name, true) end)
    or 'world'
world_name = tostring(world_name):gsub('[^%w_%-]', '_')
local path = ('%s/generated_creatures_%s.txt'):format(dfhack.getDFPath(), world_name)

local f = assert(io.open(path, 'w'))
f:write(table.concat(out, '\n'), '\n')
f:close()

print(('generated_creatures: found %d generated creature(s) across %d categories, wrote report to %s')
    :format(total, (function() local n=0 for _ in pairs(counts) do n=n+1 end return n end)(), path))

-- END OF generated_creatures.lua