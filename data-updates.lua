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

require('prototypes.tile.update-water-green')
require('prototypes.recipe.update-landfill')
require('prototypes.technology.update-landfill')

-- Allow players to hand-mine mangrove trees
table.insert(data.raw.character["character"].mining_categories, "mangrove")

-- Vulcanus ribbon-maze territory bands:
--   y >= -352 (maze rows 1..12 at default block size 32): safe zone, no demolishers
--   -672 <= y < -352 (maze rows 13..22): single small-demolisher territory holding first tungsten
--   y < -672 (maze rows 23+): normal Voronoi territories
local demolisherStartingArea = data.raw["noise-expression"] and data.raw["noise-expression"]["demolisher_starting_area"]
local demolisherTerritory = data.raw["noise-expression"] and data.raw["noise-expression"]["demolisher_territory_expression"]
local demolisherVariation = data.raw["noise-expression"] and data.raw["noise-expression"]["demolisher_variation_expression"]

if demolisherStartingArea and demolisherTerritory then
    demolisherStartingArea.expression = "y >= -352"
    demolisherTerritory.expression =
        "lerp(lerp(0.5 + 0.5 * voronoi_cell_id{x = x + 1000 * demolisher_territory_radius,\z
                                               y = y + 1000 * demolisher_territory_radius,\z
                                               seed0 = map_seed,\z
                                               seed1 = 0,\z
                                               grid_size = demolisher_territory_radius,\z
                                               distance_type = 'manhattan',\z
                                               jitter = 1},\z
                   0.25,\z
                   y >= -672),\z
              -1,\z
              demolisher_starting_area)"
    if demolisherVariation then
        demolisherVariation.expression =
            "lerp(floor(clamp(max(0, distance - 352) / (18 * 32), 0, 4)), 0, y >= -672) + (-99 * no_enemies_mode)"
    end
end