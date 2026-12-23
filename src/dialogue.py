"""Selected ElevenLabs performances. Edit only at verified non-speech gaps.
Cue tuple = source, media in, media out, nominal score time, caption lines."""
CUES=[
 ('A',0,5.105,3.02,"How do you tell someone how fast to play a record\nif they've never heard of a second?"),
 ('B',5.04,8.18,11.37,"Look closely at the cover of Voyager's Golden Record."),
 ('B',8.18,11.839,15.31,"Those two circles show a change\ninside a hydrogen atom."),
 ('B',11.839,14.45,19.24,"The radio wave it gives off is a clock."),
 ('B',14.45,17.02,22.58,"About five billion ticks per turn…"),
 ('B',17.02,19.035,25.76,"or 3.6 seconds."),
 ('B',19.035,24.23,34.50,"In August of 1977, Voyager 2 left Earth\ncarrying a copy."),
 ('B',24.23,28.26,40.23,"Voyager 1 followed sixteen days later,\non a faster course."),
 ('B',28.26,30.777,44.94,"By December, it was out in front."),
 ('A',30.728,37.952,48.31,"The four giant planets were about to fall into a pattern\nthat comes around just once every 175 years."),
 ('B',37.64,39.667,58.61,"Jupiter pulled Voyager in."),
 ('B',39.667,41.561,61.32,"And Jupiter itself was moving."),
 ('B',41.561,47.56,64.31,"By swinging behind the planet, Voyager borrowed\na little of its momentum. Enough to reach Saturn."),
 ('A',48.175,55.154,75.36,"In a picture of Jupiter's moon, Io, an engineer named\nLinda Morabito spotted a plume rising over the horizon."),
 ('A',55.154,59.38,82.92,"She'd found the first active volcano\never seen beyond Earth."),
 ('B',59.806,62.325,99.14,"At Saturn, the twins parted ways."),
 ('B',62.325,67.005,105.21,"A close pass by Titan sent Voyager 1 soaring\nout of the plane of the planets."),
 ('B',67.005,69.312,116.13,"Voyager 2 swept past Uranus…"),
 ('B',69.319,71.872,120.892,"then skimmed the blue clouds of Neptune."),
 ('B',71.872,74.875,124.35,"The whole journey had taken twelve years."),
 ('B',74.875,79.826,139.10,"On Valentine's Day, 1990,\nnearly four billion miles from home…"),
 ('B',79.826,83.29,144.48,"Voyager 1 turned its camera back toward the Sun."),
 ('A',82.55,85.051,149.93,"See that little speck in the streak of light?"),
 ('A',85.051,86.177,152.97,"That's Earth."),
 ('A',86.177,88.0,154.27,"Less than a pixel wide."),
 ('B',88.907,92.55,156.22,"Thirty-four minutes later,\nthe cameras shut down for good."),
 ('B',92.55,97.604,166.14,"In 2012, Voyager 1 crossed the edge of the bubble\nblown by the solar wind."),
 ('B',97.604,101.949,173.43,"Six years later, its twin followed it\ninto interstellar space."),
 ('B',101.949,105.893,185.79,"If you aimed a radio dish at Voyager 1\nand transmitted this song…"),
 ('B',105.893,108.813,192.155,"the first note wouldn't get there until tomorrow."),
 ('B',108.813,112.229,195.78,"When the radios go quiet,\nthe records will keep going."),
 ('B',112.229,115.874,199.88,"On each one, greetings in fifty-five languages."),
 ('B',115.874,118.449,204.35,"And if anyone ever gets the speed right…"),
 ('B',118.449,121.2,208.12,"they'll hear a little boy who lived on that dot."),
 ('Earth',0.,4.204208,212.18,"Hello from the children of planet Earth.")
]
def script():
    return '\n\n'.join(' '.join(r[-1].split()) for r in CUES)
def stamp(sec):
    h,rem=divmod(round(sec*1000),3600000)
    m,rem=divmod(rem,60000);s,ms=divmod(rem,1000)
    return f'{h:02}:{m:02}:{s:02},{ms:03}'
