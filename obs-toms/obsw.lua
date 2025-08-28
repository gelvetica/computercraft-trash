local pretty = require "cc.pretty"
local char = string.char
local byte = string.byte
local lshift = bit.blshift
local rshift = bit.brshift
local band = bit.band
local bor = bit.bor

local function uuid()
    local template ='xxxxxxxx-xxxx-xxxx-yxxx-xxxxxxxxxxxx'
    return string.gsub(template, '[xy]', function (c)
        -- i guess??
        local v = (c == 'x') and math.random(0, 0xf) or math.random(8, 0xb)
        return string.format('%x', v)
    end)
end

local function receive_obs(ws)
    local res = ws.receive()
    return textutils.unserialiseJSON(res)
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

local ws = assert(http.websocket("ws://192.168.1.235:4455"))
local hello = receive_obs(ws)

print("websocket open")

local identify = {
    op = 1,
    d = {
        rpcVersion = 1,
        eventSubscriptions = 0
    }
}

-- poop barrius
local charset = { string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", 1, -1) }
local lookup = {}
for i = 0, 255 do
    lookup[i] = 0;
end

for i = 1, 64 do -- 2^5
    lookup[charset[i]] = i - 1
end

local data = {}
local function b64d(str, offset)
    offset = offset or 1

    local len = #str
    local read = 1
    for i = offset, len, 4 do
        local a = lookup[byte(str, i)] or 0
        local b = lookup[byte(str, i+1)] or 0
        local c = lookup[byte(str, i+2)] or 0
        local d = lookup[byte(str, i+3)] or 0

        data[read] = bor(lshift(a,2), rshift(b, 4))
        data[read + 1] = bor(lshift(band(b, 0xF), 4), band(rshift(c, 2), 0xF))
        data[read + 2] = bor(lshift(band(c, 0x3), 6), d)
        read = read + 3
    end

    return data
end

print("sending auth")
ws.send(textutils.serializeJSON(identify))

local reply = receive_obs(ws)
assert(textutils.serialize(reply) == textutils.serialize({d = {negotiatedRpcVersion = 1}, op = 2}))
print("authenticated")


local gpu = peripheral.find("tm_gpu")
gpu.refreshSize()
gpu.setSize(64)

local width, height, _, _, _ = gpu.getSize()
print(width, height)
local window = gpu.createWindow(1, 1, width, height)
local scale = 2
for i = 1, width*height*4 / (scale*scale) do
    -- make lua preallocate this so we dont
    -- need to resize it on runtime
    data[i] = 0
end

print("gpu ready")

local len = #"data:image/png;base64,"
while true do
    local t0 = os.epoch("local")
    local cs = request(ws, "GetCurrentProgramScene", {})["sceneUuid"]
    local res = request(ws, "GetSourceScreenshot", {
        sourceUuid = cs,
        imageFormat = "png",
        imageCompressionQuality = 100,
        imageWidth = width/scale,
        imageHeight = height/scale
    })

    local binary_data = b64d(res.imageData, len+1)
    local image = gpu.decodeImage(table.unpack(binary_data))
    window.drawBuffer(1,1, width/scale,1*scale, image.getAsBuffer())

    local t1 = os.epoch("local")
    -- print(string.format("frame took %f seconds", (t1-t0)/1000))
    --window.drawText(20, 20, string.format("%d fps", 1000/(t1-t0)), 0xFFFFFFFF, 1, 8/scale, 2);

    window.sync()
    gpu.sync()
    image.free()

end
