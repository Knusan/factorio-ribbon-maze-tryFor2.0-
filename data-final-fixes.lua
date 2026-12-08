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

local mazeTerraformingTarget = data.raw["simple-entity-with-force"]["maze-terraforming-target"]

log("adding damage type resistances to maze-terraforming-target")

for _,damageType in pairs(data.raw["damage-type"]) do
    table.insert(mazeTerraformingTarget.resistances, {
        type = damageType.name,
        percent = 100
    })
end

-- Prevent Foundation (and any similar cover tile) from overwriting maze chasm walls without terraforming artillery
for _, item in pairs(data.raw.item) do
    local placeAsTile = item.place_as_tile
    if placeAsTile and placeAsTile.tile_condition then
        for i = #placeAsTile.tile_condition, 1, -1 do
            if placeAsTile.tile_condition[i] == "water-green" then
                table.remove(placeAsTile.tile_condition, i)
            end
        end
    end
end
