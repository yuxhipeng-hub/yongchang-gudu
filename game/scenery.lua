local Dora = require("Dora")
local G = require("geometry")
local V, C = Dora.Vec2, Dora.Color
local S = {}

function S.ink(rgb, alpha)
  return C((alpha or 255)*0x1000000 + rgb)
end

function S.poly(node, points, rgb, alpha)
  local vertices = {}
  for i, point in ipairs(points) do vertices[i] = V(point[1],point[2]) end
  node:drawPolygon(vertices, S.ink(rgb, alpha))
end

function S.pixel(node,x,y,w,h,rgb,alpha)
  if w<=0 or h<=0 or alpha==0 then return end
  x,y=math.floor(x+.5),math.floor(y+.5)
  S.poly(node,{{x,y},{x+w,y},{x+w,y+h},{x,y+h}},rgb,alpha)
end

function S.line(node, x, y, xx, yy, radius, rgb, alpha)
  node:drawSegment(V(x,y), V(xx,yy), radius, S.ink(rgb,alpha))
end

function S.draw(parent, order)
  local n = Dora.DrawNode()
  n.order = order or 0
  parent:addChild(n)
  return n
end

function S.at(node, x, y, z)
  local px, py = G.project(x,y,z)
  node.position = V(px,py)
  return node
end

local function projected(points, z)
  local out = {}
  for i, p in ipairs(points) do
    local x, y = G.project(p[1],p[2],z)
    out[i] = {x,y}
  end
  return out
end

function S.groundQuad(node, x, y, w, h, color, alpha, z)
  S.poly(node,projected({{x,y},{x+w,y},{x+w,y+h},{x,y+h}},z),color,alpha)
end

local function choose(colors, x, y)
  return colors[(math.floor(x)*17+math.floor(y)*31)%#colors + 1]
end

local stone = {0x5e5b66,0x696675,0x726978,0x626372,0x77717c}
local sides = {0x323644,0x41414e,0x4b4652,0x353d47}

function S.coastBand(node, outline, height)
  for i,a in ipairs(outline) do
    local b=outline[i%#outline+1]
    local dx,dy=b[1]-a[1],b[2]-a[2]
    local length=math.sqrt(dx*dx+dy*dy)
    local nx,ny=dy/length,-dx/length
    local az,bz=(height and height(a[2]) or 0)-10,(height and height(b[2]) or 0)-10
    for band=2,1,-1 do
      local span=band==1 and 12 or 24
      local ax,ay=G.project(a[1]+nx*span,a[2]+ny*span,az)
      local bx,by=G.project(b[1]+nx*span,b[2]+ny*span,bz)
      local ux,uy=G.project(a[1],a[2],az)
      local vx,vy=G.project(b[1],b[2],bz)
      S.poly(node,{{ux,uy},{vx,vy},{bx,by},{ax,ay}},band==1 and 0x3b7477 or 0x285d69,band==1 and 138 or 93)
    end
  end
end

function S.land(node, bank)
  S.coastBand(node,bank)
  for i=1, #bank do
    local a, b = bank[i], bank[i%#bank+1]
    local dx, dy = b[1]-a[1], b[2]-a[2]
    local steps = math.ceil(math.sqrt(dx*dx+dy*dy)/19)
    for j=0,steps-1 do
      local x,y = a[1]+dx*j/steps, a[2]+dy*j/steps
      local xx,yy = x+dx/steps,y+dy/steps
      local u,v = G.project(x,y)
      local uu,vv = G.project(xx,yy)
      local depth = 12 + (i*3+j*7)%13
      S.poly(node,{{u,v},{uu,vv},{uu,vv-depth+1},{u,v-depth}},choose(sides,i,j))
      S.line(node,u,v-3,uu,vv-3,.6,0x676270)
      S.line(node,u-1,v-depth+1,uu-1,vv-depth+2,.65,0x232f40)
    end
    ::nextEdge::
  end
  for _, tri in ipairs(G.triangles(bank)) do
    S.poly(node,projected(tri),0x495747)
  end

end

local function paver(node,x,y,w,h,variation)
  local points = projected({{x+2,y},{x+w-2,y+1},{x+w,y+h-3},
    {x+w-3,y+h},{x+3,y+h},{x,y+h-3}})
  S.poly(node,points,choose(stone,x+variation,y))
  local a,b = points[5],points[4]
  S.line(node,a[1]+1,a[2]-1,b[1]-1,b[2]-1,.6,0x8e8186)
  local v = points[1]
  if variation%3 == 0 then
    S.line(node,v[1]+w*.43,v[2]+1,v[1]+w*.48,v[2]+3,.55,0x4c4b58)
    S.line(node,v[1]+w*.48,v[2]+3,v[1]+w*.65,v[2]+6,.48,0x4c4b58)
  end
  if variation%4 == 0 then
    S.line(node,a[1]+1,a[2]-2,a[1]+w*.36,a[2]-2,.9,0x707852)
  end
end

function S.road(node, b)
  local x,y,w,h = table.unpack(b)
  S.groundQuad(node,x,y,w,h,0x414550)
  local nx,ny = math.ceil(w/20),math.ceil(h/12)
  local sx,sy = w/nx,h/ny
  for row=0,ny-1 do
    for col=0,nx-1 do
      paver(node,x+col*sx+.6,y+row*sy+.75,sx-1.4,sy-1.65,row*7+col)
    end
  end
end

function S.wood(node,b)
  local x,y,w,h = table.unpack(b)
  S.groundQuad(node,x,y,w,h,0x31313b,255,-6)
  local ax,ay = G.project(x,y)
  local bx,by = G.project(x+w,y)
  S.poly(node,{{ax,ay},{bx,by},{bx,by-7},{ax,ay-7}},0x4f3632)
  local board = {0x825a42,0x986a4a,0x7d5948,0xa07150,0x95674a}
  for i=0,math.ceil(w/8)-1 do
    local u = x+i*8
    S.groundQuad(node,u,y+1,math.min(7.5,w-i*8),h-1,choose(board,i,y))
    local px,py = G.project(u+2,y+1)
    local xx,yy = G.project(u+2,y+h-2)
    S.line(node,px,py+3,xx,yy-2,.55,0xaf7b56)
    S.line(node,px+3,py+3,px+3,py+4,.85,0x2c2831)
  end
end

function S.bridge(node, bridge, tide, now)
  local count, length = bridge.segments, bridge.finish-bridge.start
  for i=1,count do
    local x = bridge.start+(i-1)*length/count
    local width = length/count
    local exposed = tide >= S.bridgeThreshold(i,count)
    if exposed then
      S.groundQuad(node,x,bridge.y,width,bridge.width,0x433c50,255,-8)
      local sx,sy=G.project(x,bridge.y,-7)
      S.pixel(node,sx,sy,width,2,0x686074)
      S.groundQuad(node,x,bridge.y,width,bridge.width,0x333942,255,-3)
      for row=0,2 do
        local split=width*(row%2==0 and .46 or .57)
        paver(node,x,bridge.y+row*bridge.width/3+1,split,bridge.width/3-2,i+2*row)
        paver(node,x+split,bridge.y+row*bridge.width/3+1,width-split,bridge.width/3-2,i+2*row+1)
      end
      for j=0,2 do
        local ax,ay=G.project(x+2+j*7,bridge.y+3+j%2*2)
        local glint=math.floor(62+38*math.sin(now*1.8+i+j))
        S.pixel(node,ax,ay,4+j%2,1,0xadc8ce,glint)
        local foam=math.max(0,math.sin(now*2.4-i*.7+j*1.1))
        S.pixel(node,ax-1,ay-6,3+j,1,0xa8d9d7,math.floor(105*foam))
      end
    else
      S.groundQuad(node,x+1,bridge.y,width-2,bridge.width,0x30515a,155,-4)
      for row=0,2 do
        local px,py = G.project(x+2+(math.sin(now*1.8+i+row)*2),bridge.y+5+row*15,-2)
        S.line(node,px,py,px+width-4,py,.68,0x61909a,95)
      end
    end
  end
end

function S.bridgeThreshold(i,n)
  return .18 + .72*(i-1)/math.max(1,n-1)
end

function S.lantern(world, spec, z)
  local x,y,h=table.unpack(spec)
  z=z or 0
  local post=assert(S.image(world,"integrated/post",h*.72,x-4,y,z,math.floor(-y)+1))
  post.anchor=V(.18,0)
  return post
end

function S.tree(world, x, y)
  local trunk = S.draw(world,math.floor(-y))
  local crown = S.draw(world,math.floor(-y)+1)
  S.at(trunk,x,y)
  S.at(crown,x,y,54)
  S.poly(trunk,{{-16,0},{-5,6},{-2,22},{-6,48},{-2,58},{6,57},{5,31},{10,10},{19,4},{9,3},{3,0}},0x392e31)
  S.poly(trunk,{{-4,6},{-1,27},{-5,49},{1,54},{3,38},{1,23},{7,5}},0x70503a)
  S.line(trunk,0,29,-20,52,2.6,0x513b34)
  S.line(trunk,2,35,23,56,2.5,0x584030)
  S.line(trunk,-2,13,0,37,1,0x99724d)
  for j=1,30 do
    local t = j*2.345
    local spread = 7+math.sqrt(j)*7
    local px=math.cos(t)*spread
    local py=13+math.sin(t)*spread*.48 + (j*5)%8
    local w = 9+(j*7)%14
    local h = 7+(j*3)%8
    S.poly(crown,{{px-w,py-4},{px-w+5,py+h-2},{px,py+h},
      {px+w-2,py+h-4},{px+w,py},{px+5,py-6},{px-5,py-6}},0x253638)
    S.poly(crown,{{px-w+2,py},{px-w+6,py+h-2},{px+3,py+h-1},
      {px+w-2,py+2},{px+1,py-3}},choose({0x384b40,0x465b44,0x535f4a,0x667053},j,j*2))
    if j%3==0 then S.line(crown,px-5,py+h-1,px+4,py+h-1,.72,0x87916a) end
  end
  return crown
end

function S.reed(node, spec, bend, now)
  local _,_,count,height=table.unpack(spec)
  node:clear()
  for i=1,count do
    local x=(i-(count+1)*.5)*4.2
    local h=height*(.65+((i*17)%9)/22)
    local offset=(i%4-1.7)*3.5
    local lean=bend*(.78+(i*7)%9/35)+offset+math.sin(now*2.3+i*.81)*1.1
    local base = (i*11)%7
    S.line(node,x,base,x+lean*.24,base+h*.57,.90,0x5b573b)
    S.line(node,x+lean*.24,base+h*.57,x+lean,base+h,1.0,0x8b784d)
    S.line(node,x+lean*.17,base+h*.53,x+lean*.45-5,base+h*.70,.6,0x9f8c5c)
    S.poly(node,{{x+lean-1,base+h-1},{x+lean+1,base+h+4},{x+lean+5,base+h+7},
      {x+lean+6,base+h+4},{x+lean+3,base+h}},choose({0xc0b083,0xd5bf94,0xbca47d},i,base))
  end
end

local pixelAssets = {house=true,tower=true,tree=true,reed=true,temple=true,
  gate_arch=true,cliff=true,wood_crate=true,carried_lamp=true,wreck=true,light_pool=true,
  shigandang=true,pillar=true,boss_tide_sha=true,boss_storm_bell=true,boss_mist_lantern=true}
local newAssets = {house="house",tower="tower",tree="willow",reed="reeds-2",temple="temple",
  gate_arch="sluice",cliff="headland",wood_crate="crates",wreck="wreck-hull",light_pool="light",
  shigandang="shigandang",pillar="pillar"}

function S.pixelGlow(node,x,y,radius,rgb,alpha)
  local step=math.max(2,math.floor(radius/5))
  for row=-4,4 do
    local width=math.floor(math.sqrt(22-row*row))*step
    S.pixel(node,x-width,y+(row-.5)*step,width*2,step,rgb,alpha)
  end
end

function S.shadow(parent,x,y,z,width)
  local n=S.draw(parent,-1270)
  S.at(n,x,y,z)
  for i=3,1,-1 do
    local vertices={}
    for j=0,15 do
      local angle=j*math.pi/8
      vertices[#vertices+1]=V(math.cos(angle)*width*(.32+i*.055),math.sin(angle)*width*(.065+i*.016))
    end
    n:drawPolygon(vertices,S.ink(0x181d29,42))
  end
end

function S.image(parent,path,w,x,y,z,order)
  local file=newAssets[path] and "integrated/"..newAssets[path] or (pixelAssets[path] and "pixel/" or "")..path
  local n=Dora.Sprite("assets/"..file..".png")
  if not n then return nil end
  n.anchor=V(.5,0)
  local scale=w/n.texture.width
  n.scaleX,n.scaleY=scale,scale
  n.order=order or math.floor(-y)
  n.filter="Point"
  if path=="light_pool" then n.color3=S.ink(0xffa34f):toColor3() end
  if path=="house" or path=="tree" or path=="tower" or path=="temple" or path=="gate_arch" or path=="wood_crate" then
    S.shadow(parent,x,y,z,w*.89)
  end
  parent:addChild(n)
  return S.at(n,x,y,z), n.texture.height*scale
end

return S

