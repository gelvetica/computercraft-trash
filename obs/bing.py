import base64
import asyncio
import simpleobsws
import subprocess
from websockets.asyncio.server import serve

parameters = simpleobsws.IdentificationParameters(ignoreNonFatalRequestChecks = False) # Create an IdentificationParameters object (optional for connecting)

ws = simpleobsws.WebSocketClient(url = 'ws://192.168.1.236:4455', password = '', identification_parameters = parameters) # Every possible argument has been passed, but none are required. See lib code for defaults.

last = ""

async def make_request():
    global last
    request = simpleobsws.Request('GetCurrentProgramScene', {}) # Build a Request object
    ret = await ws.call(request) # Perform the request
    request2 = simpleobsws.Request('GetSourceScreenshot', {"sourceName": ret.responseData["sceneName"], "imageWidth": 370, "imageHeight": 201, "imageCompressionQuality": 0, "imageFormat": "png"})
    ret2 = await ws.call(request2)
    #print("Request succeeded! Response data: {}".format(ret2.responseData))
    with open("imageToSave.png", "wb") as fh:
        fh.write(base64.b64decode(ret2.responseData["imageData"].split(',')[1]))
    print("sanjuuni start")
    try:
        subprocess.run(["sanjuuni-Win64/sanjuuni.exe", "--input=imageToSave.png", "-b", "--width=370", "--height=201", "-k",
                    "--output=disk/tmp.bimg"],stdout=subprocess.DEVNULL, stderr=subprocess.STDOUT, timeout=1)
        print("sanjuuni end")
        last = open("disk/tmp.bimg", "rt").read()
        return last
    except subprocess.TimeoutExpired:
        print("sanjuuni timeout")
        return last


async def echo(websocket):
    global last
    async for message in websocket:
        resp = await make_request()
        await websocket.send(resp)


async def main():
    await ws.connect()
    await ws.wait_until_identified()

    async with serve(echo, "0.0.0.0", 8765) as server:
        await server.serve_forever()

asyncio.run(main())
