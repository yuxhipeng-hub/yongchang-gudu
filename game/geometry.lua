local G = {}

function G.project(x, y, z)
  return x, .81*y + (z or 0)
end

-- Bounds are in projected units. Keep the frame inside the painted scenery.
function G.follow(cx, cy, x, y, dt, zoom, bounds, width, height)
  local halfWidth, halfHeight = width/(2*zoom), height/(2*zoom)
  local function clamp(value, minimum, maximum, half)
    if maximum-minimum < half*2 then return (minimum+maximum)*.5 end
    return math.max(minimum+half, math.min(maximum-half,value))
  end
  local ease = 1-math.exp(-dt*8.5)
  x = clamp(x,bounds[1],bounds[3],halfWidth)
  y = clamp(y,bounds[2],bounds[4],halfHeight)
  return cx+(x-cx)*ease,cy+(y-cy)*ease
end

function G.contains(points, x, y)
  local inside = false
  local last = points[#points]
  for _, current in ipairs(points) do
    if (current[2] > y) ~= (last[2] > y)
       and x < (last[1]-current[1])*(y-current[2])/(last[2]-current[2])+current[1] then
      inside = not inside
    end
    last = current
  end
  return inside
end

function G.inRect(b, x, y, pad)
  pad = pad or 0
  return x >= b[1]-pad and x <= b[1]+b[3]+pad and y >= b[2]-pad and y <= b[2]+b[4]+pad
end

local function cross(a, b, c)
  return (b[1]-a[1])*(c[2]-a[2]) - (b[2]-a[2])*(c[1]-a[1])
end

function G.triangles(points)
  local others = {}
  local signedArea = 0
  for i, a in ipairs(points) do
    others[i] = a
    local b = points[i % #points + 1]
    signedArea = signedArea + a[1]*b[2] - a[2]*b[1]
  end
  local sign = signedArea >= 0 and 1 or -1
  local output = {}
  while #others > 3 do
    local removed = false
    for i, b in ipairs(others) do
      local a, c = others[(i-2)%#others+1], others[i%#others+1]
      if cross(a,b,c)*sign > 0 then
        local clear = true
        for _, p in ipairs(others) do
          if p ~= a and p ~= b and p ~= c
             and cross(a,b,p)*sign >= 0 and cross(b,c,p)*sign >= 0 and cross(c,a,p)*sign >= 0 then
            clear = false
            break
          end
        end
        if clear then
          output[#output+1] = {a,b,c}
          table.remove(others, i)
          removed = true
          break
        end
      end
    end
    assert(removed, "Map shore polygon must be simple")
  end
  output[#output+1] = others
  return output
end

return G

