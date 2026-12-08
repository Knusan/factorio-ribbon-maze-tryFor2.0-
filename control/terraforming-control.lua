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

-- 001100
-- 011110
-- 111111
-- 111111
-- 011110
-- 001100
storage = storage

local circleTemplate = {{0, -2}, {0, 3}, {1, -2}, {1, 3}, {-2, 0}, {3, 0}, {-2, 1}, {3, 1}}
for tileX = -1,2 do
    for tileY = -1,2 do
        table.insert(circleTemplate, {tileX, tileY})
    end
end

local function terraformingEdge_(config, surface, tileX, tileY, resultTile)
    local tileName = surface.get_tile(tileX, tileY).name
    return tileName ~= resultTile and tileName ~= config.mazeWallTile
end

local function terraformingEdge(config, surface, tileX, tileY, resultTile)

    if not (surface.get_tile(tileX, tileY).name == resultTile and
            surface.get_tile(tileX+1, tileY).name == resultTile and
            surface.get_tile(tileX-1, tileY).name == resultTile and
            surface.get_tile(tileX, tileY+1).name == resultTile and
            surface.get_tile(tileX, tileY-1).name == resultTile) then
        return false
    end

    return  terraformingEdge_(config, surface, tileX-2, tileY, resultTile) or
            terraformingEdge_(config, surface, tileX+2, tileY, resultTile) or
            terraformingEdge_(config, surface, tileX, tileY-2, resultTile) or
            terraformingEdge_(config, surface, tileX, tileY+2, resultTile) or
            terraformingEdge_(config, surface, tileX-3, tileY, resultTile) or
            terraformingEdge_(config, surface, tileX+3, tileY, resultTile) or
            terraformingEdge_(config, surface, tileX, tileY-3, resultTile) or
            terraformingEdge_(config, surface, tileX, tileY+3, resultTile)
end

function mazeTerraformingResultHandler(event)
    if not (event.entity and event.entity.valid and event.entity.name == "maze-terraforming-result") then
        return
    end

    local surface = event.entity.surface
    local config = ribbonMazeSurfaceConfig(surface)
    local resultTile = config.terraformingTile or config.waterTile

    local target = surface.find_entity("maze-terraforming-target", event.entity.position)

    if target and target.valid then
        local position = target.position
        local updatedTiles = {}

        for _, templatePos in pairs(circleTemplate) do
            local tileX = position.x + templatePos[1]
            local tileY = position.y + templatePos[2]

            if surface.get_tile(tileX, tileY).name == config.mazeWallTile then
                table.insert(updatedTiles, {name = resultTile, position = {tileX, tileY}})
            end
        end

        if #updatedTiles > 0 then
            surface.set_tiles(updatedTiles, true, true, true, true)
        end

        if config.hasWaterFeatures and storage.modSurfaceInfo and storage.modSurfaceInfo[surface.name] then
            local modSurfaceInfo = storage.modSurfaceInfo[surface.name]

            for _, templatePos in pairs(circleTemplate) do
                local tileX = position.x + templatePos[1]
                local tileY = position.y + templatePos[2]

                if terraformingEdge(config, surface, tileX, tileY, resultTile) then
                    local randMangrove = Cmwc.randFraction(modSurfaceInfo.terraformingMangroveRng)

                    if randMangrove <= config.mangroveDensity then
                        if surface.can_place_entity{name = "mangrove-avicennia", position = {tileX, tileY}} then
                            if config.mangroveGreenRawRatio == 1 or randMangrove <= (config.mangroveDensity * config.mangroveGreenRawRatio) then
                                surface.create_entity{name = "mangrove-avicennia", position = {tileX, tileY}}
                            else
                                surface.create_entity{name = "mangrove-bruguiera", position = {tileX, tileY}}
                            end
                        end
                    end
                end
            end
        end

        if event.entity.valid then
            event.entity.destroy()
        end

        if target.valid then
            target.destroy()
        end
    end
end

function mazeTerraformingArtillerybuiltHandler(event)
    local entity = event.entity

    if entity.name == "maze-terraforming-artillery-turret" or entity.name == "maze-terraforming-artillery-wagon" then
        entity.force = "maze-terraforming-artillery"
    end
end

