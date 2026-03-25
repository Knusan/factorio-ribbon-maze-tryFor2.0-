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

storage = storage

local function buildCircleTemplate(radius)
    local template = {}
    for dx = -radius, radius do
        for dy = -radius, radius do
            if math.abs(dx) + math.abs(dy) <= radius then
                table.insert(template, {dx, dy})
            end
        end
    end
    return template
end

local function terraformingEdge_(config, surface, tileX, tileY)
    local tileName = surface.get_tile(tileX, tileY).name
    return tileName ~= config.waterTile and tileName ~= config.mazeWallTile
end

local function terraformingEdge(config, surface, tileX, tileY)

    if not (surface.get_tile(tileX, tileY).name == config.waterTile and
            surface.get_tile(tileX+1, tileY).name == config.waterTile and
            surface.get_tile(tileX-1, tileY).name == config.waterTile and
            surface.get_tile(tileX, tileY+1).name == config.waterTile and
            surface.get_tile(tileX, tileY-1).name == config.waterTile) then
        return false
    end

    return  terraformingEdge_(config, surface, tileX-2, tileY) or
            terraformingEdge_(config, surface, tileX+2, tileY) or
            terraformingEdge_(config, surface, tileX, tileY-2) or
            terraformingEdge_(config, surface, tileX, tileY+2) or
            terraformingEdge_(config, surface, tileX-3, tileY) or
            terraformingEdge_(config, surface, tileX+3, tileY) or
            terraformingEdge_(config, surface, tileX, tileY-3) or
            terraformingEdge_(config, surface, tileX, tileY+3)
end

function mazeTerraformingResultHandler(event)

    local config = ribbonMazeConfig()

    if event.entity.name == "maze-terraforming-result" then
        local surface = event.entity.surface
        local target = surface.find_entity("maze-terraforming-target", event.entity.position)
        if target then
            local position = target.position
            local circleTemplate = buildCircleTemplate(config.terraformingRadius or 3)
            local updatedTiles = {}
            for _, templatePos in pairs(circleTemplate) do
                local tileX = position.x+templatePos[1]
                local tileY = position.y+templatePos[2]
                if surface.get_tile(tileX, tileY).name == config.mazeWallTile then
                    table.insert(updatedTiles, {name = config.waterTile, position = {tileX, tileY}})
                end
            end

            surface.set_tiles(updatedTiles)

            local modSurfaceInfo = storage.modSurfaceInfo[surface.name]
            for _, templatePos in pairs(circleTemplate) do
                local tileX = position.x+templatePos[1]
                local tileY = position.y+templatePos[2]
                if terraformingEdge(config, surface, tileX, tileY) then
                    local randMangrove = Cmwc.randFraction(modSurfaceInfo.terraformingMangroveRng)
                    if randMangrove <= config.mangroveDensity then
                        if config.mangroveGreenRawRatio == 1 or randMangrove <= (config.mangroveDensity * config.mangroveGreenRawRatio) then
                            surface.create_entity{name="mangrove-avicennia", position={tileX,tileY}}
                        else
                            surface.create_entity{name="mangrove-bruguiera", position={tileX,tileY}}
                        end
                    end
                end
            end

            -- the event entity should be destroyed while setting the tiles due to collisions, but ensure their removal:
            if event.entity.valid then
                event.entity.destroy()
            end

            -- destroy all targets in the cleared area so artillery won't aim at already-terraformed tiles:
            local radius = config.terraformingRadius or 3
            local clearArea = {{position.x - radius, position.y - radius}, {position.x + radius + 1, position.y + radius + 1}}
            local targets = surface.find_entities_filtered{name = "maze-terraforming-target", area = clearArea}
            for _, t in pairs(targets) do
                if t.valid then
                    local tile = surface.get_tile(t.position.x, t.position.y)
                    if tile.name ~= config.mazeWallTile then
                        t.destroy()
                    end
                end
            end
        end
    end
end

function mazeTerraformingArtillerybuiltHandler(event)
    local entity = event.entity

    if entity.name == "maze-terraforming-artillery-turret" or entity.name == "maze-terraforming-artillery-wagon" then
        entity.force = "maze-terraforming-artillery"
    end
end

local mangroveNames = {["mangrove-avicennia"] = true, ["mangrove-bruguiera"] = true}

function mazeLandfillHandler(event)
    local surface = game.surfaces[event.surface_index]
    if not surface then return end

    for _, oldTileAndPosition in pairs(event.tiles) do
        local pos = oldTileAndPosition.position
        local area = {{pos.x, pos.y}, {pos.x + 1, pos.y + 1}}
        local entities = surface.find_entities_filtered{area = area, type = "resource"}
        for _, entity in pairs(entities) do
            if entity.valid and mangroveNames[entity.name] then
                entity.destroy()
            end
        end
    end
end

