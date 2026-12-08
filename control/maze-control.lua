--[[
   Copyright 2018 H8UL
   Modifications Copyright 2019 Illiander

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

require("lib.cmwc")
require("lib.maze")

storage=storage

function calculateMazePosition(config, modSurfaceInfo, coordinates)

    local topX
    local topY

    if modSurfaceInfo.mazeInfo.swapXY then
        topX = coordinates.y
        topY = -coordinates.x
    else
        topX = coordinates.x
        topY = coordinates.y
    end

    local mazeX
    local mazeY
    if config.mazeBlockSize == 32 then
        mazeX = 1 + modSurfaceInfo.mapOffset + (topX / config.mazeBlockSize)
        mazeY = 1 + (-topY / config.mazeBlockSize)
    else
        mazeX = math.ceil(1 + modSurfaceInfo.mapOffset + (topX / config.mazeBlockSize))
        mazeY = math.ceil(1 + (-topY / config.mazeBlockSize))
    end

    return {x = mazeX, y = mazeY}
end

local function calculateChunkPositionFromMazeCoordinates(config, modSurfaceInfo, mazeCoordinates)

    local topX = (mazeCoordinates.x - (1 + modSurfaceInfo.mapOffset)) * config.mazeBlockSize
    local topY = -(mazeCoordinates.y - 1) * config.mazeBlockSize

    if modSurfaceInfo.mazeInfo.swapXY then
        return {x = -topY - (config.mazeBlockSize - 32), y = topX - (config.mazeBlockSize - 32)}
    else
        return {x = topX - (config.mazeBlockSize - 32), y = topY}
    end
end

local function isFirstMazeWaterRowEdge(config, modSurfaceInfo, coordinates)

    if modSurfaceInfo.mazeInfo.swapXY then
        local x = 1 + (-coordinates.x / config.mazeBlockSize)
        return math.ceil(x) == x
    else
        local y = 1 + (-coordinates.y / config.mazeBlockSize)
        return math.ceil(y) == y
    end
end

local function isInClearMazeArea(config, modSurfaceInfo, x, y)
    if config.clearMazeStartChunks <= 0 then
        return false
    end

    local distanceFromOriginX
    if ((modSurfaceInfo.maze.numColumns - 1)/2) % 2 == 0 then
        distanceFromOriginX = x - ((modSurfaceInfo.maze.numColumns-1)/2)
    else
        distanceFromOriginX = x - ((modSurfaceInfo.maze.numColumns+1)/2)
    end
    if distanceFromOriginX < 0 then
        distanceFromOriginX = -distanceFromOriginX
    end
    return y <= config.clearMazeStartChunks+1 and distanceFromOriginX < config.clearMazeStartChunks+1
end

local function calculateResource(config, surface, modSurfaceInfo, x, y)

    if isInClearMazeArea(config, modSurfaceInfo, x, y) then
        return
    end

    local deadEnd = Maze.deadEnd(modSurfaceInfo.maze, x, y)
    if deadEnd.corridorLength == 0 then
        return
    end

    local isMazeStart = modSurfaceInfo.mazeStartCoordinates.x == x and modSurfaceInfo.mazeStartCoordinates.y == y
    local hasMixed = config.allowMixed and config.mixedResources and #config.mixedResources > 0

    local choice

    if isMazeStart and hasMixed then
        choice = "mixed_"
    else
        local possibilities = config.resourceMatrix[deadEnd.corridorLength]
        if y <= 7 and deadEnd.corridorLength == 2 and hasMixed then
            choice = "mixed_"
        elseif possibilities and #possibilities > 0 then
            if (modSurfaceInfo.corridorStats[deadEnd.corridorLength] or 0) > 0 then
                local randomIndex = Cmwc.randRange(modSurfaceInfo.resourceGridRng, 1, #possibilities)
                choice = possibilities[randomIndex]
            else
                choice = possibilities[1]
            end
        end

        modSurfaceInfo.corridorStats[deadEnd.corridorLength] = (modSurfaceInfo.corridorStats[deadEnd.corridorLength] or 0) + 1
    end

    if not choice then
        return
    end

    -- Keep tungsten out of Vulcanus's safe zone so it always requires defeating the first demolisher
    if config.vulcanusSafeMaxY and y <= config.vulcanusSafeMaxY and choice == "tungsten-ore" then
        local safeChoices = {}
        for _, name in ipairs({"calcite", "coal", "sulfuric-acid-geyser"}) do
            if config.resources[name] then
                table.insert(safeChoices, name)
            end
        end
        if #safeChoices > 0 then
            choice = safeChoices[Cmwc.randRange(modSurfaceInfo.resourceGridRng, 1, #safeChoices)]
        end
    end

    local resource = {}

    if config.resources[choice] or (config.specialDeadEnds and config.specialDeadEnds[choice]) or choice == "mixed_" or choice == "water_" then
        resource.resourceName = choice
        resource.minRand = 1.0 - (1.0 / (1+deadEnd.corridorLength/2))
        resource.rng = Cmwc.deriveNew(modSurfaceInfo.resourceGridRng)
        local distance = deadEnd.yHighest / config.resourceStretchFactor
        if distance > 400 then
            resource.resourceAmount = 400 * 400 * 400
        elseif distance >= 7 then
            resource.resourceAmount = 4 * distance * deadEnd.yHighest * distance
        else
            resource.resourceAmount = 40 * distance * deadEnd.yHighest
        end
    end

    modSurfaceInfo.resourceGrid[y] = modSurfaceInfo.resourceGrid[y] or {}
    local row = modSurfaceInfo.resourceGrid[y]
    row[x] = resource
end

function resourceAt(config, surface, modSurfaceInfo, coordinates)

    while coordinates.y > modSurfaceInfo.resourceGridCalculatedTo do
        for x = 1, modSurfaceInfo.maze.numColumns do
            calculateResource(config, surface, modSurfaceInfo, x, modSurfaceInfo.resourceGridCalculatedTo + 1)
        end
        modSurfaceInfo.resourceGridCalculatedTo = modSurfaceInfo.resourceGridCalculatedTo + 2
    end

    local row = modSurfaceInfo.resourceGrid[coordinates.y]
    if row then
        return row[coordinates.x]
    else
        return nil
    end
end

local function isClaimedFirstResource(modSurfaceInfo, x, y)
    for _, pos in pairs(modSurfaceInfo.firstResource) do
        if pos.x == x and pos.y == y then
            return true
        end
    end
    return false
end

local function findReachableDeadEnds(config, surface, modSurfaceInfo, minY, maxY)
    local maze = modSurfaceInfo.maze
    local start = modSurfaceInfo.mazeStartCoordinates
    local visited = {}
    local queue = {{x = start.x, y = start.y}}
    visited[start.y .. "," .. start.x] = true
    local deadEnds = {}
    local head = 1

    while head <= #queue do
        local curr = queue[head]
        head = head + 1

        if curr.y >= minY and curr.y <= maxY and curr.x % 2 == 1 and curr.y % 2 == 1 then
            local resource = resourceAt(config, surface, modSurfaceInfo, curr)
            if resource and resource.resourceName then
                table.insert(deadEnds, {x = curr.x, y = curr.y, resource = resource})
            end
        end

        for _, d in ipairs({{0, 1}, {0, -1}, {1, 0}, {-1, 0}}) do
            local nx = curr.x + d[1]
            local ny = curr.y + d[2]
            if nx >= 1 and nx <= maze.numColumns and ny >= 1 and ny <= maxY then
                local key = ny .. "," .. nx
                if not visited[key] and (isInClearMazeArea(config, modSurfaceInfo, nx, ny) or not Maze.wallTileAt(maze, nx, ny)) then
                    visited[key] = true
                    table.insert(queue, {x = nx, y = ny})
                end
            end
        end
    end

    return deadEnds
end

local function ensureResource(config, surface, modSurfaceInfo, chunksX, chunksY, fallbackY, desiredResource, minY, pathMaxY)
    if pathMaxY then
        local deadEnds = findReachableDeadEnds(config, surface, modSurfaceInfo, minY or 1, math.min(chunksY, pathMaxY))
        for _, entry in ipairs(deadEnds) do
            if entry.resource.resourceName == desiredResource and not isClaimedFirstResource(modSurfaceInfo, entry.x, entry.y) then
                modSurfaceInfo.firstResource[desiredResource] = {x = entry.x, y = entry.y}
                return
            end
        end
        for _, entry in ipairs(deadEnds) do
            if not isClaimedFirstResource(modSurfaceInfo, entry.x, entry.y) then
                modSurfaceInfo.firstResource[desiredResource] = {x = entry.x, y = entry.y}
                entry.resource.resourceName = desiredResource
                return
            end
        end
    end

    local startY = minY or 1
    if startY % 2 == 0 then
        startY = startY + 1
    end
    for findY = startY, chunksY, 2 do
        for findX = 1, chunksX, 2 do
            local resource = resourceAt(config, surface, modSurfaceInfo, {x=findX, y=findY})
            if resource and resource.resourceName == desiredResource then
                modSurfaceInfo.firstResource[desiredResource] = {x=findX, y=findY}
                return
            end
        end
    end

    -- Couldn't find resource near enough, so replace an unclaimed resource from fallbackY onwards
    local startFallbackY = math.max(fallbackY, startY)
    if startFallbackY % 2 == 0 then
        startFallbackY = startFallbackY + 1
    end
    for findY = startFallbackY, chunksY, 2 do
        for findX = 1, chunksX, 2 do
            if not isClaimedFirstResource(modSurfaceInfo, findX, findY) then
                local resource = resourceAt(config, surface, modSurfaceInfo, {x=findX, y=findY})
                if resource and resource.resourceName then
                    modSurfaceInfo.firstResource[desiredResource] = {x=findX, y=findY}
                    resource.resourceName = desiredResource
                    return
                end
            end
        end
    end
end

local function initModSurfaceInfo(config, surface, modSurfaceInfo)
    if modSurfaceInfo.initComplete then
        return
    end
    modSurfaceInfo.masterRng = modSurfaceInfo.masterRng or Cmwc.withSeed(surface.map_gen_settings.seed)

    modSurfaceInfo.mazeInfo = {}

    local width

    -- Factorio 2.0 fiks: Hvis planeten har 0 i bredde/høyde, betyr det uendelig overflate (Space Age standard)
    local map_width = surface.map_gen_settings.width or 0
    local map_height = surface.map_gen_settings.height or 0

    if map_width == 0 or map_height == 0 then
        -- Tving uendelige planeter som Vulcanus til å bruke standard labyrint-bredde
        width = config.mazeDefaultWidthChunks * 32
        modSurfaceInfo.mazeInfo.swapXY = false
    else
        -- Standard Nauvis-håndtering for endelige kart
        if map_height < map_width then
            width = map_height
            modSurfaceInfo.mazeInfo.swapXY = true
        else
            width = map_width
            modSurfaceInfo.mazeInfo.swapXY = false
        end

        -- Juster bredden for endelige kart (ignore chunks på sidene)
        if width <= 0 or width >= 2000000 then
            width = config.mazeDefaultWidthChunks * 32
        elseif width > config.mazeMaxWidthChunks * 32 then
            width = config.mazeMaxWidthChunks * 32
        else
            width = width - 64
        end
    end

    -- NÅ er det trygt å sjekke om bredden er stor nok, siden '0' har blitt rettet opp!
    if width < 160 then
        error('Maze too narrow, please pick a width or height of at least 160')
    end

    local chunks = (width - width % 32) / 32
    -- we need an odd number of chunks, to allow for walls e.g. |.W.W.W.|
    if chunks % 2 == 0 then
        chunks = chunks + 1
    end
    -- to start in the middle we need an odd number of chunks either side; if we don't have that then start off-centre
    if ((chunks - 1)/2) % 2 == 0 then
        modSurfaceInfo.mapOffset = (chunks-1) / 2
    else
        modSurfaceInfo.mapOffset = (chunks+1) / 2
    end

    local mazeRng = Cmwc.deriveNew(modSurfaceInfo.masterRng)

    modSurfaceInfo.maze = Maze.new(mazeRng, chunks, 0.5, config.resourceMatrixMax, config.loopChance, config.clearingChance, config.clearingSizeMax)

    modSurfaceInfo.resourceGrid = {}
    modSurfaceInfo.resourceGridCalculatedTo = 0
    modSurfaceInfo.resourceGridRng = Cmwc.deriveNew(modSurfaceInfo.masterRng)
    modSurfaceInfo.corridorStats = {}
    for c = 2,config.resourceMatrixMax,2 do
        modSurfaceInfo.corridorStats[c] = 0
    end

    modSurfaceInfo.mazeStartCoordinates = calculateMazePosition(config, modSurfaceInfo, {x = 0, y = 0})

    local mangroveRng = Cmwc.deriveNew(modSurfaceInfo.masterRng)
    modSurfaceInfo.terraformingMangroveRng = Cmwc.deriveNew(mangroveRng)
    -- this RNG is used for fish in the first row, too:
    modSurfaceInfo.firstMazeRowMangroveRng = {}
    for i = 1,chunks do
        table.insert(modSurfaceInfo.firstMazeRowMangroveRng, Cmwc.deriveNew(mangroveRng))
    end

    modSurfaceInfo.firstResource = {}

    local ensuredNames = {}
    for k, _ in pairs(config.ensureResources) do
        table.insert(ensuredNames, k)
    end
    table.sort(ensuredNames)
    for _, k in ipairs(ensuredNames) do
        local v = config.ensureResources[k]
        ensureResource(config, surface, modSurfaceInfo, chunks, v.maxY, v.fallbackY, k, v.minY, v.pathMaxY)
    end

    modSurfaceInfo.initComplete = true
end

local function generateFish(config, surface, chunkPosition, rng)
    if config.hasWaterFeatures and rng and config.fishList and #config.fishList > 0 then
        for i = 0, config.fishPerChunk do
            local fishName = config.fishList[Cmwc.randRange(rng, 1, #(config.fishList))]
            local tileX = chunkPosition.x + Cmwc.randRange(rng, 1, 31)
            local tileY = chunkPosition.y + Cmwc.randRange(rng, 1, 31)
            surface.create_entity{name=fishName, position={tileX,tileY}}
        end
    end
end

local MAX_RESOURCE_AMOUNT = 4000000000

local function isTileUnbuildable(tileName)
    local proto = prototypes.tile[tileName]
    if not proto then
        return true
    end
    local layers = proto.collision_mask and proto.collision_mask.layers
    return layers ~= nil and (layers["player"] == true or layers["water_tile"] == true)
end

local function scaleResourceAmount(proto, baseAmount, minimumAmount)
    local amount
    if proto and (proto.infinite_resource or proto.resource_category == "basic-fluid") then
        local normalAmount = proto.normal_resource_amount or minimumAmount
        amount = (normalAmount * 0.5) + baseAmount * (normalAmount / 1000)
        if amount < minimumAmount then
            amount = minimumAmount
        end
    else
        amount = baseAmount
        if amount < minimumAmount then
            amount = minimumAmount + amount
        end
    end
    return math.min(math.floor(amount), MAX_RESOURCE_AMOUNT)
end

local function ensureSolidPatch(config, surface, chunkPosition, margin)
    local updatedTiles = {}
    for tileX = chunkPosition.x + margin, chunkPosition.x + 31 - margin do
        for tileY = chunkPosition.y + margin, chunkPosition.y + 31 - margin do
            local tile = surface.get_tile(tileX, tileY)
            if isTileUnbuildable(tile.name) then
                table.insert(updatedTiles, {name = config.fallbackLandTile, position = {tileX, tileY}})
            end
        end
    end
    if #updatedTiles > 0 then
        surface.set_tiles(updatedTiles, true, true, true, false)
    end
end

local function generateGlebaGrove(surface, chunkPosition, rng, soilTile, wetlandTile, plantName)
    local updatedTiles = {}
    local hasWetland = wetlandTile and prototypes.tile[wetlandTile] ~= nil
    for tileX = chunkPosition.x + 3, chunkPosition.x + 28 do
        for tileY = chunkPosition.y + 3, chunkPosition.y + 28 do
            local inInner = tileX >= chunkPosition.x + 5 and tileX <= chunkPosition.x + 26 and
                    tileY >= chunkPosition.y + 5 and tileY <= chunkPosition.y + 26
            if inInner then
                table.insert(updatedTiles, {name = soilTile, position = {tileX, tileY}})
            elseif hasWetland then
                table.insert(updatedTiles, {name = wetlandTile, position = {tileX, tileY}})
            end
        end
    end
    if #updatedTiles > 0 then
        surface.set_tiles(updatedTiles, true, true, true, false)
    end

    local clearArea = {{chunkPosition.x + 4, chunkPosition.y + 4}, {chunkPosition.x + 27, chunkPosition.y + 27}}
    for _, entity in pairs(surface.find_entities_filtered{area = clearArea, type = {"tree", "plant", "cliff"}}) do
        if entity.valid then
            entity.destroy()
        end
    end

    for gx = chunkPosition.x + 7, chunkPosition.x + 24, 5 do
        for gy = chunkPosition.y + 7, chunkPosition.y + 24, 5 do
            local pos = {
                x = gx + Cmwc.randRange(rng, -1, 1),
                y = gy + Cmwc.randRange(rng, -1, 1),
            }
            if surface.can_place_entity{name = plantName, position = pos} then
                surface.create_entity{name = plantName, position = pos, force = "neutral"}
            end
        end
    end
end

local function generateGlebaStromatolites(config, surface, chunkPosition, rng)
    ensureSolidPatch(config, surface, chunkPosition, 4)

    local names = {"iron-stromatolite", "copper-stromatolite"}
    for i = 1, 12 do
        local entityName = names[((i - 1) % 2) + 1]
        local candidate = {
            x = chunkPosition.x + Cmwc.randRange(rng, 5, 26),
            y = chunkPosition.y + Cmwc.randRange(rng, 5, 26),
        }
        local pos = surface.find_non_colliding_position(entityName, candidate, 4, 0.5)
        if pos then
            surface.create_entity{name = entityName, position = pos, force = "neutral"}
        end
    end
end

function ribbonMazeGenerateResources(config, modSurfaceInfo, surface, chunkPosition, mazePosition)

    local resource = resourceAt(config, surface, modSurfaceInfo, mazePosition)

    if resource and resource.resourceName then

        local resourceName = resource.resourceName

        if resourceName == "gleba_yumako_" then
            generateGlebaGrove(surface, chunkPosition, resource.rng, "natural-yumako-soil", "wetland-yumako", "yumako-tree")
            return
        elseif resourceName == "gleba_jellynut_" then
            generateGlebaGrove(surface, chunkPosition, resource.rng, "natural-jellynut-soil", "wetland-jellynut", "jellystem")
            return
        elseif resourceName == "gleba_stromatolites_" then
            generateGlebaStromatolites(config, surface, chunkPosition, resource.rng)
            return
        end

        local chunkRandomAdjustment = Cmwc.randFractionRange(resource.rng, resource.minRand, 1.0)

        local mixedBag
        local patchworkSize

        local alignment
        local minimumAmount
        local resourcePrototype

        local infiniteReplacement
        local infiniteMinimumAmount
        local infiniteReplacementAreaMin
        local infiniteReplacementAreaMax

        if resourceName == "mixed_" then
            mixedBag = {table.unpack(config.forcedMixedResources) }
            if config.minMixedResourcesPatchworkSize ~= config.maxMixedResourcesPatchworkSize then

                local mixedResourcesPatchworkSizes = {}
                for p = config.minMixedResourcesPatchworkSize, config.maxMixedResourcesPatchworkSize do
                    if 30 % p == 0 then
                        table.insert(mixedResourcesPatchworkSizes, p)
                    end
                end

                local patchworkSizeIndex = Cmwc.randRange(resource.rng, 1, #mixedResourcesPatchworkSizes)
                patchworkSize = mixedResourcesPatchworkSizes[patchworkSizeIndex]
            else
                patchworkSize = config.minMixedResourcesPatchworkSize
            end
        elseif resourceName == "water_" then
            -- do nothing
        else
            resourcePrototype = prototypes.entity[resourceName]
            alignment = config.resourceAlignments[resourceName]
            minimumAmount = (resourcePrototype and resourcePrototype.minimum_resource_amount) or 100

            -- On ocean planets (Aquilo, Fulgora), give each resource dead end a solid buildable island
            if config.ensureSolidDeadEnd then
                ensureSolidPatch(config, surface, chunkPosition, 2)
            end

            if config.infiniteOres then
                infiniteReplacement = config.infiniteOres[resourceName]
                if infiniteReplacement then
                    infiniteMinimumAmount = prototypes.entity[infiniteReplacement].minimum_resource_amount or 100
                    local infiniteReplacementSize = math.floor(Maze.deadEnd(modSurfaceInfo.maze, mazePosition.x, mazePosition.y).yHighest / config.infiniteOreStretchFactor)
                    if infiniteReplacementSize < 1 then
                        infiniteReplacement = nil
                    elseif infiniteReplacementSize > 11 then
                        infiniteReplacementSize = 11
                    end
                    if infiniteReplacement then
                        infiniteReplacementSize = infiniteReplacementSize - 1
                        infiniteReplacementAreaMin = 14-infiniteReplacementSize
                        infiniteReplacementAreaMax = 15+infiniteReplacementSize
                    end
                end
            end
        end

        if resourceName == "water_" then
            local updatedTiles = {}

            for tileX = chunkPosition.x, chunkPosition.x+31 do
                for tileY = chunkPosition.y, chunkPosition.y+31 do
                    local replacement = config.waterTile
                    if replacement then
                        table.insert(updatedTiles, {name = replacement, position = {tileX, tileY}})
                    end
                end
            end

            surface.set_tiles(updatedTiles, true, true, true, false)

            if config.hasWaterFeatures then
                -- the mangroves
                for tileY = chunkPosition.y, chunkPosition.y+31 do
                    for tileX = chunkPosition.x, chunkPosition.x+31 do
                        local randMangrove = Cmwc.randFraction(resource.rng)
                        if randMangrove <= config.mangroveDensity then
                            if config.mangroveGreenRawRatio == 1 or randMangrove <= (config.mangroveDensity * config.mangroveGreenRawRatio) then
                                surface.create_entity{name="mangrove-avicennia", position={tileX,tileY}}
                            else
                                surface.create_entity{name="mangrove-bruguiera", position={tileX,tileY}}
                            end
                        end
                    end
                end

                -- and the fish
                generateFish(config, surface, chunkPosition, resource.rng)
            end
            return
        end

        for tileY = chunkPosition.y+1, chunkPosition.y+30 do

            for tileX = chunkPosition.x+1, chunkPosition.x+30 do

                local resourceName = resource.resourceName

                if resourceName == "mixed_" then

                    local moduloX = (tileX-(chunkPosition.x+1)) % patchworkSize
                    local moduloY = (tileY-(chunkPosition.y+1)) % patchworkSize
                    if (moduloX == 0 and moduloY == 0) then
                        local randomOre
                        if #mixedBag > 0 then
                            local randomOreIndex = Cmwc.randRange(resource.rng, 1, #mixedBag)
                            randomOre = mixedBag[randomOreIndex]
                            table.remove(mixedBag, randomOreIndex)
                        else
                            local randomOreIndex = Cmwc.randRange(resource.rng, 1, #config.mixedResources)
                            randomOre = config.mixedResources[randomOreIndex]
                        end

                        if randomOre then
                            local oreProto = prototypes.entity[randomOre]
                            local oreMin = (oreProto and oreProto.minimum_resource_amount) or 100
                            for randomOreX=tileX,tileX+patchworkSize-1 do
                                for randomOreY=tileY,tileY+patchworkSize-1 do

                                    local tileRandomAdjustment = Cmwc.randFractionRange(resource.rng, resource.minRand, 1.0)
                                    local baseAmount = chunkRandomAdjustment * tileRandomAdjustment * resource.resourceAmount * config.mixedResourcesMultiplier
                                    local amount = scaleResourceAmount(oreProto, baseAmount, oreMin)
                                    if amount >= 1 then
                                        surface.create_entity{
                                            name=randomOre,
                                            amount=amount,
                                            initial_amount=amount,
                                            position={randomOreX, randomOreY},
                                            enable_tree_removal=true,
                                            enable_cliff_removal=true}
                                    end
                                end
                            end
                        end
                    end
                else
                    local tileRandomAdjustment = Cmwc.randFractionRange(resource.rng, resource.minRand, 1.0)

                    local tileYOffset = tileY-(chunkPosition.y+1)
                    local tileXOffset = tileX-(chunkPosition.x+1)

                    local baseAmount = chunkRandomAdjustment * tileRandomAdjustment * resource.resourceAmount
                    local thisTileResource = resourceName
                    local amount

                    if infiniteReplacement and
                            tileYOffset >= infiniteReplacementAreaMin and
                            tileYOffset <= infiniteReplacementAreaMax and
                            tileXOffset >= infiniteReplacementAreaMin and
                            tileXOffset <= infiniteReplacementAreaMax then
                        thisTileResource = infiniteReplacement
                        amount = scaleResourceAmount(prototypes.entity[infiniteReplacement], baseAmount, infiniteMinimumAmount)
                    else
                        amount = scaleResourceAmount(resourcePrototype, baseAmount, minimumAmount)
                    end

                    if amount >= 1 and ((not alignment) or (alignment.xPositions[tileXOffset] and alignment.yPositions[tileYOffset])) then
                        surface.create_entity{
                            name=thisTileResource,
                            amount=amount,
                            initial_amount=amount,
                            position={tileX, tileY},
                            enable_tree_removal=true,
                            enable_cliff_removal=true}
                    end
                end
            end
        end
    end
end

function isOutOfMap(modSurfaceInfo, mazePosition)
    return mazePosition.y < 0 or mazePosition.x < 0 or mazePosition.x > modSurfaceInfo.maze.numColumns+1
end

function generateMangroves(modSurfaceInfo, surface, chunkTilePosition, rng, config)
    if modSurfaceInfo.mazeInfo.swapXY then
        for tileY = chunkTilePosition.y+1, chunkTilePosition.y+30 do
            for tileX = chunkTilePosition.x+32, chunkTilePosition.x+33 do
                local randMangrove = Cmwc.randFraction(rng)
                if randMangrove > 0.4 then
                    surface.create_entity{name="mangrove-rhizophora", position={tileX,tileY}}
                end
            end
        end

        for tileY = chunkTilePosition.y+1, chunkTilePosition.y+30 do
            for tileX = chunkTilePosition.x+30, chunkTilePosition.x+31 do
                local randMangrove = Cmwc.randFraction(rng)
                if randMangrove <= config.mangroveDensity then
                    if config.mangroveGreenRawRatio == 1 or randMangrove <= (config.mangroveDensity * config.mangroveGreenRawRatio) then
                        surface.create_entity{name="mangrove-avicennia", position={tileX,tileY}}
                    else
                        surface.create_entity{name="mangrove-bruguiera", position={tileX,tileY}}
                    end
                end
            end
        end
    else
        for tileX = chunkTilePosition.x+1, chunkTilePosition.x+30 do
            for tileY = chunkTilePosition.y-1, chunkTilePosition.y do
                local randMangrove = Cmwc.randFraction(rng)
                if randMangrove > 0.4 then
                    surface.create_entity{name="mangrove-rhizophora", position={tileX,tileY}}
                end
            end
        end

        for tileX = chunkTilePosition.x+1, chunkTilePosition.x+30 do
            for tileY = chunkTilePosition.y+1, chunkTilePosition.y+2 do
                local randMangrove = Cmwc.randFraction(rng)
                if randMangrove <= config.mangroveDensity then
                    if config.mangroveGreenRawRatio == 1 or randMangrove <= (config.mangroveDensity * config.mangroveGreenRawRatio) then
                        surface.create_entity{name="mangrove-avicennia", position={tileX,tileY}}
                    else
                        surface.create_entity{name="mangrove-bruguiera", position={tileX,tileY}}
                    end
                end
            end
        end
    end
end

local function ensureTerraformingForces(config)
    if not config.terraformingPrototypesEnabled then
        return
    end

    if not game.forces["maze-terraforming-targets"] then
        game.create_force("maze-terraforming-targets")
    end
    if not game.forces["maze-terraforming-artillery"] then
        game.create_force("maze-terraforming-artillery")
    end

    game.forces["player"].set_friend("maze-terraforming-targets", true)
    game.forces["maze-terraforming-targets"].set_friend("player", true)

    game.forces["player"].set_friend("maze-terraforming-artillery", true)
    game.forces["maze-terraforming-artillery"].set_friend("player", true)

    game.forces["maze-terraforming-targets"].set_cease_fire("enemy", true)
    game.forces["enemy"].set_cease_fire("maze-terraforming-targets", true)

    game.forces["maze-terraforming-artillery"].set_cease_fire("maze-terraforming-targets", false)
end

local function ensureSurfaceInitialized(surface)
    if not isRibbonMazeSurface(surface) then
        return nil, nil
    end

    local config = ribbonMazeSurfaceConfig(surface)
    ensureTerraformingForces(config)

    storage.modSurfaceInfo = storage.modSurfaceInfo or {}
    local modSurfaceInfo = storage.modSurfaceInfo[surface.name]
    if not modSurfaceInfo then
        modSurfaceInfo = {}
        storage.modSurfaceInfo[surface.name] = modSurfaceInfo
    end

    initModSurfaceInfo(config, surface, modSurfaceInfo)
    return modSurfaceInfo, config
end

function ribbonMazeChunkGeneratedEventHandler(event)

    local surface = event.surface
    local modSurfaceInfo, config = ensureSurfaceInitialized(surface)
    -- if modSurfaceInfo is absent, this isn't a planet surface we are managing (e.g. space platform)
    if not modSurfaceInfo then
        return
    end

    local chunkArea = event.area
    local chunkTilePosition = chunkArea.left_top

    -- remove default generated resources controlled by Ribbon Maze on this planet
    local resourcesToRemove = surface.find_entities_filtered{type="resource", area=chunkArea}
    for _, v in pairs(resourcesToRemove) do
        if config.resources[v.name] then
            v.destroy()
        end
    end

    -- decide what we want this chunk to have; we use the same data for all tiles in the chunk
    local mazePosition = calculateMazePosition(config, modSurfaceInfo, chunkTilePosition)

    local x = mazePosition.x
    local y = mazePosition.y

    if isOutOfMap(modSurfaceInfo, mazePosition) then
        local updatedTiles = {}
        for tileX = chunkTilePosition.x, chunkTilePosition.x+31 do
            for tileY = chunkTilePosition.y, chunkTilePosition.y+31 do
                table.insert(updatedTiles, {name = "out-of-map", position = {tileX, tileY}})
            end
        end
        surface.set_tiles(updatedTiles, true, true, true, false)
        return
    end

    local inClearMazeArea = isInClearMazeArea(config, modSurfaceInfo, x, y)
    local isWaterRow = y < 1

    if isWaterRow and config.hasWaterFeatures then
        -- generate fish in the first row
        generateFish(config, surface, chunkTilePosition, modSurfaceInfo.firstMazeRowMangroveRng[x])
    end

    if (isWaterRow or not inClearMazeArea) and Maze.wallTileAt(modSurfaceInfo.maze, x, y) then
        local updatedTiles = {}
        local tileName
        if isWaterRow and (inClearMazeArea or not Maze.wallTileAt(modSurfaceInfo.maze, x, y+1)) then
            tileName = config.waterTile
        else
            tileName = config.mazeWallTile
        end

        for tileX = chunkTilePosition.x, chunkTilePosition.x+31 do
            for tileY = chunkTilePosition.y, chunkTilePosition.y+31 do
                table.insert(updatedTiles, {name = tileName, position = {tileX, tileY}})
            end
        end
        surface.set_tiles(updatedTiles, true, true, true, false)

        if tileName == config.waterTile and
                config.hasWaterFeatures and
                isFirstMazeWaterRowEdge(config, modSurfaceInfo, chunkTilePosition) and
                config.terraformingPrototypesEnabled and
                modSurfaceInfo.firstMazeRowMangroveRng[x] then
            generateMangroves(modSurfaceInfo, surface, chunkTilePosition, modSurfaceInfo.firstMazeRowMangroveRng[x], config)
        elseif tileName == config.mazeWallTile then
            for tileX = chunkTilePosition.x+1, chunkTilePosition.x+29,4 do
                for tileY = chunkTilePosition.y+1, chunkTilePosition.y+29,4 do
                    surface.create_entity{name="maze-terraforming-target", position={tileX,tileY}, force="maze-terraforming-targets"}
                end
            end
        end

        return
    end

    local updatedTiles = {}
    local minX = chunkTilePosition.x
    local maxX = chunkTilePosition.x + 31
    local minY = chunkTilePosition.y
    local maxY = chunkTilePosition.y + 31
    local landingRadius = 8
    local landingRadiusSq = landingRadius * landingRadius
    local overlapsLandingZone = maxX >= -landingRadius and minX <= landingRadius and maxY >= -landingRadius and minY <= landingRadius
    local firstScrap = modSurfaceInfo.firstResource and modSurfaceInfo.firstResource["scrap"]
    local shallowEarlyFulgoraOil = (surface.name == "fulgora") and (y <= (((firstScrap and firstScrap.y) or 5) + 2))

    for tileX = minX, maxX do
        for tileY = minY, maxY do
            local tile = surface.get_tile(tileX, tileY)
            local replacement = config.waterTileReplacement[tile.name]
            if not replacement and shallowEarlyFulgoraOil and (tile.name == "oil-ocean-deep" or tile.name == "oil-ocean-deep-2") then
                replacement = config.waterTile
            end
            local inLandingZone = overlapsLandingZone and (tileX * tileX + tileY * tileY) <= landingRadiusSq
            local effectiveTile = replacement or tile.name
            if effectiveTile == 'out-of-map' or (inLandingZone and isTileUnbuildable(effectiveTile)) then
                -- Guarantee a compact buildable landing pad around {0, 0} without inflating natural starting islands
                table.insert(updatedTiles, {name = config.fallbackLandTile, position = {tileX, tileY}})
            elseif replacement then
                table.insert(updatedTiles, {name = replacement, position = {tileX, tileY}})
            end
        end
    end

    if #updatedTiles > 0 then
        surface.set_tiles(updatedTiles, true, true, true, false)
    end

    if config.clearCorridorCliffs then
        for _, cliff in pairs(surface.find_entities_filtered{type = "cliff", area = chunkArea}) do
            if cliff.valid then
                cliff.destroy()
            end
        end
    elseif overlapsLandingZone then
        for _, cliff in pairs(surface.find_entities_filtered{type = "cliff", area = {{-landingRadius, -landingRadius}, {landingRadius, landingRadius}}}) do
            if cliff.valid then
                cliff.destroy()
            end
        end
    end

    -- Guarantee a starter lightning attractor near {0, 0} on Fulgora so players aren't killed immediately on landing
    if surface.name == "fulgora" and minX <= 0 and maxX >= 0 and minY <= 0 and maxY >= 0 and
            prototypes.entity["fulgoran-ruin-attractor"] then
        if surface.count_entities_filtered{name = "fulgoran-ruin-attractor", position = {0, 0}, radius = 24} == 0 then
            local pos = surface.find_non_colliding_position("fulgoran-ruin-attractor", {6, 0}, 12, 1)
            if pos then
                surface.create_entity{name = "fulgoran-ruin-attractor", position = pos, force = "neutral"}
            end
        end
    end

    if inClearMazeArea then
        return
    end

    ribbonMazeGenerateResources(config, modSurfaceInfo, surface, chunkTilePosition, mazePosition)
end

function ribbonMazePlayerCreatedEventHander(event)

    local player = game.players[event.player_index]
    local surface = player.surface
    local modSurfaceInfo, config = ensureSurfaceInitialized(surface)
    -- if modSurfaceInfo is absent, this isn't a planet surface we are managing
    if not modSurfaceInfo then
        return
    end

    if config.clearMazeStartChunks <= 0 then

        local teleportPosition = surface.find_non_colliding_position("character", {x = 16, y = 16}, 16, 1)
        if teleportPosition then
            player.teleport(teleportPosition, surface)
        else
            player.teleport({x = 16, y = 16}, surface)
        end
    end

    for k,v in pairs(config.ensureResources) do
        if v.reveal and modSurfaceInfo.firstResource[k] then
            local firstResourcePos = calculateChunkPositionFromMazeCoordinates(config, modSurfaceInfo, modSurfaceInfo.firstResource[k])
            local firstResourceX = firstResourcePos.x
            local firstResourceY = firstResourcePos.y
            player.force.chart(surface, {{firstResourceX, firstResourceY}, {firstResourceX+config.mazeBlockSize-1, firstResourceY+config.mazeBlockSize-1}})
        end
    end
end

local function resourceScanning(research, resourceName)
    local force = research.force
    for surfaceName, modSurfaceInfo in pairs(storage.modSurfaceInfo or {}) do
        local surface = game.surfaces[surfaceName]
        if surface and surface.valid and modSurfaceInfo.initComplete then
            local config = ribbonMazeSurfaceConfig(surface)
            if config.resources[resourceName] then
                local maxY = (config.ensureResources[resourceName] and config.ensureResources[resourceName].maxY) or 32
                for findY = 1, maxY, 2 do
                    for findX = 1, modSurfaceInfo.maze.numColumns, 2 do
                        local coordinates = {x=findX, y=findY}
                        local resource = resourceAt(config, surface, modSurfaceInfo, coordinates)
                        if resource and resource.resourceName == resourceName then
                            local resourcePos = calculateChunkPositionFromMazeCoordinates(config, modSurfaceInfo, coordinates)
                            local resourceX = resourcePos.x
                            local resourceY = resourcePos.y
                            force.chart(surface, {{resourceX, resourceY}, {resourceX+config.mazeBlockSize-1, resourceY+config.mazeBlockSize-1}})
                        end
                    end
                end
            end
        end
    end
end

function ribbonMazeResourceFinishedEventHandler(event)
    local research = event.research
    if research and research.name == "oil-scanning" then
        resourceScanning(research, "crude-oil")
    elseif research and research.name == "uranium-scanning" then
        resourceScanning(research, "uranium-ore")
    end
end

local function findPlayerForces()
    local playerForces = {}
    for _, player in pairs(game.players) do
        table.insert(playerForces, player.force.name)
    end
    return playerForces
end

local function chartedChunk(surface, chunk, playerForces)

    for _, force in pairs(playerForces) do
        if game.forces[force].is_chunk_charted(surface, chunk) then
            return true
        end
    end

    return false
end

function regenerateMaze(commandInfo)
    local playerForces = findPlayerForces()
    for surfaceName, modSurfaceInfo in pairs(storage.modSurfaceInfo or {}) do
        local surface = game.surfaces[surfaceName]
        if surface and surface.valid and modSurfaceInfo.initComplete then
            local config = ribbonMazeSurfaceConfig(surface)
            modSurfaceInfo.masterRng = Cmwc.withSeed(Cmwc.randUint32(modSurfaceInfo.masterRng) + surface.map_gen_settings.seed)
            modSurfaceInfo.terraformingMangroveRng = Cmwc.deriveNew(modSurfaceInfo.masterRng)
            modSurfaceInfo.resourceGridRng = Cmwc.deriveNew(modSurfaceInfo.masterRng)
            modSurfaceInfo.maze.rng = Cmwc.deriveNew(modSurfaceInfo.masterRng)

            local oldHeight = modSurfaceInfo.maze.heightSoFar
            local newHeight = oldHeight
            for row = oldHeight,1,-1 do

                local unchartedRow = true
                for column = 1, (modSurfaceInfo.maze.numColumns) do
                    local chunkXY = calculateChunkPositionFromMazeCoordinates(config, modSurfaceInfo, {x=column, y=row})
                    local chunkPos = {x = math.floor(chunkXY.x / 32), y = math.floor(chunkXY.y / 32)}

                    if chartedChunk(surface, chunkPos, playerForces) then
                        unchartedRow = false
                        break
                    end
                end

                if unchartedRow then
                    newHeight = row - 1
                end
            end
            newHeight = math.floor(newHeight / 2) * 2

            if newHeight < oldHeight then
                game.print("regenerating rows from " .. newHeight .. " to " .. oldHeight)

                Maze.shrink(modSurfaceInfo.maze, newHeight)

                for row = newHeight,oldHeight do
                    for column = 0, (modSurfaceInfo.maze.numColumns + 1) do
                        local chunkXY = calculateChunkPositionFromMazeCoordinates(config, modSurfaceInfo, {x=column, y=row})
                        local chunkPos = {x = math.floor(chunkXY.x / 32), y = math.floor(chunkXY.y / 32)}
                        surface.delete_chunk(chunkPos)
                    end
                end
            end
        end
    end
end

function unchart(commandInfo)
    local surface = game.player.surface;
    game.player.force.cancel_charting(surface);
    local chunk_radius = 3;
    for chunk in surface.get_chunks() do
        if (chunk.x < -chunk_radius or chunk.x > chunk_radius or chunk.y < -chunk_radius or chunk.y > chunk_radius) then
            game.player.force.unchart_chunk(chunk, surface)
        end
    end
end

function ribbonMazeInitHandler(event)
    local baseConfig = ribbonMazeConfig()
    ensureTerraformingForces(baseConfig)

    if event and event.surface_index then
        local surface = game.surfaces[event.surface_index]
        if surface then
            ensureSurfaceInitialized(surface)
        end
        return
    end

    for _, surface in pairs(game.surfaces) do
        ensureSurfaceInitialized(surface)
    end
end