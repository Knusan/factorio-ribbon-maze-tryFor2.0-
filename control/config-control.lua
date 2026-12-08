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

----------------------------------------
-- Settings and configuration caching --
----------------------------------------

storage=storage

function updateRibbonMazeConfig()
    local config = createRibbonMazeConfig()
    if not config then
        error('createRibbonMazeConfig() returned nil')
    end

    storage["ribbonMazeConfig"] = config
    storage["ribbonMazeSurfaceConfigs"] = {}
    return config
end

-- Accessor for shared global configuration:
function ribbonMazeConfig()
    return storage["ribbonMazeConfig"] or updateRibbonMazeConfig()
end

-- Accessor for per-planet configuration (cached per surface):
function ribbonMazeSurfaceConfig(surface)
    local baseConfig = ribbonMazeConfig()
    storage["ribbonMazeSurfaceConfigs"] = storage["ribbonMazeSurfaceConfigs"] or {}

    local surfaceName = surface.name
    local surfaceConfig = storage["ribbonMazeSurfaceConfigs"][surfaceName]
    if not surfaceConfig then
        surfaceConfig = createSurfaceMazeConfig(baseConfig, surface)
        storage["ribbonMazeSurfaceConfigs"][surfaceName] = surfaceConfig
    end
    return surfaceConfig
end