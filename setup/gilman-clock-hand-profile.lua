local M = {}

function M.draw(spec)
  local stations = {}
  for distance, width in spec:gmatch("([%d.]+)%s*/%s*([%d.]+)") do
    local last = stations[#stations]
    distance, width = tonumber(distance), tonumber(width)
    assert(not last or distance > last.s, "Hand stations must increase")
    stations[#stations + 1] = {s = distance, w = width / 2}
  end
  local n = #stations
  assert(n >= 2 and stations[n].w == 0, "A hand must end in a zero-width tip")

  local delta, slope = {}, {}
  for i = 1, n - 1 do
    local a, b = stations[i], stations[i + 1]
    delta[i] = (b.w - a.w) / (b.s - a.s)
  end
  slope[1], slope[n] = delta[1], delta[n - 1]
  for i = 2, n - 1 do
    local l, r = delta[i - 1], delta[i]
    slope[i] = 0
    if l * r > 0 then
      local h = stations[i].s - stations[i - 1].s
      local k = stations[i + 1].s - stations[i].s
      slope[i] = 3 * (h + k) / ((2*k + h)/l + (k + 2*h)/r)
    end
  end

  local function point(x, y)
    return string.format("(%.6f,%.6f)", x, y)
  end
  local path = {point(stations[1].w, stations[1].s)}
  local function flank(i, j, sign)
    local a, b = stations[i], stations[j]
    local third = (b.s - a.s) / 3
    path[#path + 1] = ".. controls " ..
      point(sign * (a.w + slope[i]*third), a.s + third) .. " and " ..
      point(sign * (b.w - slope[j]*third), b.s - third) .. " .. " ..
      point(sign * b.w, b.s)
  end
  for i = 1, n - 1 do flank(i, i + 1, 1) end
  for i = n, 2, -1 do flank(i, i - 1, -1) end
  tex.sprint("\\path[gilman hand] " .. table.concat(path, " ") .. " -- cycle;")
end

return M
