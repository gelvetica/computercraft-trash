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

-- installing image to test with
local monitor = peripheral.find("monitor")
monitor.setTextScale(0.5)
local ws = assert(http.websocket("ws://192.168.1.236:8765"))

while true do
    ws.send("")
    local bimg_data = textutils.unserialize(ws.receive(5))
    draw_bimg(bimg_data,1,1, monitor)
    --os.sleep(1)
end
