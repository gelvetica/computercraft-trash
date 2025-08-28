local function uuid()
    local template ='xxxxxxxx-xxxx-xxxx-yxxx-xxxxxxxxxxxx'
    return string.gsub(template, '[xy]', function (c)
        local v = (c == 'x') and math.random(0, 0xf) or math.random(8, 0xb)
        return string.format('%x', v)
    end)
end


local function draw_bimg(bimg,x,y,target,frame)
    frame  = frame  or 1
    target = target or term

    local image_palette = bimg[frame].palette or bimg.palette
    if image_palette then
        for i=0,15 do
            local palette_color = bimg[frame].palette and bimg[frame].palette[i] or image_palette[i]

            if palette_color then
                target.setPaletteColor(2^i,table.unpack(palette_color))
            end
        end
    end

    for k,scanline in ipairs(bimg[frame]) do
        target.setCursorPos(x,k+y-1)
        target.blit(scanline[1],scanline[2],scanline[3])
    end
end


local function receive_obs(ws)
    return textutils.unserialiseJSON(tostring(ws.receive(5)))
end

local function request(ws, requestType, requestData)
    local request = {
        op = 6,
        d = {
            requestType = requestType,
            requestId = uuid(),
            requestData = requestData
        }
    }
    ws.send(textutils.serializeJSON(request))
    local rec = receive_obs(ws)
    assert(rec.d.requestId == request.d.requestId)

    return rec.d.responseData
end

local ws = assert(http.websocket("ws://localhost:4455"))

local hello = receive_obs(ws)

local identify = {
    op = 1,
    d = {
        rpcVersion = 1,
        eventSubscriptions = 0
    }
}
--[[ Doing something wrong here
if hello.d.authentication ~= nil then
    local auth = pass .. hello.d.authentication.salt
    auth = sha.sha256(auth)
    auth = base64.encode(auth)
    auth = auth .. hello.d.authentication.challenge
    auth = sha.sha256(auth)
    auth = base64.encode(auth)
    print(auth)
    identify.d.authentication = auth
end
]]--
ws.send(textutils.serializeJSON(identify))

assert(textutils.serialize(receive_obs(ws)) == textutils.serialize({d = {negotiatedRpcVersion = 1}, op = 2}))
local width, height = term.getSize()
while true do
    local begin = os.clock()
    local res = request(ws, "CallVendorRequest", {
        vendorName = "api_example_plugin",
        requestType = "example_request",
        requestData = {ping = ""} -- compat with my testing script, 100% sure this doesnt need to be here
    })
    local bimg_data = textutils.unserialize(res.responseData.bimg)
    local finish = os.clock()
    draw_bimg(bimg_data,1,1)
    term.clear()
    term.setCursorPos(1, height)
    term.write(("%dms"):format((finish - begin) * 1000))
end

ws.close()