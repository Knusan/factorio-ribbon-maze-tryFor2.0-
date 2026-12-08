--[[
   Copyright 2018 H8UL

   Permission is hereby granted, free of charge, to any person obtaining a copy
   of this software and associated documentation files (the "Software"), to deal
   in the Software without restriction, including without limitation the rights
   to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
   copies of the Software, and to permit persons to whom the Software is
   furnished to do so, subject to the following conditions:

   The above copyright notice and this permission notice shall be included in all
   copies or substantial portions of the Software.

   THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
   IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
   FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
   AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
   LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
   OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
   SOFTWARE.
--]]

--------------------------------------------------------
-- Configure fixed constants, and proxy any settings ---
--------------------------------------------------------

local INFINITE_PREFIX = "infinite-"
storage = storage
local function infiniteOre(entityPrototype)
    if entityPrototype.type == "resource" and
            entityPrototype.name and
            entityPrototype.name:sub(1, #INFINITE_PREFIX) == INFINITE_PREFIX then
        local infiniteOf = entityPrototype.name:sub(#INFINITE_PREFIX + 1, #(entityPrototype.name))
        return infiniteOf
    end
end

local function deadEndEnabled(settingsGlobal, resource, isNauvis)

    local entityPrototype = prototypes.entity[resource]
    if not entityPrototype then
        return false
    end
    if entityPrototype.type ~= "resource" then
        return false
    end

    if infiniteOre(entityPrototype) then
        -- infinite ores may or may not have an autoplace specification depending upon whether RSO is installed; to
        -- avoid confusion we have a specific setting to decide how to treat infinite resources
        return (not isNauvis or settingsGlobal["ribbon-maze-mod-resources"].value) and
                settingsGlobal["ribbon-maze-separate-out-infinite-ores"].value
    end

    -- On non-Nauvis planets (Space Age and modded planets), include native planet resources by default
    -- (do not let Nauvis-specific toggles disable Vulcanus coal, Gleba stone, or Aquilo crude oil)
    if not isNauvis then
        return true
    end

    if not entityPrototype.autoplace_specification then
        return false
    end

    if resource == "iron-ore" then
        return settingsGlobal["ribbon-maze-iron-ore"].value
    end

    if resource == "copper-ore" then
        return settingsGlobal["ribbon-maze-copper-ore"].value
    end

    if resource == "coal" then
        return settingsGlobal["ribbon-maze-coal"].value
    end

    if resource == "stone" then
        return settingsGlobal["ribbon-maze-stone"].value
    end

    if resource == "crude-oil" then
        return settingsGlobal["ribbon-maze-crude-oil"].value
    end

    if resource == "uranium-ore" then
        return settingsGlobal["ribbon-maze-uranium-ore"].value
    end

    return settingsGlobal["ribbon-maze-mod-resources"].value
end

local function guessAvoidStartingArea(resource)
    local prototype = prototypes.entity[resource]
    if prototype and prototype.autoplace_specification and prototype.autoplace_specification.peaks then
        -- look for a peak that reduces the influence in the starting area (as done with uranium, and certain angel's ores):
        for _,v in ipairs(prototype.autoplace_specification.peaks) do
            if v.influence and v.starting_area_weight_optimal and v.influence <= -1 and v.starting_area_weight_optimal == 1 then
                return true
            end
        end
    end
    return false
end

local function guessMixedOreStrength(resource)
    local prototype = prototypes.entity[resource]

    if guessAvoidStartingArea(resource) then
        return 0
    end

    if prototype.resource_category == "basic-solid" and
            prototype.mineable_properties and not
            prototype.mineable_properties.required_fluid and not
            prototype.infinite_resource then
        return 1
    else
        return 0
    end
end

-- AutoplaceSpecification information is limited at runtime so we build up some static information for both vanilla
-- and mods heere

local mixedOreStrengths = {}
-- vanilla
mixedOreStrengths["iron-ore"] = 4
mixedOreStrengths["copper-ore"] = 3
mixedOreStrengths["coal"] = 2
mixedOreStrengths["stone"] = 1
mixedOreStrengths["uranium-ore"] = 0
mixedOreStrengths["crude-oil"] = 0
-- space age
mixedOreStrengths["calcite"] = 2
mixedOreStrengths["sulfuric-acid-geyser"] = 0
mixedOreStrengths["scrap"] = 1
mixedOreStrengths["lithium-brine"] = 0
mixedOreStrengths["fluorine-vent"] = 0
-- bob's ores:
mixedOreStrengths["bauxite-ore"] = 0
mixedOreStrengths["cobalt-ore"] = 0
mixedOreStrengths["gem-ore"] = 0
mixedOreStrengths["gold-ore"] = 0
mixedOreStrengths["lead-ore"] = 1
mixedOreStrengths["nickel-ore"] = 0
mixedOreStrengths["quartz"] = 1
mixedOreStrengths["rutile-ore"] = 0
mixedOreStrengths["silver-ore"] = 0
mixedOreStrengths["sulfur"] = 0
mixedOreStrengths["thorium-ore"] = 0
mixedOreStrengths["tin"] = 1
mixedOreStrengths["tin-ore"] = 1
mixedOreStrengths["tungsten-ore"] = 0
mixedOreStrengths["zinc-ore"] = 0
mixedOreStrengths["ground-water"] = 0
mixedOreStrengths["lithia_water"] = 0
-- angel's refining:
mixedOreStrengths["angels-ore1"] = 2
mixedOreStrengths["angels-ore2"] = 0
mixedOreStrengths["angels-ore3"] = 2
mixedOreStrengths["angels-ore4"] = 0
mixedOreStrengths["angels-ore5"] = 2
mixedOreStrengths["angels-ore6"] = 2
-- yuoki industries:
mixedOreStrengths["y-res1"] = 1
mixedOreStrengths["y-res2"] = 1
-- dark matter replicators:
mixedOreStrengths["tenemut"] = 1
-- mad clown's ores (use automatic guessing)

-- The depths at which to add certain ores to the resource matrix (excluding some hard-coded values below to ensure
-- critical vanilla resources spawn in the first available corridor of the given depth)
local resourceCorridorDepths = {}
-- vanilla
resourceCorridorDepths["iron-ore"] = {4,10} -- 2 hardcoded below
resourceCorridorDepths["coal"] = {2} -- 4 hardcoded below
resourceCorridorDepths["copper-ore"] = {2} -- 6 hardcoded below
resourceCorridorDepths["stone"] = {2,6}
resourceCorridorDepths["crude-oil"] = {10} -- 8 hardcoded below
resourceCorridorDepths["uranium-ore"] = {} -- 10 hardcoded below
-- space age
resourceCorridorDepths["calcite"] = {2,4}
resourceCorridorDepths["sulfuric-acid-geyser"] = {4,6,8}
resourceCorridorDepths["scrap"] = {2,4,6,8,10}
resourceCorridorDepths["lithium-brine"] = {4,6,8,10}
resourceCorridorDepths["fluorine-vent"] = {6,8,10}
-- bob's ores:
resourceCorridorDepths["bauxite-ore"] = {6,8}
resourceCorridorDepths["cobalt-ore"] = {8,10}
resourceCorridorDepths["gem-ore"] = {10}
resourceCorridorDepths["gold-ore"] = {4,6}
resourceCorridorDepths["lead-ore"] = {2,4,6}
resourceCorridorDepths["nickel-ore"] = {6,8}
resourceCorridorDepths["quartz"] = {2,4}
resourceCorridorDepths["rutile-ore"] = {6,8}
resourceCorridorDepths["silver-ore"] = {4,6}
resourceCorridorDepths["sulfur"] = {4,6}
resourceCorridorDepths["thorium-ore"] = {8}
resourceCorridorDepths["tin"] = {2,4,6}
resourceCorridorDepths["tin-ore"] = {2,4,6}
resourceCorridorDepths["tungsten-ore"] = {6,8}
resourceCorridorDepths["zinc-ore"] = {4,6}
resourceCorridorDepths["ground-water"] = {6,8}
resourceCorridorDepths["lithia_water"] = {6,8}
-- angel's refining:
resourceCorridorDepths["angels-ore1"] = {2,4,6,8,10}
resourceCorridorDepths["angels-ore2"] = {4,6,8,10}
resourceCorridorDepths["angels-ore3"] = {2,4,6,8,10}
resourceCorridorDepths["angels-ore4"] = {4,6,8,10}
resourceCorridorDepths["angels-ore5"] = {2,4,6,8,10}
resourceCorridorDepths["angels-ore6"] = {2,4,6,8,10}
-- yuoki industries:
resourceCorridorDepths["y-res1"] = {2,4,6,8,10}
resourceCorridorDepths["y-res2"] = {2,4,6,8,10}
-- dark matter replicators:
resourceCorridorDepths["tenemut"] = {2,4,6,8,10}
-- mad clown's ores (use automatic guessing)

local function guessResourceCorridorDepths(resource)
    local prototype = prototypes.entity[resource]
    if prototype and prototype.infinite_resource then
        return {8,10}
    elseif guessAvoidStartingArea(resource) then
        return {6,8,10}
    else
        return {2,4,6,8,10}
    end
end

local function fitDivisor30(startSize)
    for i = startSize,30,1 do
        if 30 % i == 0 then
            return i
        end
    end
    return startSize
end

local function resourceAlignment(resource)
    local prototype = prototypes.entity[resource]
    local collisionBox = prototype.collision_box
    local sizeX = math.ceil(collisionBox.right_bottom.x - collisionBox.left_top.x)
    local sizeY = math.ceil(collisionBox.right_bottom.y - collisionBox.left_top.y)
    -- don't both if it can fit in a single tile
    if sizeX <= 1 and sizeY <= 1 then
        return nil
    end

    -- room for pipes (most large resources need them)
    sizeX = sizeX + 1
    sizeY = sizeY + 1

    -- fit equally in the 30x30 tile:
    sizeX = fitDivisor30(sizeX)
    sizeY = fitDivisor30(sizeY)

    local offsetX = math.ceil(-collisionBox.left_top.x)
    local offsetY = math.ceil(-collisionBox.left_top.y)

    local xPositions = {}
    local yPositions = {}

    for x = 0,(30-sizeX),sizeX do
        xPositions[x+offsetX] = true
    end
    for y = 0,(30-sizeY),sizeY do
        yPositions[y+offsetY] = true
    end

    return {xPositions = xPositions, yPositions = yPositions}
end

local PREFERRED_LAND_TILES = {
    nauvis = "red-desert-0",
    vulcanus = "volcanic-ash-dark",
    gleba = "midland-turquoise-bark",
    fulgora = "fulgoran-rock",
    aquilo = "snow-flat",
}

local PREFERRED_LIQUID_TILES = {
    nauvis = "water",
    vulcanus = "lava",
    gleba = "gleba-deep-lake",
    fulgora = "oil-ocean-shallow",
    aquilo = "ammoniacal-ocean",
}

local NON_NAUVIS_ENSURE_DEFAULTS = {
    ["calcite"] = {fallbackY = 3, maxY = 18},
    ["coal"] = {fallbackY = 3, maxY = 18},
    ["sulfuric-acid-geyser"] = {fallbackY = 5, maxY = 20},
    ["tungsten-ore"] = {fallbackY = 7, maxY = 24},
    ["scrap"] = {fallbackY = 3, maxY = 16},
    ["stone"] = {fallbackY = 7, maxY = 20},
    ["crude-oil"] = {fallbackY = 3, maxY = 14},
    ["lithium-brine"] = {fallbackY = 5, maxY = 18},
    ["fluorine-vent"] = {fallbackY = 7, maxY = 22},
}

local function tileBlocksLayer(tilePrototype, layer)
    return tilePrototype ~= nil and
            tilePrototype.collision_mask ~= nil and
            tilePrototype.collision_mask.layers ~= nil and
            tilePrototype.collision_mask.layers[layer] == true
end

local function sortedKeys(tbl)
    local keys = {}
    if tbl then
        for k, _ in pairs(tbl) do
            table.insert(keys, k)
        end
        table.sort(keys)
    end
    return keys
end

function isRibbonMazeSurface(surface)
    if not (surface and surface.valid) then
        return false
    end
    if surface.platform ~= nil then
        return false
    end
    return surface.planet ~= nil or surface.name == "nauvis"
end

local function isGlebaWetlandTile(tileName)
    return tileName:sub(1, 8) == "wetland-"
end

local function detectSurfaceTiles(surface, mazeWallTile)
    local surfaceName = surface.name
    local mgs = surface.map_gen_settings
    local tileSettings = mgs and mgs.autoplace_settings and mgs.autoplace_settings.tile and mgs.autoplace_settings.tile.settings
    local surfaceTileNames = sortedKeys(tileSettings)
    local surfaceTileSet = {}
    for _, name in ipairs(surfaceTileNames) do
        surfaceTileSet[name] = true
    end

    -- Pick walkable, buildable fallback land tile native to this planet
    local fallbackLandTile = PREFERRED_LAND_TILES[surfaceName]
    if not (fallbackLandTile and prototypes.tile[fallbackLandTile] and (surfaceName == "nauvis" or surfaceTileSet[fallbackLandTile])) then
        fallbackLandTile = nil
        for _, tileName in ipairs(surfaceTileNames) do
            local proto = prototypes.tile[tileName]
            if proto and tileName ~= "out-of-map" and tileName ~= mazeWallTile and
                    not proto.fluid and
                    not tileBlocksLayer(proto, "player") and
                    not tileBlocksLayer(proto, "water_tile") and
                    not tileBlocksLayer(proto, "object") then
                fallbackLandTile = tileName
                break
            end
        end
        if not fallbackLandTile then
            for _, tileName in ipairs(surfaceTileNames) do
                local proto = prototypes.tile[tileName]
                if proto and tileName ~= "out-of-map" and tileName ~= mazeWallTile and
                        not tileBlocksLayer(proto, "player") and
                        not tileBlocksLayer(proto, "water_tile") then
                    fallbackLandTile = tileName
                    break
                end
            end
        end
        fallbackLandTile = fallbackLandTile or (prototypes.tile["red-desert-0"] and "red-desert-0") or "grass-1"
    end

    -- Pick native liquid tile for row 0, water_ dead ends, and maze wall terraforming
    local waterTile = PREFERRED_LIQUID_TILES[surfaceName]
    if not (waterTile and prototypes.tile[waterTile] and (surfaceName == "nauvis" or surfaceTileSet[waterTile])) then
        waterTile = nil
        for _, tileName in ipairs(surfaceTileNames) do
            local proto = prototypes.tile[tileName]
            if proto and tileName ~= mazeWallTile and proto.fluid and
                    (tileBlocksLayer(proto, "player") or tileBlocksLayer(proto, "water_tile")) then
                waterTile = tileName
                break
            end
        end
        if not waterTile then
            for _, tileName in ipairs(surfaceTileNames) do
                local proto = prototypes.tile[tileName]
                if proto and tileName ~= mazeWallTile and proto.fluid then
                    waterTile = tileName
                    break
                end
            end
        end
    end

    local hasLiquidTile = waterTile ~= nil
    if not waterTile then
        waterTile = fallbackLandTile
    end
    local terraformingTile = waterTile

    -- Aquilo and Fulgora keep their natural ocean tiles in corridors (Fulgora still flattens deep oil near start
    -- so the first scrap is reachable by elevated rail).
    local preserveCorridorOcean = (surfaceName == "aquilo" or surfaceName == "fulgora")
    local ensureSolidDeadEnd = preserveCorridorOcean

    -- Replace impassable or unbuildable liquid tiles inside corridors with walkable native ground
    local waterTileReplacement = {}
    if surfaceName == "nauvis" then
        waterTileReplacement["water"] = "red-desert-0"
        waterTileReplacement["water-green"] = "red-desert-1"
        waterTileReplacement["deepwater"] = "red-desert-2"
        waterTileReplacement["deepwater-green"] = "red-desert-3"
    end
    if not preserveCorridorOcean then
        for _, tileName in ipairs(surfaceTileNames) do
            local proto = prototypes.tile[tileName]
            local keepGlebaWetland = (surfaceName == "gleba" and isGlebaWetlandTile(tileName))
            if proto and tileName ~= "out-of-map" and tileName ~= mazeWallTile and
                    not keepGlebaWetland and
                    not waterTileReplacement[tileName] and
                    (tileBlocksLayer(proto, "player") or tileBlocksLayer(proto, "water_tile")) then
                waterTileReplacement[tileName] = fallbackLandTile
            end
        end
        local waterTileProto = prototypes.tile[waterTile]
        if hasLiquidTile and waterTileProto and
                (tileBlocksLayer(waterTileProto, "player") or tileBlocksLayer(waterTileProto, "water_tile")) and
                not waterTileReplacement[waterTile] then
            waterTileReplacement[waterTile] = fallbackLandTile
        end
    end

    -- Nauvis-only mangroves and fish (avoid spawning Nauvis flora/fish on Gleba or modded water planets)
    local waterTileProto = prototypes.tile[waterTile]
    local hasWaterFeatures = (surfaceName == "nauvis") and (waterTileProto ~= nil and waterTileProto.fluid == "water")
    local clearCorridorCliffs = (surfaceName ~= "nauvis") and
            mgs ~= nil and mgs.cliff_settings ~= nil and
            mgs.cliff_settings.name ~= nil and mgs.cliff_settings.name ~= ""

    return waterTile, terraformingTile, fallbackLandTile, waterTileReplacement, hasWaterFeatures, hasLiquidTile, ensureSolidDeadEnd, clearCorridorCliffs
end

local function collectSurfaceResourceNames(surface, settingsGlobal)
    local isNauvis = surface.name == "nauvis"
    local mgs = surface.map_gen_settings
    local entitySettings = mgs and mgs.autoplace_settings and mgs.autoplace_settings.entity and mgs.autoplace_settings.entity.settings
    local autoplaceControls = mgs and mgs.autoplace_controls

    local candidateSet = {}
    local foundInEntitySettings = false
    if entitySettings then
        for name, _ in pairs(entitySettings) do
            local proto = prototypes.entity[name]
            if proto and proto.type == "resource" then
                candidateSet[name] = true
                foundInEntitySettings = true
            end
        end
    end

    -- Include resources registered via this surface's autoplace_controls (covers modded ores on Nauvis or modded planets)
    if (not foundInEntitySettings) or (isNauvis and settingsGlobal["ribbon-maze-mod-resources"].value) then
        for name, proto in pairs(prototypes.entity) do
            if proto.type == "resource" then
                local spec = proto.autoplace_specification
                if autoplaceControls and spec and spec.control and autoplaceControls[spec.control] then
                    candidateSet[name] = true
                elseif isNauvis and not foundInEntitySettings and spec then
                    candidateSet[name] = true
                end
            end
        end
    end

    -- Include infinite-* equivalents for any resource present on this surface
    for name, proto in pairs(prototypes.entity) do
        local finiteOre = infiniteOre(proto)
        if finiteOre and candidateSet[finiteOre] then
            candidateSet[name] = true
        end
    end

    return sortedKeys(candidateSet)
end

-- Shared global configuration (settings & prototype-wide data). Per-planet tile/resource data is built by
-- createSurfaceMazeConfig(baseConfig, surface).
function createRibbonMazeConfig()
    local settingsGlobal = settings.global

    local fish = {}
    for _, name in ipairs(sortedKeys(prototypes.entity)) do
        if prototypes.entity[name].type == "fish" then
            table.insert(fish, name)
        end
    end

    local minMixedResourcesPatchworkSize = settingsGlobal["ribbon-maze-mixed-patchwork-min"].value
    local maxMixedResourcesPatchworkSize = settingsGlobal["ribbon-maze-mixed-patchwork-max"].value
    if maxMixedResourcesPatchworkSize < minMixedResourcesPatchworkSize then
        maxMixedResourcesPatchworkSize = minMixedResourcesPatchworkSize
    end

    return {
        terraformingPrototypesEnabled = true,
        mazeWallTile = "water-green",
        mazeDefaultWidthChunks = settingsGlobal["ribbon-maze-blocks"].value,
        mazeMaxWidthChunks = 70,
        mazeBlockSize = settingsGlobal["ribbon-maze-block-size"].value,
        resourceStretchFactor = settingsGlobal["ribbon-maze-resource-stretch-factor"].value,
        infiniteOreStretchFactor = settingsGlobal["ribbon-maze-infinite-ore-stretch-factor"].value,
        minMixedResourcesPatchworkSize = minMixedResourcesPatchworkSize,
        maxMixedResourcesPatchworkSize = maxMixedResourcesPatchworkSize,
        clearMazeStartChunks = settingsGlobal["ribbon-maze-clear-start"].value,
        loopChance = settingsGlobal["ribbon-maze-loop-chance"].value,
        clearingChance = settingsGlobal["ribbon-maze-clearing-chance"].value,
        clearingSizeMax = settingsGlobal["ribbon-maze-clearing-size-max"].value,
        mangroveDensity = settingsGlobal["ribbon-maze-mangrove-density"].value,
        mangroveGreenRawRatio = settingsGlobal["ribbon-maze-green-raw-ratio"].value,
        fishPerChunk = 10,
        fishList = fish,
    }
end

-- Build per-planet configuration derived from the surface's own map_gen_settings (works for Nauvis, all Space Age
-- planets, and modded planets).
function createSurfaceMazeConfig(baseConfig, surface)
    local settingsGlobal = settings.global
    local isNauvis = surface.name == "nauvis"
    local candidateNames = collectSurfaceResourceNames(surface, settingsGlobal)
    local candidateSet = {}
    for _, name in ipairs(candidateNames) do
        candidateSet[name] = true
    end

    local waterTile, terraformingTile, fallbackLandTile, waterTileReplacement, hasWaterFeatures, hasLiquidTile, ensureSolidDeadEnd, clearCorridorCliffs = detectSurfaceTiles(surface, baseConfig.mazeWallTile)

    local resourceMatrix = {
        [2] = {},
        [4] = {},
        [6] = {},
        [8] = {},
        [10] = {},
    }

    local mixedOresPreferred = settingsGlobal["ribbon-maze-mixed-preferred"].value

    local function enabledOnSurface(resource)
        return candidateSet[resource] == true and deadEndEnabled(settingsGlobal, resource, isNauvis)
    end

    local resources = {}
    local enabledResourceList = {}
    local mixedResources = {}
    local forcedMixedResources = {}
    local specialDeadEnds = {}

    local infiniteOres
    if not settingsGlobal["ribbon-maze-separate-out-infinite-ores"].value then
        infiniteOres = {}
    else
        infiniteOres = nil
    end

    for _, name in ipairs(candidateNames) do
        local prototype = prototypes.entity[name]
        if deadEndEnabled(settingsGlobal, name, isNauvis) then
            resources[name] = true
            table.insert(enabledResourceList, name)

            local mixedOreStrength = mixedOreStrengths[name]
            if mixedOreStrength == nil then
                mixedOreStrength = guessMixedOreStrength(name)
            end

            for _ = 1, mixedOreStrength do
                table.insert(mixedResources, name)
            end
            if mixedOreStrength > 0 then
                table.insert(forcedMixedResources, name)
            end
        elseif infiniteOres then
            local finiteOre = infiniteOre(prototype)
            if finiteOre and enabledOnSurface(finiteOre) then
                infiniteOres[finiteOre] = name
                resources[name] = true
            end
        end
    end

    -- Mixed patches only make sense on Nauvis or planets with 2+ basic solid ores (e.g. Vulcanus coal + calcite)
    local allowMixed = (isNauvis and #mixedResources > 0) or (#forcedMixedResources >= 2)

    -- Preserve Nauvis first-corridor guarantees when those resources exist on this surface
    if mixedOresPreferred and allowMixed then
        table.insert(resourceMatrix[2], "mixed_")
        table.insert(resourceMatrix[4], "mixed_")
        table.insert(resourceMatrix[6], "mixed_")
    else
        if enabledOnSurface("iron-ore") then
            table.insert(resourceMatrix[2], "iron-ore")
        end
        if enabledOnSurface("coal") then
            table.insert(resourceMatrix[4], "coal")
        end
        if enabledOnSurface("copper-ore") then
            table.insert(resourceMatrix[6], "copper-ore")
        end
    end

    if enabledOnSurface("crude-oil") then
        table.insert(resourceMatrix[8], "crude-oil")
    end

    if enabledOnSurface("uranium-ore") then
        table.insert(resourceMatrix[10], "uranium-ore")
    end

    if settingsGlobal["ribbon-maze-water-resource"].value and hasLiquidTile then
        table.insert(resourceMatrix[8], "water_")
        table.insert(resourceMatrix[10], "water_")
    end

    for _, name in ipairs(enabledResourceList) do
        local mixedOreStrength = mixedOreStrengths[name]
        if mixedOreStrength == nil then
            mixedOreStrength = guessMixedOreStrength(name)
        end

        local depths = resourceCorridorDepths[name] or guessResourceCorridorDepths(name)
        for _, depth in ipairs(depths) do
            if not resourceMatrix[depth] then
                resourceMatrix[depth] = {}
            end
            if mixedOresPreferred and allowMixed and mixedOreStrength > 0 then
                table.insert(resourceMatrix[depth], "mixed_")
            else
                table.insert(resourceMatrix[depth], name)
            end
        end
    end

    -- Gleba progression depends on fertile Yumako/Jellynut soils and stromatolites, not just stone
    if surface.name == "gleba" then
        if prototypes.tile["natural-yumako-soil"] and prototypes.entity["yumako-tree"] then
            specialDeadEnds["gleba_yumako_"] = true
            for _, depth in ipairs({2, 4, 6}) do
                table.insert(resourceMatrix[depth], "gleba_yumako_")
            end
        end
        if prototypes.tile["natural-jellynut-soil"] and prototypes.entity["jellystem"] then
            specialDeadEnds["gleba_jellynut_"] = true
            for _, depth in ipairs({2, 4, 6}) do
                table.insert(resourceMatrix[depth], "gleba_jellynut_")
            end
        end
        if prototypes.entity["iron-stromatolite"] and prototypes.entity["copper-stromatolite"] then
            specialDeadEnds["gleba_stromatolites_"] = true
            for _, depth in ipairs({2, 4}) do
                table.insert(resourceMatrix[depth], "gleba_stromatolites_")
            end
        end
    end

    -- Guarantee every even depth 2..10 has at least one choice if this planet has any enabled resources
    if #enabledResourceList > 0 then
        for depth = 2, 10, 2 do
            if not resourceMatrix[depth] or #resourceMatrix[depth] == 0 then
                resourceMatrix[depth] = {}
                for _, name in ipairs(enabledResourceList) do
                    table.insert(resourceMatrix[depth], name)
                end
            end
        end
    end

    local resourceMatrixMax = 10
    for k, _ in pairs(resourceMatrix) do
        if k > resourceMatrixMax then
            resourceMatrixMax = k
        end
    end

    local ensureResources = {}
    if isNauvis then
        if enabledOnSurface("crude-oil") then
            ensureResources["crude-oil"] = {
                fallbackY = 9,
                maxY = 32,
                reveal = settingsGlobal["ribbon-maze-chart-nearby-crude-oil"].value,
            }
        end
        if enabledOnSurface("uranium-ore") then
            ensureResources["uranium-ore"] = {
                fallbackY = 17,
                maxY = 32,
                reveal = settingsGlobal["ribbon-maze-chart-nearby-uranium-ore"].value,
            }
        end
    else
        for _, name in ipairs(enabledResourceList) do
            local preset = NON_NAUVIS_ENSURE_DEFAULTS[name]
            if preset then
                ensureResources[name] = {
                    fallbackY = preset.fallbackY,
                    maxY = preset.maxY,
                    reveal = false,
                }
            else
                local proto = prototypes.entity[name]
                local isBasicSolid = proto and proto.resource_category == "basic-solid" and not (proto.mineable_properties and proto.mineable_properties.required_fluid)
                ensureResources[name] = {
                    fallbackY = isBasicSolid and 5 or 9,
                    maxY = 28,
                    reveal = false,
                }
            end
        end
        if specialDeadEnds["gleba_yumako_"] then
            ensureResources["gleba_yumako_"] = {fallbackY = 3, maxY = 18, reveal = false}
        end
        if specialDeadEnds["gleba_jellynut_"] then
            ensureResources["gleba_jellynut_"] = {fallbackY = 5, maxY = 18, reveal = false}
        end
        if specialDeadEnds["gleba_stromatolites_"] then
            ensureResources["gleba_stromatolites_"] = {fallbackY = 3, maxY = 14, reveal = false}
        end
    end

    local resourceAlignments = {}
    for r, _ in pairs(resources) do
        local alignment = resourceAlignment(r)
        if alignment then
            resourceAlignments[r] = alignment
        end
    end

    local surfaceConfig = {}
    for k, v in pairs(baseConfig) do
        surfaceConfig[k] = v
    end

    if surface.name == "vulcanus" then
        surfaceConfig.clearMazeStartChunks = math.max(baseConfig.clearMazeStartChunks, baseConfig.mazeBlockSize <= 32 and 3 or 2)
        -- Matches data-updates.lua demolisher bands: safe y >= -352, first worm band -672 <= y < -352
        surfaceConfig.vulcanusSafeMaxY = math.floor(1 + 352 / baseConfig.mazeBlockSize)
        surfaceConfig.vulcanusFirstWormMaxY = math.floor(1 + 672 / baseConfig.mazeBlockSize)
        for name, spec in pairs(ensureResources) do
            if name == "tungsten-ore" then
                spec.minY = surfaceConfig.vulcanusSafeMaxY + 1
                spec.maxY = surfaceConfig.vulcanusFirstWormMaxY
                spec.pathMaxY = surfaceConfig.vulcanusFirstWormMaxY
                spec.fallbackY = surfaceConfig.vulcanusSafeMaxY + 1
            else
                spec.minY = 1
                spec.maxY = surfaceConfig.vulcanusSafeMaxY
                spec.pathMaxY = surfaceConfig.vulcanusSafeMaxY
            end
        end
    end

    surfaceConfig.surfaceName = surface.name
    surfaceConfig.waterTile = waterTile
    surfaceConfig.terraformingTile = terraformingTile
    surfaceConfig.fallbackLandTile = fallbackLandTile
    surfaceConfig.waterTileReplacement = waterTileReplacement
    surfaceConfig.hasWaterFeatures = hasWaterFeatures
    surfaceConfig.hasLiquidTile = hasLiquidTile
    surfaceConfig.ensureSolidDeadEnd = ensureSolidDeadEnd
    surfaceConfig.clearCorridorCliffs = clearCorridorCliffs
    surfaceConfig.allowMixed = allowMixed
    surfaceConfig.specialDeadEnds = specialDeadEnds
    surfaceConfig.ensureResources = ensureResources
    surfaceConfig.resources = resources
    surfaceConfig.resourceAlignments = resourceAlignments
    surfaceConfig.infiniteOres = infiniteOres
    surfaceConfig.mixedResources = mixedResources
    surfaceConfig.forcedMixedResources = forcedMixedResources
    surfaceConfig.mixedResourcesMultiplier = #forcedMixedResources > 0 and math.max(#forcedMixedResources / 4, 1) or 1
    surfaceConfig.resourceMatrix = resourceMatrix
    surfaceConfig.resourceMatrixMax = resourceMatrixMax

    return surfaceConfig
end
