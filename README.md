its awesome
# subsonic
very wip subsonic media server client for cc !
i use this in navidrome with the following custom transcoding option:
```
ffmpeg -i %s -ac 1 -c:a dfpwm -ar 48k -f dfpwm -
```
# obs
my obs stream preview to bimg chicanery
obsc is for the python websocket server (bing.py)
you have to manually set the resolution (in "pixels") in the websocket server use [this tool](https://monitorsize.madefor.cc/)

obsw is for the obs plugin in the obs-plugintemplate folder that i cant get to compile on windows
you have to manually set the resolution here too i just dont remember how
# obs-toms
for toms peripherals!!!
no external server or plugin needed, just put in the ip and it streams to the monitor :D
the scale setting is in there somewhere, change it to half the resolution or whatever