local pretty = require "cc.pretty"

function buildQuery(params)
    local q = {}
    for k, v in pairs(params) do
        table.insert(q, textutils.urlEncode(k) .. "=" .. textutils.urlEncode(v))
    end
    return table.concat(q, "&")
end

function deep_copy(tbl)
    if type(tbl) ~= "table" then return tbl end
    local result = {}
    for k,v in pairs(tbl) do
        result[k] = deep_copy(v)
    end
    return result
end

function joinURL(...)
    local parts = {...}
    local url = ""
    for i, part in ipairs(parts) do
        -- Remove leading/trailing slashes
        part = tostring(part)
        part = part:gsub("^/*", ""):gsub("/*$", "")
        if i == 1 then
            url = part
        else
            url = url .. "/" .. part
        end
    end
    return url
end

function table_merge(t1, t2)
    local result = {}
    for k, v in pairs(t1) do result[k] = v end
    for k, v in pairs(t2) do result[k] = v end
    return result
end

-- Define a "class" using a table
Client = {}
Client.__index = Client

function Client:new(server, username, password)
    local self = setmetatable({}, Client)
    self.server = server
    self.username = username
    self.password = password
    self.base_params = {c = "computercraft", u = username, p = password, v = "1.16.1", f = "json"}
    return self
end

function Client:request(endpoint, params, binary)
  binary = binary or false
  params = params or {}
  local url = joinURL(self.server, endpoint) .. "?" .. buildQuery(table_merge(self.base_params, params))
  local request = http.get(url, nil, binary)
  return request
end

function Client:json_request(endpoint, params)
  local res = self:request(endpoint, params)
  return textutils.unserializeJSON(res.readAll())["subsonic-response"]
end

-- Create an instance
local client = Client:new("https://navidrome.toasteroven.xyz/rest/", "myawesomeusername", "myawesomepassword")


albums = client:json_request("/getAlbumList", {type = "recent"})

term.clear()
term.setCursorPos(1,1)
for i, album in ipairs(albums.albumList.album) do
  print(string.format("%d. %s", i, album.name))
end
local as = tonumber(read())
print(albums.albumList.album[as].name)
album = client:json_request("/getAlbum", {id = albums.albumList.album[as].id})

term.clear()
term.setCursorPos(1,1)
for i, song in ipairs(album.album.song) do
  print(string.format("%d. %s", i, song.title))
end
ss = tonumber(read())

audio = client:request("/stream.view", {id = album.album.song[ss].id, format = "dfpwm"}, true)
local dfpwm = require("cc.audio.dfpwm")
local speaker = peripheral.find("speaker")
local decoder = dfpwm.make_decoder()

while true do
    local chunk = audio.read(16 * 1024) -- read 16KB at a time
    if not chunk then break end
    local decoded = decoder(chunk)
    while not speaker.playAudio(decoded, 100) do
        os.pullEvent("speaker_audio_empty")
    end
end

audio.close()
