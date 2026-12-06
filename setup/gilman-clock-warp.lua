local M = {}
local glyphs

local function load_glyphs()
  local formats = {tfm = "tfm", map = "map", enc = "enc files",
                   pfb = "type1 fonts"}
  local mp = mplib.new {
    ini_version = true,
    find_file = function(name, mode, kind)
      if mode == "w" then return name end
      if name == "mpost.map" or name == "psfonts.map" then
        return kpse.find_file("ps2pk35.map", "map")
      end
      return kpse.find_file(name, formats[kind] or "tex")
    end
  }
  local result = {}
  for char in ("IVX"):gmatch(".") do
    local run = mp:execute('shipout glyph "' .. char .. '" of "ptmb8r";')
    assert(run.status == 0 and run.fig and run.fig[1],
           "Gilman lettering: check the TeX Live URW/PSNFSS fonts. " ..
           (run.term or ""))
    local contours = run.fig[1]:objects()
    assert(#contours == 1 and contours[1].type == "fill",
           "Gilman lettering needs one closed contour for " .. char)
    local knots, points = contours[1].path, {}
    for i, a in ipairs(knots) do
      local b = knots[i % #knots + 1]
      local function length(x, y) return math.sqrt(x*x + y*y) end
      local bound = length(a.right_x - a.x_coord, a.right_y - a.y_coord)
                  + length(b.left_x - a.right_x, b.left_y - a.right_y)
                  + length(b.x_coord - b.left_x, b.y_coord - b.left_y)
      local steps = math.max(1, math.ceil(bound / 22))
      for k = 0, steps - 1 do
        local t = k / steps
        local s = 1 - t
        local function cubic(p, q, r, z)
          return s^3*p + 3*s*s*t*q + 3*s*t*t*r + t^3*z
        end
        points[#points + 1] = {
          cubic(a.x_coord, a.right_x, b.left_x, b.x_coord),
          cubic(a.y_coord, a.right_y, b.left_y, b.y_coord)}
      end
    end
    local xmin, xmax, ymin, ymax = math.huge, -math.huge, math.huge, -math.huge
    local area = 0
    for i, p in ipairs(points) do
      local q = points[i % #points + 1]
      xmin, xmax = math.min(xmin,p[1]), math.max(xmax,p[1])
      ymin, ymax = math.min(ymin,p[2]), math.max(ymax,p[2])
      area = area + p[1]*q[2] - p[2]*q[1]
    end
    result[char] = {points = points, center = (xmin+xmax)/2, foot = ymin,
                    width = xmax-xmin, height = ymax-ymin, orientation = area > 0 and 1 or -1}
  end
  mp:finish()
  return result
end

function M.draw(text, centers, baseline, cap, compression, weight, gap, warp)
  glyphs = glyphs or load_glyphs()
  local positions = {}
  for s in centers:gmatch("[^,]+") do
    positions[#positions + 1] = assert(tonumber(s))
  end
  assert(#positions == #text, "Gilman lettering: each letter needs a center")
  local function halfwidth(i)
    local g = assert(glyphs[text:sub(i, i)])
    return .5 * g.width / g.height * (cap - baseline) * compression + weight
  end
  local dividers = {}
  for i = 1, #text - 1 do
    local a, b = halfwidth(i), halfwidth(i + 1)
    dividers[i] = positions[i] + (positions[i + 1] - positions[i])*a/(a + b)
  end
  for i = 1, #text do
    local g = assert(glyphs[text:sub(i, i)])
    local left = dividers[i - 1] and dividers[i - 1] + gap/2 or -math.huge
    local right = dividers[i] and dividers[i] - gap/2 or math.huge
    local scale = (cap - baseline) / g.height
    local path = {}
    local function add(p, shift)
      local x = positions[i] + compression * scale * (p[1] - g.center) + shift
      x = math.max(left, math.min(x, right))
      local r = baseline + scale * (p[2] - g.foot)
      local y
      if warp == "bernoulli" then
        local angle = x / baseline
        x, y = r * math.sin(angle), r * math.cos(angle)
      else
        y = math.sqrt(r*r - x*x)
      end
      local pt = string.format("(%.6f,%.6f)", x, y)
      if pt ~= path[#path] then path[#path + 1] = pt end
    end
    for j, p in ipairs(g.points) do
      local q = g.points[j % #g.points + 1]
      local dy = (q[2] - p[2]) * g.orientation
      local shift = (dy > 0 and weight) or (dy < 0 and -weight) or 0
      add(p, shift)
      add(q, shift)
    end
    tex.sprint("\\fill[GilmanInk,nonzero rule] " ..
               table.concat(path, " -- ") .. " -- cycle;")
  end
end

return M
